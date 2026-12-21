extends CanvasLayer

## 다이빙·펜로즈 화면 연출(월드 버퍼 화면 px, 카메라 회전 없음 → 축 정렬 논리 픽셀).
## - dive_state_changed: 정수 배율 줌, 조리개 암전, 스킴 카운트다운 링
## - penrose_leap_fired: 발동 순간 빛줄기(발사 방향 뒤로, 보라·금 / 유예 중 흰·노랑). 히트스톱이 풀린 뒤 짧게 사라진다.
## 모든 시간은 raw(_process delta, time_scale 1 고정). 스쿼시 없음.

const VIGNETTE := preload("res://shaders/dive_vignette.gdshader")
const SKIM_RING_RADIUS := 16
const SKIM_COLOR := Color("#f8fafc")
const SKIM_LOW := Color("#fde047")
const RAY_FADE := 0.14 ## 히트스톱 해제 후 빛줄기 사라지는 시간(raw 초)
const RAY_COLORS := [Color("#a78bfa"), Color("#fbbf24")]
const RAY_SKIM_COLORS := [Color("#f8fafc"), Color("#fde047")]
const RECOVERY_SECONDS := 0.48

var dive_charge := 0.0
var skim_active := false
var skim_left := 0.0
var _skim_total := 0.46
var _rays: Array = [] ## [{from: Vector2(world), to: Vector2(world), color}]
var _ray_fade := 0.0
var _ray_alpha := 0.0
var _vignette := ColorRect.new()
var _vignette_material := ShaderMaterial.new()
var _canvas := Node2D.new()
var _strength := 0.0
var _blackout := 0.0
var _recovery := 0.0
var _failed := false
var _body: Node2D
var _camera: PolarCamera
var _display: WorldDisplay

func setup(body: Node2D, camera: Camera2D, display: WorldDisplay) -> void:
	_body = body
	_camera = camera as PolarCamera
	_display = display

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -10
	layer = 1
	_vignette_material.shader = VIGNETTE
	_vignette.material = _vignette_material
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.name = "Vignette"
	_vignette.hide()
	add_child(_vignette)
	_canvas.name = "PixelFx"
	_canvas.draw.connect(_draw_fx)
	add_child(_canvas)
	EventBus.dive_state_changed.connect(_on_dive)
	EventBus.penrose_leap_fired.connect(_on_leap)
	EventBus.run_restarted.connect(reset)

func _exit_tree() -> void:
	if EventBus.dive_state_changed.is_connected(_on_dive):
		EventBus.dive_state_changed.disconnect(_on_dive)
	if EventBus.penrose_leap_fired.is_connected(_on_leap):
		EventBus.penrose_leap_fired.disconnect(_on_leap)
	if EventBus.run_restarted.is_connected(reset):
		EventBus.run_restarted.disconnect(reset)

func _on_dive(charge: float, active: bool, left: float) -> void:
	if active and not skim_active:
		_skim_total = maxf(left, 0.001)
	dive_charge = charge
	skim_active = active
	skim_left = left

func _on_leap(kind: StringName, power: float, origin: Vector2) -> void:
	if kind == &"penrose" and (dive_charge > 0.0 or skim_active):
		_recovery = RECOVERY_SECONDS
		dive_charge = 0.0
	var outward := origin.normalized() if origin.length() > 0.001 else Vector2.UP
	var colors: Array = RAY_SKIM_COLORS if (skim_active or SimClock.skim_active) else RAY_COLORS
	skim_active = false
	_rays.clear()
	var count := 5
	for i in count:
		var spread := deg_to_rad(lerpf(-14.0, 14.0, float(i) / (count - 1)))
		var length := lerpf(36.0, 90.0, clampf(power, 0.0, 1.0)) * (1.0 - absf(spread) * 1.6)
		var back := (-outward).rotated(spread)
		_rays.append({"from": origin + back * 6.0, "to": origin + back * length, "color": colors[i % 2]})
	_ray_fade = RAY_FADE
	_ray_alpha = 1.0

func fail() -> void:
	_failed = true
	_on_dive(0.0, false, 0.0)
	_recovery = 0.0
	_rays.clear()

func reset() -> void:
	_failed = false
	_strength = 0.0
	_blackout = 0.0
	_recovery = 0.0
	_on_dive(0.0, false, 0.0)
	_rays.clear()
	_apply_framing()
	_vignette.hide()
	_canvas.queue_redraw()

func _apply_framing() -> void:
	if is_instance_valid(_camera):
		_camera.dive_framing = _strength
	if is_instance_valid(_display):
		var step := int(_strength >= 0.38) + int(_strength >= 0.76)
		_display.set_dive_zoom_step(step)

func _process(raw: float) -> void:
	var charge := clampf(dive_charge, 0.0, 1.0)
	var active := charge > 0.0 or skim_active
	var target := (0.30 + 0.70 * sqrt(charge)) if active else 0.0
	var skim_progress := 1.0 - clampf(skim_left / _skim_total, 0.0, 1.0) if skim_active else 0.0
	var target_black := 1.0 if _failed else lerpf(0.26, 0.94, skim_progress) if skim_active else 0.23 * charge * charge
	_strength = move_toward(_strength, target, raw * (5.5 if active else 3.1))
	_blackout = move_toward(_blackout, target_black, raw * (5.0 if _failed else 4.0))
	_recovery = maxf(0.0, _recovery - raw)
	_apply_framing()
	var view := get_viewport().get_visible_rect().size
	_vignette.size = view
	_vignette.visible = _strength > 0.01 or _blackout > 0.01 or _recovery > 0.0
	_vignette_material.set_shader_parameter("view_size", view)
	_vignette_material.set_shader_parameter("strength", _strength)
	_vignette_material.set_shader_parameter("blackout", _blackout)
	_vignette_material.set_shader_parameter("recovery", _recovery / RECOVERY_SECONDS)
	if is_instance_valid(_camera):
		_vignette_material.set_shader_parameter("focus_y", lerpf(_camera.cfg.player_anchor_y, 0.42, _strength))
	if not _rays.is_empty():
		if SimClock.hitstop_left <= 0.0: # 히트스톱 동안은 그대로, 풀린 뒤 RAY_FADE 동안 사라짐
			_ray_fade -= raw
			_ray_alpha = clampf(_ray_fade / RAY_FADE, 0.0, 1.0)
			if _ray_fade <= 0.0:
				_rays.clear()
	_canvas.queue_redraw()

func _draw_fx() -> void:
	var to_screen := get_viewport().get_canvas_transform()
	var pixels: Dictionary[Vector2i, Color] = {}
	for ray: Dictionary in _rays:
		var a := Vector2i((to_screen * (ray.from as Vector2)).round())
		var b := Vector2i((to_screen * (ray.to as Vector2)).round())
		var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for i in range(steps + 1):
			var t := float(i) / maxi(steps, 1)
			# 끝으로 갈수록 4단 계단으로 옅어진다
			var alpha := _ray_alpha * (1.0 - floorf(t * 4.0) / 4.0)
			pixels[Vector2i(Vector2(a).lerp(Vector2(b), t).round())] = Color(ray.color, alpha)
	if skim_active and is_instance_valid(_body):
		var center := Vector2i((to_screen * _body.global_position).round()) + Vector2i(0, -12)
		var ratio := clampf(skim_left / _skim_total, 0.0, 1.0)
		var color := SKIM_COLOR if ratio > 0.35 else SKIM_LOW
		for y in range(-SKIM_RING_RADIUS - 1, SKIM_RING_RADIUS + 2):
			for x in range(-SKIM_RING_RADIUS - 1, SKIM_RING_RADIUS + 2):
				var d := Vector2(x, y).length()
				if d < SKIM_RING_RADIUS or d >= SKIM_RING_RADIUS + 1:
					continue
				var angle := fposmod(atan2(float(x), float(-y)), TAU)
				pixels[center + Vector2i(x, y)] = color if angle < ratio * TAU else Color(color, 0.25)
	for pixel in pixels:
		_canvas.draw_rect(Rect2(Vector2(pixel), Vector2.ONE), pixels[pixel])
