class_name TinaGravityGun
extends Node2D

## 홀드 빔 중력총 방안 B (GDD §5, 원칙 2). 담당: hl-gravgun-designer.
## 기준: 프로토타입 HTML updateLock / tryAcquireTether / applyHoldBeamPhysics / drawCustomReticle.
##
## 붙일 곳(hl-godot-architect): %WorldRoot 아래 Node2D(이 스크립트, 위치 (0,0)). 플레이어는 %Player, 발판은 PlatformField.
##   setup(player, field)를 부르거나, 부르지 않으면 _ready에서 %Player / 그룹 hl_platform_field를 찾는다.
## 입력: beam_repel(LMB 홀드) = 척력, beam_attract(RMB 홀드) = 인력. 조준 = 마우스 월드 좌표
##   (WorldDisplay.screen_to_world(root_to_screen(root 마우스)), 없으면 get_global_mouse_position()).
## 물리 순서: PlatformField(-10) → TinaGravityGun(-5) → PlayerBody(0).
## 접지(반동 0%): 플레이어에게는 아무 힘도 주지 않는다. 공중: get_recoil_shares()로 발판·플레이어 몫을 나눈다.
## 빔 그림(LaserBeamVisual)은 표시만 한다. 버튼을 떼면 힘은 그 스텝에 끝나고, 그림은 release()로 잔광(END)만 재생한다.
## 테스트: auto_input = false로 두고 simulate(dt, {repel, attract, aim})를 직접 부른다.

const LaserBeam := preload("res://scripts/render/laser_beam_visual.gd")
const LASER_SCENE := preload("res://scenes/render/laser_beam_visual.tscn")
const Reticle := preload("res://scripts/gravgun/gravgun_reticle.gd")
const Overlay := preload("res://scripts/gravgun/gravgun_overlay.gd")

const GHOST_SAMPLES := 8

enum Mode { NONE, REPEL, ATTRACT }

var player: Node2D ## PlayerBody (grounded_platform / apply_recoil_velocity / velocity)
var field: PlatformField
var settings: BeamSettings
var gravity: GravityConfig ## px 중력(궤도 브레이크의 케플러 속도)
var auto_input := true ## false면 Input·마우스를 읽지 않는다(테스트)
var show_reticle := true
var equipped := true

var energy := 100.0
var overheated := false
var hovered: OrbitPlatform ## 소프트 락온 대상
var sticky_timer := 0.0
var out_of_range_hint := false
var tether: OrbitPlatform ## 테더 래치된 대상(빔 작동 중)
var mode := Mode.NONE
var tether_grounded := false ## 지금 스텝의 접지 여부(커서·신호용)
var air_hold_elapsed := 0.0
var aim_world := Vector2.ZERO
var fusion_guide: OrbitPlatform
var last_beam_accel := Vector2.ZERO ## 마지막 스텝에 발판에 건 가속(월드 px/s²), 고스트 호용
var last_player_accel := Vector2.ZERO ## 마지막 스텝 플레이어 반동 가속(월드 px/s²), 접지면 0
var last_end_reason := &""

var beam_visual: Node2D
var audio: GravgunAudio ## 밀기·당기기 합성 효과음(단일 루프 신스, 버스 Gravgun)
var refill_flash := 0.0 ## 착지 즉시 회복 표시 남은 시간(raw 초, GravgunGaugeSpec.REFILL_SECONDS부터)
var reticle: Node2D
var overlay: Node2D
var _reticle_layer: CanvasLayer
var _world_display: WorldDisplay
var _mount: Node2D
var _last_energy_sent := Vector3(-1, -1, -1)
var _beam_end_point := Vector2.ZERO
var _mouse_hidden := false
var _previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _repel_pressed := false
var _attract_pressed := false

func _init() -> void:
	process_physics_priority = -5

func setup(player_node: Node2D, platform_field: PlatformField, world_display: WorldDisplay = null) -> void:
	player = player_node
	field = platform_field
	_world_display = world_display

func _ready() -> void:
	var runtime_data := WorldScale.px_data(GameData.data)
	settings = runtime_data.beam if runtime_data != null else WorldScale.beam_px(BeamSettings.new(), WorldScale.k())
	gravity = runtime_data.gravity if runtime_data != null else null
	energy = settings.energy_max
	add_to_group(&"hl_gravity_gun")
	beam_visual = LASER_SCENE.instantiate()
	beam_visual.name = "LaserBeamVisual"
	add_child(beam_visual)
	_reticle_layer = CanvasLayer.new() # 월드 버퍼 안의 화면 좌표(카메라 회전 없음) → 커서가 축 정렬 픽셀로 그려진다
	_reticle_layer.name = "ReticleLayer"
	_reticle_layer.layer = 2
	add_child(_reticle_layer)
	overlay = Overlay.new() # 락온 고리·고스트 호·합성 링(버퍼 화면 px)
	overlay.name = "BeamOverlay"
	overlay.gun = self
	_reticle_layer.add_child(overlay)
	reticle = Reticle.new()
	reticle.name = "Reticle"
	reticle.gun = self
	_reticle_layer.add_child(reticle)
	audio = GravgunAudio.new()
	audio.gun = self if auto_input else null # 테스트(auto_input = false)는 update_voice()로 직접 구동
	add_child(audio)
	if not EventBus.platforms_fused.is_connected(_on_platforms_fused):
		EventBus.platforms_fused.connect(_on_platforms_fused)
	EventBus.player_landed.connect(_on_player_landed)
	_resolve_links()
	if is_instance_valid(field):
		field.platform_removed.connect(_on_platform_removed)
	if auto_input and DisplayServer.get_name() != "headless" and show_reticle:
		_previous_mouse_mode = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
		_mouse_hidden = true
	_emit_energy()

func _exit_tree() -> void:
	if EventBus.platforms_fused.is_connected(_on_platforms_fused):
		EventBus.platforms_fused.disconnect(_on_platforms_fused)
	if EventBus.player_landed.is_connected(_on_player_landed):
		EventBus.player_landed.disconnect(_on_player_landed)
	if is_instance_valid(field) and field.platform_removed.is_connected(_on_platform_removed):
		field.platform_removed.disconnect(_on_platform_removed)
	if _mouse_hidden:
		Input.mouse_mode = _previous_mouse_mode

func _resolve_links() -> void:
	var scene := get_tree().current_scene if is_inside_tree() else null
	if player == null and scene != null:
		player = scene.get_node_or_null("%Player") as Node2D
	if is_instance_valid(player):
		_mount = player.get_node_or_null("AstronautVisual")
	if field == null and is_inside_tree():
		field = get_tree().get_first_node_in_group(&"hl_platform_field") as PlatformField
	if _world_display == null and scene != null:
		_world_display = scene.get_node_or_null("%World") as WorldDisplay

# ── 루프 ────────────────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	if not auto_input or not event is InputEventMouseButton:
		return
	_repel_pressed = _repel_pressed or event.is_action_pressed(&"beam_repel")
	_attract_pressed = _attract_pressed or event.is_action_pressed(&"beam_attract")

func _physics_process(delta: float) -> void:
	if player == null or field == null or not is_instance_valid(field):
		_resolve_links()
		if player == null or field == null:
			return
	if not auto_input:
		return
	var dt := SimClock.step(delta)
	if dt <= 0.0:
		return
	var input := {
		"repel": _repel_pressed or Input.is_action_just_pressed(&"beam_repel") or Input.is_action_pressed(&"beam_repel"),
		"attract": _attract_pressed or Input.is_action_just_pressed(&"beam_attract") or Input.is_action_pressed(&"beam_attract"),
		"aim": mouse_world(),
	}
	_repel_pressed = false
	_attract_pressed = false
	simulate(dt, input, SimClock.raw_delta)

func _process(delta: float) -> void:
	refill_flash = maxf(0.0, refill_flash - delta)
	if auto_input and player != null:
		aim_world = mouse_world()
	_update_beam_visual()
	if overlay != null:
		overlay.queue_redraw()
	if reticle != null:
		reticle.refresh()

## 마우스 → 월드 px. architect의 WorldDisplay 역변환(표시 사각형·정수 배율·카메라 canvas transform)을 쓴다.
func mouse_world() -> Vector2:
	if _world_display != null and is_instance_valid(_world_display) and _world_display.has_method(&"screen_to_world"):
		var root := get_tree().root
		return _world_display.screen_to_world(_world_display.root_to_screen(root.get_mouse_position()))
	return get_global_mouse_position()

## 월드 px → 월드 버퍼 화면 px(커서 위치)
func world_to_buffer(world: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform() * world if is_inside_tree() else world

## 한 스텝. input = {repel: bool, attract: bool, aim: Vector2(월드 px)}. dt = SimClock 시뮬레이션 시간(히트스톱 중 0).
func simulate(dt: float, input: Dictionary, raw_dt := -1.0) -> void:
	aim_world = input.get("aim", aim_world)
	if dt <= 0.0 or player == null or field == null:
		return
	var repel: bool = input.get("repel", false)
	var attract: bool = input.get("attract", false)
	var grounded := is_player_grounded()
	tether_grounded = grounded
	last_beam_accel = Vector2.ZERO
	last_player_accel = Vector2.ZERO
	_update_lock(dt if raw_dt < 0.0 else raw_dt)

	# 테더 획득(HTML: 누르고 있는 동안 매 스텝 시도 → 쓸어서 잡을 수 있다). LMB 우선.
	if tether == null and can_start_beam():
		if repel:
			_try_acquire(Mode.REPEL, grounded)
		elif attract:
			_try_acquire(Mode.ATTRACT, grounded)

	# 래치 유지 조건
	if tether != null:
		var holding := (mode == Mode.REPEL and repel) or (mode == Mode.ATTRACT and attract)
		if not holding:
			_release(&"released")
		elif not is_instance_valid(tether) or tether.removed:
			_release(&"target_lost")
		elif tether.world_position().distance_to(player_position()) > BeamTargeting.range_for(tether, settings) * settings.tether_break_multiplier:
			_release(&"out_of_range")

	# 에너지: 빔 중 소모(접지 저소모 / 공중 고소모), 빔이 없고 접지면 회복
	if tether != null:
		energy = maxf(0.0, energy - (settings.energy_drain_ground if grounded else settings.energy_drain_air) * dt)
		if energy <= 0.0:
			overheated = true
			_release(&"overheat")
	elif grounded:
		energy = minf(settings.energy_max, energy + settings.energy_regen_ground * dt)
		if overheated and energy >= settings.overheat_recovery:
			overheated = false
	_emit_energy()

	if tether == null:
		fusion_guide = null
		return
	if grounded:
		_apply_ground_beam(dt)
	else:
		_apply_air_beam(dt)

func _on_player_landed(platform: Node, _mass_class: StringName, _impact_speed: float) -> void:
	if platform != grounded_platform():
		return
	if energy < settings.energy_max or overheated:
		refill_flash = GravgunGaugeSpec.REFILL_SECONDS
	energy = settings.energy_max
	overheated = false
	air_hold_elapsed = 0.0
	if tether == platform:
		_release(&"target_lost")
	_emit_energy()

func _on_platform_removed(platform: OrbitPlatform) -> void:
	# 강착 합성은 platforms_fused가 래치를 결과 발판으로 옮긴다.
	# 제거 신호는 합성 결과를 알리기 전에 오므로 래치 종료는 다음 빔 틱에서 검사한다.
	if hovered == platform:
		hovered = null
		sticky_timer = 0.0
		EventBus.beam_lock_changed.emit(null)
	if fusion_guide == platform:
		fusion_guide = null

# ── 조준 ────────────────────────────────────────────────────────────────
func _update_lock(dt: float) -> void:
	var before := hovered
	if tether != null:
		hovered = tether
		out_of_range_hint = false
	else:
		var screen_px := 1.0 / float(_world_display.output_scale) if is_instance_valid(_world_display) else 0.0
		var pick := BeamTargeting.pick_target(field.get_platforms(), player_position(), aim_world, grounded_platform(), settings, screen_px)
		var best: OrbitPlatform = pick.target
		out_of_range_hint = pick.out_of_range
		if best != null:
			hovered = best
			sticky_timer = settings.sticky_lock_time
		elif is_instance_valid(hovered) and hovered != grounded_platform() and not hovered.removed and sticky_timer > 0.0 \
				and hovered.world_position().distance_to(player_position()) <= BeamTargeting.range_for(hovered, settings) * BeamTargeting.STICKY_RANGE_SLACK:
			sticky_timer = maxf(0.0, sticky_timer - dt)
			if sticky_timer == 0.0:
				hovered = null
		else:
			hovered = null
			sticky_timer = 0.0
	if hovered != before:
		EventBus.beam_lock_changed.emit(hovered)

func _try_acquire(new_mode: Mode, grounded: bool) -> void:
	if hovered == null or not is_instance_valid(hovered) or hovered.removed:
		return
	tether = hovered
	mode = new_mode
	air_hold_elapsed = 0.0
	last_end_reason = &""
	_beam_end_point = tether.world_position()
	if beam_visual != null and beam_visual.has_method(&"begin"):
		beam_visual.set_endpoints(muzzle_position(), _beam_end_point)
		beam_visual.begin(LaserBeam.Mode.PUSH if new_mode == Mode.REPEL else LaserBeam.Mode.PULL)
	EventBus.beam_started.emit(tether, &"repel" if new_mode == Mode.REPEL else &"attract", grounded)

## 힘은 여기서 즉시 끝난다. 그림은 release()로 잔광만 재생(분리).
func _release(reason: StringName) -> void:
	var target: Object = tether if is_instance_valid(tether) else null
	tether = null
	mode = Mode.NONE
	air_hold_elapsed = 0.0
	fusion_guide = null
	last_end_reason = reason
	if beam_visual != null and beam_visual.has_method(&"release"):
		beam_visual.release()
	EventBus.beam_ended.emit(target, reason)

## 합성으로 대상이 흡수되면 결과 발판으로 래치를 옮긴다(HTML 1307행)
func _on_platforms_fused(result: Node, a_id: int, b_id: int) -> void:
	var r := result as OrbitPlatform
	if r == null:
		return
	if tether != null and (not is_instance_valid(tether) or tether.removed or tether.platform_id == a_id or tether.platform_id == b_id):
		tether = r
		hovered = r
	elif hovered != null and (not is_instance_valid(hovered) or hovered.removed):
		hovered = r

# ── 빔 물리 ─────────────────────────────────────────────────────────────
## 접지: 반동 0%. 발판만 움직인다(지형 편집). 인력은 궤도 브레이크로 상대 접선 속도를 줄인다.
func _apply_ground_beam(dt: float) -> void:
	var t := tether
	var sign := 1.0 if mode == Mode.REPEL else -1.0
	var origin := player_position()
	var tpos := t.world_position()
	var offset := tpos - origin
	var u := offset.normalized() if offset.length() > 0.001 else PolarMath.radial_unit(tpos)
	var cls := t.get_mass_class()
	var accel := settings.ground_accel_for(cls)
	var gain := settings.ground_light_steer_gain if cls == &"light" else settings.ground_steer_gain
	var aim_dir := (aim_world - origin)
	aim_dir = aim_dir.normalized() if aim_dir.length() > 0.001 else u
	var proj := maxf(settings.aim_min_projection, offset.dot(aim_dir))
	var steer := origin + aim_dir * proj - tpos
	var lim := settings.ground_steer_clamp
	steer = Vector2(clampf(steer.x, -lim, lim), clampf(steer.y, -lim, lim))
	var a := u * accel * sign + steer * gain
	fusion_guide = BeamTargeting.fusion_partner(t, field.get_platforms())
	if fusion_guide != null:
		a += (fusion_guide.world_position() - tpos).normalized() * settings.ground_fusion_pull
	t.apply_ground_beam_velocity(a * dt)
	if mode == Mode.ATTRACT:
		var dv := _orbit_brake_delta(t, dt)
		t.apply_velocity_change(PolarMath.tangent_unit(tpos) * dv) # 속도 보정(지속 가속 아님 → 고스트 호 가속에 넣지 않는다)
	last_beam_accel = a

## 인력 궤도 브레이크: 대상 접선 속도를 플레이어 각속도 × 대상 r 쪽으로 감쇠(HTML: 플레이어 ω는 서 있는 발판 r의 케플러 ω)
func _orbit_brake_delta(t: OrbitPlatform, dt: float) -> float:
	var player_omega := 0.0
	var gp := grounded_platform()
	if gravity != null:
		if is_instance_valid(gp):
			player_omega = gp.tangent_speed() / maxf(gp.orbit_r, gravity.r_event_horizon)
		else:
			player_omega = OrbitalPhysics.kepler_omega(gravity, player_position().length())
	var target_vt := t.tangent_speed()
	return (player_omega * t.orbit_r - target_vt) * minf(1.0, dt * settings.orbit_brake_rate)

## 공중: 총 가속을 질량 편향 비율로 나눈다(발판 몫, 플레이어 몫). 처음 catch_brake_time 동안 반동 반대 방향 속도를 감쇠(Catch Brake).
func _apply_air_beam(dt: float) -> void:
	var t := tether
	air_hold_elapsed += dt
	var sign := 1.0 if mode == Mode.REPEL else -1.0
	var origin := player_position()
	var offset := t.world_position() - origin
	var u := offset.normalized() if offset.length() > 0.001 else PolarMath.radial_unit(origin)
	var shares := t.get_recoil_shares()
	var total := settings.air_total_accel
	var p_dir := -sign * u # 척력: 플레이어는 대상 반대쪽, 인력: 대상 쪽
	if air_hold_elapsed <= settings.catch_brake_time:
		var v: Vector2 = player.velocity
		var against := v.dot(p_dir)
		if against < 0.0:
			player.apply_recoil_velocity(-p_dir * against * minf(1.0, dt * settings.catch_brake_rate))
	var pa := p_dir * total * shares.y
	player.apply_recoil_velocity(pa * dt)
	last_player_accel = pa
	var ta := u * total * shares.x * sign
	t.apply_velocity_change(ta * dt)
	last_beam_accel = ta
	fusion_guide = BeamTargeting.fusion_partner(t, field.get_platforms())

# ── 질의 ────────────────────────────────────────────────────────────────
func is_player_grounded() -> bool:
	var support := grounded_platform()
	return is_instance_valid(support) and not support.removed

func grounded_platform() -> OrbitPlatform:
	if player != null and player.has_method(&"grounded_platform"):
		return player.grounded_platform()
	return null

func player_position() -> Vector2:
	return player.position if player != null else Vector2.ZERO

## 표시용 발사 원점. 락온·반동의 기준점은 player_position()이다.
func muzzle_position() -> Vector2:
	if is_instance_valid(_mount) and _mount.has_method(&"aim_gun"):
		var firing := is_instance_valid(tether)
		var target := tether.world_position() if firing else aim_world
		return _mount.aim_gun(target, equipped, firing)
	var pos := player_position()
	var h: float = player.get("body_height") if player != null and player.get("body_height") != null else 25.0
	return pos + PolarMath.radial_unit(pos) * roundf(h * 0.5)

func can_start_beam() -> bool:
	return not overheated and energy > settings.energy_min_to_fire

func is_beaming() -> bool:
	return tether != null

## 0.4초 고스트 호(월드 px). 대상(래치 또는 락온)의 현재 극좌표 속도 + 지금 거는 빔 가속, 플레이어 이동분을 뺀 상대 궤적.
func ghost_points() -> PackedVector2Array:
	var raw: Object = tether if is_instance_valid(tether) else (hovered if is_instance_valid(hovered) else null)
	var t := raw as OrbitPlatform
	if t == null or t.removed:
		return PackedVector2Array()
	var pos := t.world_position()
	var acc := Vector2.ZERO
	if tether != null:
		acc = Vector2(last_beam_accel.dot(PolarMath.radial_unit(pos)), last_beam_accel.dot(PolarMath.tangent_unit(pos)))
	var pts := BeamTargeting.ghost_arc(t.orbit_r, t.orbit_theta, t.get_polar_velocity(), acc, settings.ghost_arc_seconds, GHOST_SAMPLES)
	# 카메라가 플레이어를 따라가므로 플레이어 기준 상대 궤적으로 보여 준다(공전 이동분 제거)
	var pv: Vector2 = player.velocity if player != null else Vector2.ZERO
	for i in pts.size():
		pts[i] -= pv * settings.ghost_arc_seconds * float(i) / float(GHOST_SAMPLES)
	return pts

## 커서 원형 게이지 상태(GDD §9-4). 셰이더·그리기는 이 값만 읽는다. 사양: GravgunGaugeSpec.
## ratio = energy / energy_max(보간 없음), palette = GravgunGaugeSpec.Palette, flash = 착지 회복 표시 남은 비율(1 → 0), flash_hold = 링 전체 섬광 구간인지.
func gauge_state() -> Dictionary:
	var ratio := clampf(energy / maxf(settings.energy_max, 0.001), 0.0, 1.0)
	var grounded := is_player_grounded()
	var palette := GravgunGaugeSpec.Palette.GROUND_IDLE
	if overheated or (not is_beaming() and not can_start_beam()):
		palette = GravgunGaugeSpec.Palette.UNAVAILABLE
	elif grounded:
		palette = GravgunGaugeSpec.Palette.GROUND_BEAM if is_beaming() else GravgunGaugeSpec.Palette.GROUND_IDLE
	else:
		palette = GravgunGaugeSpec.Palette.AIR_BEAM if is_beaming() else GravgunGaugeSpec.Palette.AIR_IDLE
	var flash := refill_flash / GravgunGaugeSpec.REFILL_SECONDS
	return {
		"ratio": ratio,
		"palette": palette,
		"color": GravgunGaugeSpec.color_for(palette),
		"flash": flash,
		"flash_hold": refill_flash > GravgunGaugeSpec.REFILL_SECONDS - GravgunGaugeSpec.FLASH_HOLD,
	}

func _update_beam_visual() -> void:
	if beam_visual == null or player == null:
		return
	var muzzle := muzzle_position()
	if tether != null and is_instance_valid(tether):
		_beam_end_point = tether.world_position()
	if beam_visual.visible:
		beam_visual.set_endpoints(muzzle, _beam_end_point)

func _emit_energy() -> void:
	var key := Vector3(roundf(energy * 10.0), float(overheated), 0)
	if key != _last_energy_sent:
		_last_energy_sent = key
		EventBus.beam_energy_changed.emit(energy, settings.energy_max, overheated)
