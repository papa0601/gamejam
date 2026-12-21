class_name PlayerBody
extends PlayerPlaceholder

## 플레이어 물리 몸체(극좌표). PlayerPlaceholder(hl-godot-architect, 우주인 SpriteFrames·set_visual_state)를 상속해
## 시각 노드를 그대로 쓰고, 물리만 더한다. place_at_polar(r, θ), r, theta 인터페이스 유지.
## 기준: 프로토타입 HTML step / executeJump, papa0601 penrose(Booster.js). 고정 타임스텝(_physics_process 60Hz).
## 연결(hl-godot-architect 요청): scenes/player/player.tscn의 루트 스크립트를 이 파일로 바꾼다.
##
## ── 단위(WorldScale) ── position·velocity·치수는 논리 px. r(고도)·place_at_polar·EventBus.altitude_changed의 r은 GDD 단위.
## ── 치수 API (hl-spaghetti-shader) ── 논리 px. 충돌 = 가시 1:1 (직립 16×25).
##   body_width, body_height: 지금 충돌·표시 폭/키 (웅크림·쉘터 압축 반영)
##   natural_height: 웅크림·압축 전 키, stretch: 스파게티화 배율 1~3, compressed: 쉘터 천장에 눌린 상태
##   visible_height() = ceil(body_height): 쉘터 판정·EventBus height_px가 쓰는 정수 가시 키(render 계약)
##   자식 중 set_dimensions(width, height, stretch, bend, compressed)가 있는 노드(render astronaut_visual)에
##   치수가 바뀔 때 직접 넘기고, 쉘터 진입 가능 여부는 그 노드의 set_clearance(can_enter)로 넘긴다.
##   signal dimensions_changed(body_width, body_height, stretch, compressed)  (반올림 px 또는 compressed가 바뀔 때)
##   + EventBus.player_dimensions_changed(height_px, width_px)
## ── 중력총 API (hl-gravgun-designer) ──
##   is_grounded() -> bool (발판 위 또는 코요테), grounded_platform() -> OrbitPlatform, get_player_mass() -> float,
##   apply_recoil_velocity(delta_v: Vector2) 공중 반동, velocity (월드 단위/초)
## ── 펜로즈 부스터·다이빙 (GDD §9-3) ──
##   잔해 근접 자동 획득 → 공중 Space: r ≤ R_ERGO 펜로즈 부스트 / 밖이면 운동량 밀기. E/Shift 질량추 경로 없음.
##   DiveTime: 잔해를 든 채 에르고스피어 샤프트로 떨어지면 SimClock.dive_scale만 줄어든다(Engine.time_scale 불변).
##   Horizon Skim Grace: 발끝이 지평선 skim_gap 안이면 즉사 대신 R_EH + skim_floor에 붙잡혀 실시간 skim_time(0.46s) 유예.
##   signal dive_state_changed(dive_charge, skim_active, skim_left)  연출(shader·architect)이 읽는다. 같은 값은 SimClock에도 있다.
##   simulate(dt, input, raw_dt): dt = sim_delta(물리), raw_dt = raw_delta(유예 타이머). 생략하면 raw_dt = dt.

signal dimensions_changed(body_width: float, body_height: float, stretch: float, compressed: bool)
signal dive_state_changed(dive_charge: float, skim_active: bool, skim_left: float)

const PENROSE_LANDING_LOOKAHEAD := 0.1 ## papa JUMP_BUFFER_TIME, 시뮬레이션 초
const BEND_MAX := 6.0 ## 머리 수평 휨 최대(px), 잠정

var data: GameDataSet
var field: PlatformField
var penrose: TinaPenroseRules
var dive: TinaPenroseRules.DiveTime
var auto_input := true ## false면 Input을 읽지 않는다(테스트가 simulate()에 직접 입력)

var velocity := Vector2.ZERO
var grounded_on: OrbitPlatform
var local_offset := 0.0
var coyote_timer := 0.0
var since_landing := 99.0
var charging := false
var charge_time := 0.0
var crouch_factor := 1.0
var stretch := 1.0
var natural_height := 25.0
var body_height := 25.0
var body_width := 16.0
var compressed := false
var compressed_energy := 0.0
var facing := 1
var held_debris: PenroseDebris
var fall_peak_r := 0.0
var dead := false
var preview_points := PackedVector2Array()
var penrose_power := 0.0
var penrose_heat := 0.0
var last_jump := {} ## 테스트·디버그용: efficiency, elastic, snap, v_base, platform_recoil
var last_penrose := {} ## kind, power, raw_power, speed, reach, skim
var dive_charge := 0.0 ## 0~1 다이빙 응축도(연출용)
var skim_active := false
var skim_left := 0.0 ## 남은 유예(실시간 초)
var skim_used := false ## 한 번의 낙하에 유예는 한 번(착지·발동하면 다시 가능)

var _pending_press := false
var _pending_release := false
var _last_dims := Vector2i(-1, -1)
var _last_compressed := false
var _last_can_enter := -1
var _last_time_scale := 1.0
var _preview: Node2D
var _visual: Node
var _last_bend := 0
var _raw_dt := 0.0
var _last_dive_signal := Vector3(-1.0, -1.0, -1.0)

func _ready() -> void:
	super._ready()
	data = WorldScale.px_data(GameData.data)
	penrose = TinaPenroseRules.from_data(data.penrose, data.gravity)
	dive = TinaPenroseRules.DiveTime.new(penrose)
	SimClock.reset()
	natural_height = data.jump.player_base_height
	body_height = natural_height
	body_width = data.jump.player_base_width
	if not EventBus.hitstop_requested.is_connected(SimClock.request_hitstop):
		EventBus.hitstop_requested.connect(SimClock.request_hitstop)
	_preview = preload("res://scripts/physics/penrose_preview.gd").new()
	_preview.name = "PenrosePreview"
	add_child(_preview)

func _exit_tree() -> void:
	if EventBus.hitstop_requested.is_connected(SimClock.request_hitstop):
		EventBus.hitstop_requested.disconnect(SimClock.request_hitstop)
	SimClock.reset()

## 디버그·초기 배치. 공중에 놓이고, 바로 아래 발판 윗면이면 다음 스텝에 착지한다.
func place_at_polar(new_r: float, new_theta: float) -> void:
	if grounded_on != null:
		grounded_on.rider = null
	grounded_on = null
	charging = false
	coyote_timer = 0.0
	dead = false
	r = new_r # GDD 고도 단위
	theta = PolarMath.wrap_angle(new_theta)
	position = PolarMath.to_world(WorldScale.to_px(r), theta)
	rotation = theta
	velocity = Vector2.ZERO
	fall_peak_r = position.length()
	_end_skim()
	skim_used = false
	crouch_factor = 1.0
	compressed = false
	compressed_energy = 0.0
	_update_dimensions(0.0, {})
	_finish_step(0.0)
	queue_redraw()

# ── 공개 질의 ─────────────────────────────────────────────────────────────
func is_grounded() -> bool:
	return grounded_on != null or coyote_timer > 0.0

func grounded_platform() -> OrbitPlatform:
	return grounded_on

func get_player_mass() -> float:
	# §9-3: 질량추(E/Shift) 폐지. 잔해를 들어도 플레이어 질량은 그대로다.
	return data.jump.player_mass

## 중력총 공중 반동(방안 B 비율은 gravgun 쪽이 계산해서 넘긴다). 접지 중에는 무시(반동 0%).
func apply_recoil_velocity(delta_v: Vector2) -> void:
	if grounded_on == null:
		velocity += delta_v

## 쉘터 판정용 가시 키(정수 논리 px). render 계약: 외곽선 포함 최종 높이 = ceil(body_height)
static func visible_height_of(h: float) -> int:
	return ceili(h - 0.0001)

func visible_height() -> int:
	return visible_height_of(body_height)

## 머리 수평 휨(px, render set_dimensions의 bend). 잠정: 국소 공전 대비 접선 상대속도에 뒤처짐 × 스파게티화 정도.
func compute_bend() -> float:
	var et := PolarMath.tangent_unit(position)
	var rel := velocity.dot(et) - (OrbitalPhysics.orbit_speed(data.gravity, position.length()) if grounded_on == null else grounded_on.tangent_speed())
	return -clampf(rel / PhysicsDefaults.BEND_SPEED_REFERENCE, -1.0, 1.0) * BEND_MAX * clampf((stretch - 1.0) / PhysicsDefaults.STRETCH_EXTRA, 0.0, 1.0)

## render의 우주인 표시 노드(set_dimensions가 있는 자식). architect가 %Player 아래 astronaut_visual.tscn을 넣으면 잡힌다.
func _render_visual() -> Node:
	if _visual != null and is_instance_valid(_visual):
		return _visual
	for child in get_children():
		if child.has_method("set_dimensions"):
			_visual = child
			return _visual
	return null

func center_radius() -> float:
	return position.length() + body_height * 0.5

func fall_speed() -> float:
	return -velocity.dot(PolarMath.radial_unit(position))

func penrose_mode() -> StringName:
	if held_debris == null or dead:
		return &""
	return &"penrose" if penrose.in_ergosphere(center_radius()) else &"push"

func penrose_usable() -> bool:
	return grounded_on == null and coyote_timer <= 0.0 and (fall_speed() > 0.0 or skim_active)

## 발끝과 지평선 사이 거리(px)
func feet_gap() -> float:
	return position.length() - penrose.hole

func current_drop() -> float:
	return maxf(0.0, fall_peak_r - position.length())

# ── 루프 ────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if field == null or not is_instance_valid(field):
		field = get_tree().get_first_node_in_group(&"hl_platform_field") as PlatformField
	if not auto_input:
		return
	_pending_press = _pending_press or Input.is_action_just_pressed(&"jump")
	_pending_release = _pending_release or Input.is_action_just_released(&"jump")
	var input := {
		"move": Input.get_axis(&"move_left", &"move_right"),
		"jump_pressed": _pending_press,
		"jump_released": _pending_release,
		"jump_held": Input.is_action_pressed(&"jump"),
	}
	var dt := SimClock.step(delta)
	if dt <= 0.0:
		EventBus.altitude_changed.emit(r, theta)
		return
	_pending_press = false
	_pending_release = false
	simulate(dt, input, SimClock.raw_delta)

## 시뮬레이션 한 스텝. input = {move: -1~1, jump_pressed, jump_released, jump_held}
## dt = sim_delta(물리), raw_dt = raw_delta(실시간 유예 타이머). raw_dt < 0이면 dt와 같다고 본다(테스트 편의).
func simulate(dt: float, input: Dictionary, raw_dt := -1.0) -> void:
	if dead or dt <= 0.0:
		return
	_raw_dt = dt if raw_dt < 0.0 else raw_dt
	if skim_active:
		skim_left = maxf(0.0, skim_left - _raw_dt)
		if skim_left <= 0.0:
			_fall_into_horizon() # 유예 0.46s(실시간) 초과 → 게임오버
			return
	var move: float = input.get("move", 0.0)
	if move != 0.0:
		facing = 1 if move > 0.0 else -1
	since_landing += dt
	if grounded_on == null:
		coyote_timer = maxf(0.0, coyote_timer - dt)
		if coyote_timer <= 0.0:
			charging = false

	if input.get("jump_pressed", false):
		_update_pickup()
		if is_grounded():
			charging = true
			charge_time = 0.0
			set_visual_state(&"charging", true, facing)
		elif held_debris != null:
			try_penrose(move)
	if charging:
		charge_time = minf(charge_time + dt, data.jump.charge_full_time)
	if input.get("jump_released", false) and charging:
		execute_jump(move)
		charging = false

	_update_dimensions(dt, input)
	if grounded_on != null:
		_step_grounded(dt, move, input)
	else:
		_step_air(dt, move)
	if dead:
		return
	_update_pickup()
	_update_penrose_state()
	_finish_step(move)

func _update_dimensions(dt: float, input: Dictionary) -> void:
	var g := data.gravity
	var j := data.jump
	var rr := maxf(position.length(), g.r_event_horizon)
	stretch = 1.0
	if rr < j.stretch_start_r:
		stretch = 1.0 + pow((j.stretch_start_r - rr) / (j.stretch_start_r - g.r_event_horizon), j.stretch_exponent) * PhysicsDefaults.STRETCH_EXTRA
	stretch = clampf(stretch, 1.0, 1.0 + PhysicsDefaults.STRETCH_EXTRA)
	natural_height = j.player_base_height * stretch
	# 웅크림: 지상 차징, 또는 공중에서 잔해 없이 Space 홀드(쉘터 진입 보조)
	var crouch: bool = charging or (grounded_on == null and held_debris == null and input.get("jump_held", false))
	var crouch_target := j.crouch_factor if crouch else 1.0
	crouch_factor = lerpf(crouch_factor, crouch_target, minf(1.0, dt * PhysicsDefaults.CROUCH_LERP))
	if absf(crouch_factor - crouch_target) < 0.004: # 끝에서 붙인다: 25 × 0.52 = 정확히 13px(쉘터 H 13 진입)
		crouch_factor = crouch_target
	body_height = natural_height * crouch_factor
	body_width = maxf(j.min_width, (j.player_base_width / pow(stretch, j.width_exponent)) * (1.0 + (1.0 - crouch_factor) * PhysicsDefaults.CROUCH_WIDEN))
	compressed = false

func _step_grounded(dt: float, move: float, input: Dictionary) -> void:
	var p := grounded_on
	var crouched: bool = charging or input.get("jump_held", false)
	var walk := data.jump.crouch_walk_speed if crouched else data.jump.walk_speed
	local_offset += move * walk * dt
	if absf(local_offset) > p.surface_width * 0.5 + body_width * PhysicsDefaults.WALK_OFF_SLACK:
		var et := p.tangent_unit()
		velocity = et * (p.tangent_speed() + move * walk * 0.35)
		var snap := _take_snap()
		if snap > 0.0:
			velocity += p.radial_unit() * snap # 쉘터 밖으로 걸어 나오는 순간 압축 스냅
		_leave_ground(true)
		return
	position = p.world_position() + p.tangent_unit() * local_offset
	velocity = p.get_world_velocity()
	# 쉘터 안: 지금 키(웅크림 반영)가 천장 H를 넘으면 천장에 눌린다(키 = H, 압축 에너지 축적)
	if p.is_shelter() and visible_height_of(body_height) > p.shelter_clearance:
		body_height = p.shelter_clearance
		compressed = true
		compressed_energy = minf(1.0, compressed_energy + dt * PhysicsDefaults.SHELTER_COMPRESS_RATE)

func _take_snap() -> float:
	if compressed_energy <= PhysicsDefaults.SHELTER_SNAP_MIN:
		compressed_energy = 0.0
		return 0.0
	var snap := compressed_energy * data.jump.shelter_snap_speed
	compressed_energy = 0.0
	return snap

func _step_air(dt: float, move: float) -> void:
	var g := data.gravity
	var prev_r := position.length()
	var res := OrbitalPhysics.integrate_air(g, position, velocity, move, dt, data.jump.air_control)
	position = res[0]
	velocity = res[1]
	var new_r := position.length()
	var er := PolarMath.radial_unit(position)
	var v_rad := velocity.dot(er)
	fall_peak_r = maxf(fall_peak_r, new_r)
	if not skim_active and not skim_used and v_rad < 0.0 and new_r <= penrose.hole + penrose.skim_gap and penrose_mode() == &"penrose":
		_begin_skim()
	if skim_active:
		# 지평선에 붙잡힌 채 미끄러진다: 발끝 반경 하한 고정 + 낙하 속도 실시간 감쇠
		var floor_r := penrose.hole + penrose.skim_floor
		if new_r < floor_r:
			position = er * floor_r
			new_r = floor_r
		if v_rad < 0.0:
			velocity -= er * v_rad * (1.0 - pow(penrose.skim_fall_keep, _raw_dt))
		return
	if new_r < g.r_event_horizon:
		_fall_into_horizon()
		return
	if v_rad >= 0.0 or field == null:
		return
	var p_theta := atan2(position.x, -position.y)
	for p in field.platforms:
		if p.removed or absf(p.orbit_r - new_r) > PhysicsDefaults.LANDING_RADIAL_BAND:
			continue
		var arc := p.arc_offset_of(p_theta)
		if absf(arc) > p.surface_width * 0.5 + PhysicsDefaults.LANDING_EDGE_SLACK:
			continue
		if prev_r >= p.orbit_r - PhysicsDefaults.LANDING_TOLERANCE and new_r <= p.orbit_r + PhysicsDefaults.LANDING_TOLERANCE:
			if p.is_shelter() and visible_height() > p.shelter_clearance:
				velocity += er * data.jump.shelter_reject_speed # 키 초과: 튕겨 냄
				break
			_land(p, arc, v_rad)
			break

func _begin_skim() -> void:
	skim_active = true
	skim_used = true
	skim_left = penrose.skim_time

func _end_skim() -> void:
	skim_active = false
	skim_left = 0.0

func _land(p: OrbitPlatform, arc: float, v_rad: float) -> void:
	skim_used = false
	grounded_on = p
	p.rider = self
	local_offset = clampf(arc, -p.surface_width * 0.48, p.surface_width * 0.48)
	var m := get_player_mass()
	p.vr -= (m / (p.mass + m)) * absf(v_rad) * PhysicsDefaults.LANDING_RECOIL_SHARE
	p.on_landed()
	since_landing = 0.0
	coyote_timer = 0.0
	position = p.world_position() + p.tangent_unit() * local_offset
	fall_peak_r = position.length()
	EventBus.player_landed.emit(p, p.mass_class, absf(v_rad))
	set_visual_state(&"landing", true, facing)

func _leave_ground(with_coyote: bool) -> void:
	if grounded_on != null:
		grounded_on.rider = null
	grounded_on = null
	coyote_timer = data.jump.coyote_time if with_coyote else 0.0
	fall_peak_r = position.length()
	EventBus.player_airborne.emit()
	set_visual_state(&"airborne", true, facing)

## 발판이 사라짐(부서짐·지평선 아래·합성 흡수)
func on_ground_lost(p: OrbitPlatform) -> void:
	if grounded_on != p:
		return
	velocity = p.get_world_velocity()
	_leave_ground(true)

func transfer_ground(from_platform: OrbitPlatform, to_platform: OrbitPlatform) -> void:
	if grounded_on != from_platform:
		return
	grounded_on = to_platform
	to_platform.rider = self
	local_offset = clampf(to_platform.arc_offset_of(atan2(position.x, -position.y)), -to_platform.surface_width * 0.48, to_platform.surface_width * 0.48)

## 작용·반작용 점프 + 경량 보정 1·2 + 쉘터 압축 스냅
func execute_jump(move: float) -> void:
	var p := grounded_on
	if p == null and coyote_timer <= 0.0:
		return
	var j := data.jump
	var er := PolarMath.radial_unit(position)
	var et := Vector2(-er.y, er.x)
	var m := get_player_mass()
	var big_m := p.mass if p != null else PhysicsDefaults.GROUNDLESS_PLATFORM_MASS
	var v_base := j.base_jump_speed * OrbitalPhysics.charge_ratio(j, charge_time)
	var eff := OrbitalPhysics.jump_efficiency(big_m, m, j.min_jump_efficiency)
	var elastic := false
	if p != null and p.mass_class == &"light":
		var e := OrbitalPhysics.elastic_efficiency(j, since_landing)
		if e > 0.0:
			eff = maxf(eff, e)
			elastic = true
	var snap := _take_snap()
	var inherited := p.tangent_speed() if p != null else velocity.dot(et) / PhysicsDefaults.INHERITED_TANGENT_SHARE
	velocity = er * (v_base * eff + snap) + et * (inherited * PhysicsDefaults.INHERITED_TANGENT_SHARE + move * j.jump_tangent_input)
	var recoil := 0.0
	if p != null:
		recoil = OrbitalPhysics.jump_platform_recoil(m, big_m, v_base)
		p.vr -= recoil
		p.flash = 0.24
		if p.gimmick == PlatformTypeDef.Gimmick.BREAKABLE:
			p.shatter()
	last_jump = {"efficiency": eff, "elastic": elastic, "snap": snap, "v_base": v_base, "platform_recoil": recoil}
	EventBus.player_jumped.emit(p, eff, elastic, snap > 0.0)
	charging = false
	charge_time = 0.0
	_leave_ground(false)

# ── 펜로즈 도약 (papa 방식) ─────────────────────────────────────────────
func _update_pickup() -> void:
	if held_debris != null:
		if not is_instance_valid(held_debris):
			held_debris = null
			return
		var cr := center_radius()
		held_debris.carry_at(cr, theta - penrose.carry_side / maxf(cr, 1.0))
		return
	if field == null:
		return
	var center := position + PolarMath.radial_unit(position) * body_height * 0.5
	for d in field.get_available_debris():
		if center.distance_to(PolarMath.to_world(d.orbit_r, d.orbit_theta)) <= penrose.pickup_distance:
			held_debris = d
			d.pick_up()
			var cr := center_radius()
			d.carry_at(cr, theta - penrose.carry_side / maxf(cr, 1.0))
			EventBus.penrose_debris_picked.emit(d, d.weight)
			break

## 공중 Space: 에르고스피어 안이면 펜로즈(세기 = 낙하 높이 × 가까움), 밖이면 밀기 반동
func try_penrose(move: float) -> bool:
	var mode := penrose_mode()
	if mode == &"" or not penrose_usable() or (not skim_active and _landing_imminent()):
		return false
	var er := PolarMath.radial_unit(position)
	var et := Vector2(-er.y, er.x)
	var cr := center_radius()
	var speed := 0.0
	var shown := 0.0
	var raw := 0.0
	var reach := 0.0
	var skimmed := skim_active
	if mode == &"penrose":
		var profile := _penrose_launch_profile(cr)
		raw = profile.power
		reach = profile.reach
		speed = profile.speed
		shown = sqrt(raw) # papa: 약한 부스트도 손맛은 나게
	else:
		speed = penrose.push_launch_speed(velocity.dot(er), held_debris.weight)
		shown = 0.2 * held_debris.weight
	var tangential := velocity.dot(et) + move * data.jump.penrose_tangent_input
	velocity = er * speed + et * tangential
	held_debris.release_fall(penrose.debris_fall_start)
	held_debris = null
	_end_skim()
	skim_used = false
	fall_peak_r = position.length()
	last_penrose = {"kind": mode, "power": shown, "raw_power": raw, "speed": speed, "reach": reach, "skim": skimmed}
	var hold := penrose.hit_stop_for(mode, shown)
	if hold > 0.0:
		SimClock.request_hitstop(hold)
		EventBus.hitstop_requested.emit(hold)
	if mode == &"penrose":
		var strength := roundf((PhysicsDefaults.SHAKE_INTENSITY_MIN + PhysicsDefaults.SHAKE_INTENSITY_PER_POWER * shown) * 480.0)
		EventBus.camera_shake_requested.emit(strength, (PhysicsDefaults.SHAKE_MS_MIN + PhysicsDefaults.SHAKE_MS_PER_POWER * shown) / 1000.0)
	EventBus.penrose_leap_fired.emit(mode, shown, position)
	set_visual_state(&"airborne", true, facing)
	return true

## 발사와 예측 모두 같은 유예 보정과 중력 적분을 사용한다.
func _penrose_launch_profile(radius: float) -> Dictionary:
	var near := penrose.closeness(radius)
	var drop := current_drop()
	var power := penrose.boost_power(drop, near)
	var reach := penrose.boost_reach(drop, near, radius)
	if skim_active:
		power = maxf(power, penrose.skim_power(1.0 - skim_left / penrose.skim_time))
		reach = maxf(reach, penrose.boost_reach(penrose.full_drop * power, 1.0, radius))
	var speed := OrbitalPhysics.speed_to_reach(data.gravity, radius, reach)
	return {"power": power, "reach": reach, "speed": speed * penrose.skim_speed_mult if skim_active else speed}

## 착지 직전 Space는 부스터를 소비하지 않는다(papa jump_comes_first).
func _landing_imminent() -> bool:
	if field == null:
		return false
	var rr := position.length()
	var t := PENROSE_LANDING_LOOKAHEAD
	var soon := rr - fall_speed() * t - 0.5 * OrbitalPhysics.gravity_accel(data.gravity, rr) * t * t
	var angle := PolarMath.to_polar(position).y
	for p in field.platforms:
		if p.removed or p.orbit_r > rr or p.orbit_r < soon:
			continue
		if p.is_shelter() and visible_height() > p.shelter_clearance:
			continue
		if absf(p.arc_offset_of(angle)) <= p.surface_width * 0.5 + PhysicsDefaults.LANDING_EDGE_SLACK:
			return true
	return false

## 블랙홀까지 막는 발판 없이 떨어지는 중인지(papa inShaft)
func in_shaft() -> bool:
	if field == null:
		return true
	var rr := position.length()
	var p_theta := atan2(position.x, -position.y)
	for p in field.platforms:
		if p.removed or p.orbit_r >= rr:
			continue
		if absf(p.arc_offset_of(p_theta)) < p.surface_width * 0.5 + body_width * 0.5:
			return false
	return true

func _update_penrose_state() -> void:
	var mode := penrose_mode()
	var falling := penrose_usable()
	penrose_power = 0.0
	penrose_heat = 0.0
	if mode == &"penrose":
		var near := penrose.closeness(center_radius())
		penrose_power = penrose.boost_power(current_drop(), near)
		penrose_heat = penrose.boost_heat(current_drop(), near)
		EventBus.penrose_leap_charged.emit(penrose_power, penrose_heat)
	if skim_active:
		dive_charge = 1.0 # 유예 중: 슬로우 배속은 진입 직전 값 유지
	elif mode == &"penrose" and falling and in_shaft():
		dive.dive(feet_gap(), fall_speed())
		dive_charge = dive.charge_for(feet_gap())
	else:
		dive.release()
		dive_charge = 0.0
	SimClock.dive_scale = dive.scale
	_publish_dive_state()
	if absf(dive.scale - _last_time_scale) > 0.001:
		_last_time_scale = dive.scale
		EventBus.penrose_time_scale_changed.emit(dive.scale)
	preview_points = predict_penrose_path() if (mode == &"penrose" and falling) else PackedVector2Array()
	if _preview != null:
		_preview.queue_redraw()

## 지금 펜로즈를 쓰면 날아갈 궤적(월드 좌표). 슬로우가 풀리는 시간까지 반영(papa predict).
func predict_penrose_path() -> PackedVector2Array:
	var points := PackedVector2Array()
	var er := PolarMath.radial_unit(position)
	var et := Vector2(-er.y, er.x)
	var cr := center_radius()
	var speed: float = _penrose_launch_profile(cr).speed
	var pos := position
	var vel := er * speed + et * velocity.dot(et)
	var base_dt := 1.0 / float(Engine.physics_ticks_per_second)
	points.append(pos)
	for i in penrose.preview_steps:
		var res := OrbitalPhysics.integrate_air(data.gravity, pos, vel, 0.0, base_dt * dive.scale_after(i))
		pos = res[0]
		vel = res[1]
		points.append(pos)
		if pos.length() < penrose.hole:
			break
	return points

## 다이빙 상태를 SimClock에 쓰고, 바뀌었으면 신호로 알린다(연출은 raw_delta로 보간).
func _publish_dive_state() -> void:
	SimClock.dive_charge = dive_charge
	SimClock.skim_active = skim_active
	SimClock.skim_left = skim_left
	var now := Vector3(snappedf(dive_charge, 0.01), 1.0 if skim_active else 0.0, snappedf(skim_left, 0.01))
	if now != _last_dive_signal:
		_last_dive_signal = now
		dive_state_changed.emit(dive_charge, skim_active, skim_left)

func _fall_into_horizon() -> void:
	dead = true
	_end_skim()
	dive_charge = 0.0
	dive.reset()
	SimClock.dive_scale = 1.0
	_publish_dive_state()
	r = WorldScale.to_gdd(position.length())
	theta = atan2(position.x, -position.y)
	EventBus.altitude_changed.emit(r, theta)
	EventBus.player_fell_into_horizon.emit()

# ── 마무리: 상태 동기화·신호 ────────────────────────────────────────────
func _finish_step(move: float) -> void:
	r = WorldScale.to_gdd(position.length())
	theta = atan2(position.x, -position.y)
	rotation = theta
	EventBus.altitude_changed.emit(r, theta)
	var dims := Vector2i(roundi(body_width), visible_height())
	var bend := compute_bend()
	var bend_px := roundi(bend)
	if dims != _last_dims or compressed != _last_compressed or bend_px != _last_bend:
		var size_changed := dims != _last_dims or compressed != _last_compressed
		_last_dims = dims
		_last_compressed = compressed
		_last_bend = bend_px
		var visual := _render_visual()
		if visual != null:
			visual.set_dimensions(body_width, body_height, stretch, bend, compressed)
		if size_changed:
			dimensions_changed.emit(body_width, body_height, stretch, compressed)
			EventBus.player_dimensions_changed.emit(dims.y, dims.x)
	_update_shelter_clearance()
	_update_visual_state(move)

func _update_shelter_clearance() -> void:
	var clearance: float = data.platform_types[&"shelter"].shelter_clearance if data.platform_types.has(&"shelter") else 19.0
	if field != null:
		var s := field.nearest_shelter(position, PhysicsDefaults.SHELTER_PROBE_RANGE)
		if s != null:
			clearance = s.shelter_clearance
	var can_enter := 1 if visible_height() <= clearance else 0
	if can_enter != _last_can_enter:
		_last_can_enter = can_enter
		EventBus.shelter_clearance_changed.emit(can_enter == 1)
		var visual := _render_visual()
		if visual != null and visual.has_method("set_clearance"):
			visual.set_clearance(can_enter == 1)

## 표시 상태 전이(보고서 참고): 공중 → airborne / 접지+차징 → charging / 착지 직후 → landing(애니 끝나면 idle)
## / 접지+이동 입력 → move / 그 밖 → idle. facing = 마지막으로 누른 A/D 방향(놓아도 유지).
func _update_visual_state(move: float) -> void:
	var state := &"idle"
	if grounded_on == null:
		state = &"airborne"
	elif charging:
		state = &"charging"
	elif move != 0.0:
		state = &"move"
	elif visual_state == &"landing":
		state = &"landing"
	set_visual_state(state, false, facing)
