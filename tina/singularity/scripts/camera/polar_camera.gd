class_name PolarCamera
extends Camera2D

## 회전 극좌표 카메라 + 길이 수축 + Z 전술 줌 + 속도 줌. 담당: hl-physics-engineer(카메라).
## 붙일 곳(hl-godot-architect 요청): scenes/main.tscn의 %Camera 스크립트. 붙으면 bootstrap 임시 추적은 꺼진다.
## 두 층으로 나눈다(hl-spaghetti-shader 계약):
##   1) 목표 시야(연속, 참고용): world_height_target = 길이수축(r) × 전술 배율 × 속도 배율 (camera_config.tres)
##      target_view_scale = 480×270 기준 높이 / world_height_target. 신호 target_view_changed로만 알린다.
##   2) 적용(양자화): ZoomSteps.requested_step → 정수 배율 사다리 단계(1080p: 270/360/540(기본)/1080(Z 전술) 높이) + layout(창 물리 해상도).
##      Camera2D.zoom은 항상 1x로 고정. 실제 버퍼 전환은 architect의 WorldDisplay(%World)가 한다.
##      EventBus.view_height_changed(실제 버퍼 높이, 1080p 270/360/540/1080)는 WorldDisplay가 있으면 bootstrap이 보내고,
##      없을 때만(하네스 등) 이 카메라가 layout 결과로 보낸다(발신자 중복 방지).
##      속도 줌(단계 임계값 앞당김)은 effective_zoom_radius()로 노출. WorldDisplay가 이 값을 쓰면 반영된다(architect 요청).
## 단위(WorldScale): 위치·속도·시야 높이는 px. altitude_changed의 r과 effective_zoom_radius()는 GDD 고도 단위
##   (render pixel_world_view.requested_size의 1290/1410이 GDD 반경이라 그대로 넘긴다).
## 각도: +r가 항상 화면 위. cam_theta를 angular_damping으로 감쇠 추적. 플레이어는 화면 위에서 player_anchor_y 지점.

signal buffer_size_requested(requested_size: Vector2i, world_size: Vector2i)
signal target_view_changed(world_height_target: float, target_view_scale: float)

var data: GameDataSet
var cfg: CameraConfig
var steps: ZoomSteps
var player: Node2D
var cam_theta := 0.0
var tactical := false
var world_height_target := 270.0 ## 연속 목표 시야(월드 단위)
var target_view_scale := 1.0
var requested_size := ZoomSteps.BASE_BUFFER
var world_size := ZoomSteps.BASE_BUFFER ## layout 결과: 실제 보이는 월드 영역
var _last_target := -1.0
var _last_requested := Vector2i.ZERO
var _last_world := Vector2i.ZERO
var _shake_strength := 0.0
var _shake_left := 0.0
var _shake_rng := RandomNumberGenerator.new()
var _r := 1150.0 ## GDD 고도(altitude_changed 그대로)
var _theta := 0.0
var _initialized := false

func _ready() -> void:
	data = WorldScale.px_data(GameData.data)
	cfg = data.camera
	steps = ZoomSteps.new()
	_shake_rng.seed = 7
	ignore_rotation = false
	enabled = true
	_find_player()
	EventBus.altitude_changed.connect(_on_altitude_changed)
	EventBus.camera_shake_requested.connect(_on_shake_requested)

func _exit_tree() -> void:
	if EventBus.altitude_changed.is_connected(_on_altitude_changed):
		EventBus.altitude_changed.disconnect(_on_altitude_changed)
	if EventBus.camera_shake_requested.is_connected(_on_shake_requested):
		EventBus.camera_shake_requested.disconnect(_on_shake_requested)

func _find_player() -> void:
	var root := owner if owner != null else get_tree().current_scene
	if root != null:
		player = root.get_node_or_null("%Player") as Node2D

func _has_world_display() -> bool:
	var root := owner if owner != null else get_tree().current_scene
	var world := root.get_node_or_null("%World") if root != null else null
	return world != null and world.has_method("on_altitude_changed")

## 사다리 계산에 쓰는 창 물리 출력 px. WorldDisplay(%World)가 있으면 그 기준(루트 렌더 타깃)과 같게 맞춘다.
func _physical_output() -> Vector2i:
	var root := owner if owner != null else get_tree().current_scene
	var world := root.get_node_or_null("%World") if root != null else null
	if world != null and world.has_method("physical_output_size"):
		return world.physical_output_size()
	return Vector2i(get_window().size) if get_window() != null else ZoomSteps.BASE_BUFFER * 4

## 사다리 단계(정수 배율) 요청 버퍼 크기. WorldDisplay와 같은 사다리 계산 결과다.
func requested_buffer_size() -> Vector2i:
	return requested_size

## 속도 앞당김을 반영한 단계 판정용 유효 반경(GDD 단위, WorldDisplay에 넘기면 속도 줌이 버퍼 단계에 반영된다)
func effective_zoom_radius() -> float:
	var speed := (player.velocity as Vector2).length() if player != null and "velocity" in player else 0.0
	return ZoomSteps.effective_radius(_r, speed)

func _on_altitude_changed(r: float, theta: float) -> void:
	_r = r
	_theta = theta
	if not _initialized:
		cam_theta = theta
		_initialized = true

func _on_shake_requested(strength: float, duration: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_left = maxf(_shake_left, duration)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"tactical_zoom"):
		set_tactical(not tactical)
		get_viewport().set_input_as_handled()

func set_tactical(on: bool) -> void:
	if tactical == on:
		return
	tactical = on
	EventBus.tactical_zoom_changed.emit(tactical)

## 길이 수축: 낮을수록 좁다. r은 g와 같은 단위(런타임은 px g + px r).
## R_EH → view_height_at_event_horizon, R_TARGET → view_height_at_target
static func contracted_height(c: CameraConfig, g: GravityConfig, r: float) -> float:
	var t := clampf((r - g.r_event_horizon) / (g.r_target - g.r_event_horizon), 0.0, 1.0)
	return lerpf(c.view_height_at_event_horizon, c.view_height_at_target, pow(t, c.contraction_curve))

static func speed_factor(speed: float) -> float:
	return 1.0 + clampf(speed / PhysicsDefaults.SPEED_ZOOM_REFERENCE, 0.0, PhysicsDefaults.SPEED_ZOOM_MAX)

static func target_world_height(c: CameraConfig, g: GravityConfig, r: float, is_tactical: bool, speed: float) -> float:
	return contracted_height(c, g, r) * (c.tactical_view_multiplier if is_tactical else 1.0) * speed_factor(speed)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		_find_player()
		if player == null:
			return
	var speed := 0.0
	if "velocity" in player:
		speed = (player.velocity as Vector2).length()
	# 1) 연속 목표 시야(참고값)
	world_height_target = target_world_height(cfg, data.gravity, WorldScale.to_px(_r), tactical, speed)
	target_view_scale = float(ZoomSteps.BASE_BUFFER.y) / world_height_target
	if absf(world_height_target - _last_target) >= 0.5:
		_last_target = world_height_target
		target_view_changed.emit(world_height_target, target_view_scale)
	# 2) 정수 단계(버퍼 크기). zoom은 1x 고정
	var output := _physical_output()
	requested_size = steps.requested_step(cfg, _r, speed, tactical, output)
	world_size = ZoomSteps.layout(requested_size, output).world_size
	var height_changed := world_size.y != _last_world.y
	if requested_size != _last_requested or world_size != _last_world:
		_last_requested = requested_size
		_last_world = world_size
		buffer_size_requested.emit(requested_size, world_size)
	# view_height_changed 발신자는 하나만: architect의 WorldDisplay(%World)가 있으면 그쪽이 실제 버퍼 높이를 보낸다.
	if height_changed and not _has_world_display():
		EventBus.view_height_changed.emit(float(world_size.y))
	zoom = Vector2.ONE
	# 회전 감쇠 추적 (+r 위)
	cam_theta = PolarMath.wrap_angle(cam_theta + PolarMath.wrap_angle(_theta - cam_theta) * minf(1.0, delta * cfg.angular_damping))
	rotation = cam_theta
	# 기준점: 플레이어가 화면 위에서 player_anchor_y 지점 → 카메라 중심을 +r 쪽으로 올린다.
	# 실제 뷰포트 높이를 쓴다(버퍼 전환이 아직 연결 안 됐어도 기준점이 맞게).
	var visible_h := get_viewport().get_visible_rect().size.y
	var up := Vector2(sin(cam_theta), -cos(cam_theta))
	var center := player.global_position + up * (cfg.player_anchor_y - 0.5) * visible_h
	# 흔들림(정수 논리 px)
	var shake := Vector2.ZERO
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - delta)
		var s := roundf(_shake_strength)
		shake = Vector2(_shake_rng.randi_range(-int(s), int(s)), _shake_rng.randi_range(-int(s), int(s)))
		_shake_strength = maxf(0.0, _shake_strength - delta * PhysicsDefaults.SHAKE_DECAY)
	global_position = (center + shake).round()
