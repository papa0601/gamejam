class_name PlatformField
extends Node

## 발판 생태계: 초기 궤도 채우기, 외곽 파편 유입, 안쪽 궤도 수축(지속 추락), R_EH 아래 제거, 경량 강착 합성,
## 펜로즈 잔해 공급. 원칙 4: 인위적 리스폰(제자리 부활) 없음. 새 발판·잔해는 바깥(위)에서만 들어온다.
## 기준: 프로토타입 HTML initWorld / sectorPlatformAt / step 스포너. 배치 수치는 추후 level-ecologist.
## 연결(hl-godot-architect 요청): bootstrap이 만들고 setup(data, %Platforms, %Pickups) 호출.
## process_physics_priority가 플레이어보다 낮아(-10) 매 물리 프레임 발판을 먼저 움직인다.

## GDD §9-1(2026-12-19): 발판 밀도(PhysicsTuning.density_scale), 다이빙 샤프트, R_TARGET 10000 상층 공급, 발판 간 충돌 없음
## (경량 강착 합성만 거리 겹침 판정). §9-2: swallow_tutorial_platforms()로 튜토리얼 발판을 블랙홀로 삼킨다.

signal platform_removed(platform: OrbitPlatform)
signal tutorial_swallow_finished ## 삼키기 시작한 튜토리얼 발판이 모두 제거됨

@export var seed_value := 20261219
@export var populate_on_ready := true

var data: GameDataSet
var platforms_root: Node
var pickups_root: Node
var platforms: Array[OrbitPlatform] = []
var debris: Array[PenroseDebris] = []
var penrose_rules: TinaPenroseRules
var tuning: PhysicsTuning
var _swallow_pending := 0
var rng := RandomNumberGenerator.new()
var spawn_timer := 0.0
var influx_enabled := true ## false면 외곽 유입을 멈추고 유입 시한을 0에 둔다(튜토리얼 동안, set_influx_enabled)
var fusion_count := 0
var _next_id := 1
var _player_polar := Vector2.ZERO ## (r px, θ) altitude_changed(GDD r)를 px로 바꿔 갱신

func _init() -> void:
	process_physics_priority = -10

func setup(game_data: GameDataSet, platforms_parent: Node, pickups_parent: Node) -> void:
	data = WorldScale.px_data(game_data) # 런타임 px(반경·속도 ×k)
	platforms_root = platforms_parent
	pickups_root = pickups_parent
	penrose_rules = TinaPenroseRules.from_data(data.penrose, data.gravity)
	tuning = PhysicsTuning.current()
	rng.seed = seed_value
	_player_polar = Vector2(data.gravity.r_start, 0.0)

func _ready() -> void:
	add_to_group(&"hl_platform_field")
	if data == null:
		var scene := get_tree().current_scene
		if scene != null:
			setup(GameData.data, scene.get_node_or_null("%Platforms"), scene.get_node_or_null("%Pickups"))
	if not EventBus.altitude_changed.is_connected(_on_altitude_changed):
		EventBus.altitude_changed.connect(_on_altitude_changed)
	if populate_on_ready and platforms.is_empty() and platforms_root != null:
		populate_initial(data.gravity.r_start, 0.0)

func _exit_tree() -> void:
	if EventBus.altitude_changed.is_connected(_on_altitude_changed):
		EventBus.altitude_changed.disconnect(_on_altitude_changed)

func _on_altitude_changed(r: float, theta: float) -> void:
	_player_polar = Vector2(WorldScale.to_px(r), theta)

# ── 생성 ────────────────────────────────────────────────────────────────
func spawn_platform(type_id: StringName, r: float, theta: float) -> OrbitPlatform:
	var def: PlatformTypeDef = data.platform_types.get(type_id)
	if def == null:
		push_error("PlatformField: 발판 종류 없음 %s" % type_id)
		return null
	var p := OrbitPlatform.new()
	p.setup(def, data.gravity, r, theta, _next_id, rng.randi())
	_next_id += 1
	p.shattered.connect(_on_platform_shattered)
	platforms.append(p)
	if platforms_root != null:
		platforms_root.add_child(p)
	return p

func attach_debris(host: OrbitPlatform, heavy: bool) -> PenroseDebris:
	var d := PenroseDebris.new()
	d.setup(host, heavy, penrose_rules, rng.randi_range(4, 11) if heavy else rng.randi_range(0, 3))
	d.name = "Debris_%d" % host.platform_id
	debris.append(d)
	if pickups_root != null:
		pickups_root.add_child(d)
	return d

## 섹터별 종류 선택(HTML sectorPlatformAt). &"" = 스폰 금지(외곽 파편 희박대)
func choose_type(r: float, theta: float) -> StringName:
	var g := data.gravity
	var deg := rad_to_deg(PolarMath.wrap_angle(theta))
	var abs_deg := absf(deg)
	if _is_barren(r, theta):
		return &""
	var roll := rng.randf()
	if abs_deg > g.eclipse_theta_deg:
		if roll < 0.62:
			return &"standard_light"
		if roll < 0.88:
			return &"standard_medium"
		return &"planetesimal"
	if deg > 38.0 and deg < 75.0 and roll < 0.34:
		return &"anchor"
	if deg < -38.0 and deg > -75.0:
		if roll < 0.16:
			return &"planetesimal"
		if roll < 0.54:
			return &"standard_light"
		if roll < 0.84:
			return &"standard_medium"
		return &"anchor"
	if roll < 0.11:
		return &"satellite"
	if roll < 0.24:
		return &"planetesimal"
	if roll < 0.50:
		return &"standard_light"
	if roll < 0.76:
		return &"standard_medium"
	var shelter_ok := r > g.r_ergo - WorldScale.to_px(30.0) and r < g.r_middle_band_end + WorldScale.to_px(350.0) and rng.randf() < 0.45
	return &"shelter" if shelter_ok else &"anchor"

func _is_barren(r: float, theta: float) -> bool:
	var g := data.gravity
	var deg := absf(rad_to_deg(PolarMath.wrap_angle(theta)))
	return r > g.r_middle_band_end and deg >= g.barren_theta_min_deg and deg <= g.barren_theta_max_deg

func populate_initial(start_r: float, start_theta: float) -> void:
	_populate(start_r, start_theta)

## 초기 배치 본체. 이미 있는 발판(다리 앵커, 삼켜지는 튜토리얼 코스)이 있어도 된다: 시작 발판·잔해 받침을 배열 위치가 아니라
## 직접 만든 참조로 잡고, 채우기 상한은 삼켜지는 중·제거 표시 발판을 빼고 센다. 반환: 시작 발판.
func _populate(start_r: float, start_theta: float) -> OrbitPlatform:
	var gone := 0
	for p in platforms:
		if p.swallowing or p.removed:
			gone += 1
	var start := spawn_platform(&"anchor", start_r, start_theta)
	if start != null:
		start.infall_drift = start.def.infall_drift * 0.17 # HTML 시작 발판 infallDrift 2.6
	var debris_host := spawn_platform(&"standard_light", start_r + WorldScale.to_px(105.0), start_theta + deg_to_rad(3.0))
	spawn_platform(&"standard_light", start_r + WorldScale.to_px(115.0), start_theta - deg_to_rad(4.0))
	spawn_platform(&"standard_medium", start_r + WorldScale.to_px(225.0), start_theta + deg_to_rad(1.0))
	var g := data.gravity
	var fill_limit := int(data.ecology.platform_cap * tuning.fill_cap_share) + gone
	var r := data.ecology.fill_r_min
	while r <= data.ecology.fill_r_max and platforms.size() < fill_limit:
		var count := tuning.fill_count_for(WorldScale.to_gdd(r)) # 이전 18/22/24개 × density_scale
		var step := TAU / count
		for i in count:
			if platforms.size() >= fill_limit:
				break
			var theta := PolarMath.wrap_angle(i * step + (rng.randf() - 0.5) * step * 0.65)
			if absf(r - start_r) < WorldScale.to_px(120.0) and absf(PolarMath.wrap_angle(theta - start_theta)) < 0.1:
				continue
			var abs_deg := absf(rad_to_deg(theta))
			if abs_deg > g.eclipse_theta_deg and abs_deg < 165.0 and rng.randf() < 0.52:
				continue
			var pr := maxf(data.ecology.fill_r_min, r + (rng.randf() - 0.5) * WorldScale.to_px(45.0))
			if in_dive_shaft(pr, theta, start_theta):
				continue
			var type_id := choose_type(pr, theta)
			if type_id == &"":
				continue
			var p := spawn_platform(type_id, pr, theta)
			if p != null and _blocks_dive_shaft(p, start_theta):
				_discard_last(p)
				continue
			if p != null and pr < g.r_ergo + WorldScale.to_px(720.0) and rng.randf() < data.ecology.debris_chance_fill_low:
				attach_debris(p, rng.randf() < data.ecology.debris_heavy_chance)
		r += data.ecology.fill_r_step
	# 시작 지점 근처 잔해 하나(펜로즈 도약을 바로 시험할 수 있게). 시작 발판 바로 위 경량 발판에 싣는다.
	if debris_host != null:
		attach_debris(debris_host, false)
	return start

## 다이빙 샤프트(§9-1): 시작 각도 기준 등간격 통로. 이 반경 아래(R_ERGO로 떨어지는 구간)는 초기 배치를 비운다.
## 차등 공전으로 시간이 지나면 어긋나지만, 밀도 45~50%라 통로 사이 빈 각도도 넓다.
func dive_shaft_centers(start_theta: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in tuning.dive_shaft_count:
		out.append(PolarMath.wrap_angle(start_theta + deg_to_rad(tuning.dive_shaft_offset_deg) + i * TAU / tuning.dive_shaft_count))
	return out

func in_dive_shaft(r: float, theta: float, start_theta: float) -> bool:
	if r > WorldScale.to_px(tuning.dive_shaft_r_max):
		return false
	var half := deg_to_rad(tuning.dive_shaft_width_deg) * 0.5
	for c in dive_shaft_centers(start_theta):
		if absf(PolarMath.wrap_angle(theta - c)) <= half:
			return true
	return false

## 발판 그림 폭(px, 캐릭터 척도)이 샤프트 중심선을 덮는지. 중심 θ만 보는 in_dive_shaft는 k가 작아지면(2026-12-19 0.3125)
## 같은 px 폭이 더 큰 각도를 덮어 통로를 막을 수 있어, 배치 뒤 실제 폭 + 여유 8px로 다시 본다.
func _blocks_dive_shaft(p: OrbitPlatform, start_theta: float) -> bool:
	if p.orbit_r > WorldScale.to_px(tuning.dive_shaft_r_max):
		return false
	for c in dive_shaft_centers(start_theta):
		if absf(p.arc_offset_of(c)) < p.surface_width * 0.5 + 8.0:
			return true
	return false

## 초기 배치에서 방금 만든 발판을 신호 없이 되돌린다(아직 아무도 참조하지 않음)
func _discard_last(p: OrbitPlatform) -> void:
	if not platforms.is_empty() and platforms[-1] == p:
		platforms.remove_at(platforms.size() - 1)
	p.removed = true
	if p.is_inside_tree():
		p.queue_free()
	else:
		p.call_deferred(&"free")

## 유입 주기(초, sim 시간): spawn_interval / density_scale (밀도 하향을 유입 쪽에도 적용)
func influx_interval() -> float:
	return data.ecology.spawn_interval / tuning.density_scale

## 상층에서는 현재 진행 방향의 가까운 순행 궤도에 등반 발판을 우선 공급한다.
## 그 밖의 유입은 기존 외곽·플레이어 근처 무작위 분포를 사용한다.
func spawn_influx() -> OrbitPlatform:
	if platforms.size() >= data.ecology.platform_cap:
		return null
	var g := data.gravity
	var player_r := _player_polar.x
	if player_r > g.r_middle_band_end and player_r <= g.r_target and not _is_barren(player_r, _player_polar.y):
		var climb := _spawn_upper_climb_platform()
		if climb != null:
			return climb

	var near := rng.randf() < 0.5
	var r: float
	var theta: float
	if near:
		r = clampf(_player_polar.x + data.ecology.upstream_spawn_above + rng.randf() * data.ecology.upstream_spawn_span, WorldScale.to_px(950.0), data.ecology.fill_r_max + WorldScale.to_px(30.0))
		theta = PolarMath.wrap_angle(_player_polar.y + (rng.randf() - 0.5) * data.ecology.upstream_spawn_theta)
	else:
		# 외곽 유입: 플레이어보다 바깥 띠(R_TARGET 10000에서 월드 끝에만 쌓여 340 상한을 막지 않게, PhysicsTuning)
		# 시작 반경은 가장 넓은 자동 시야 밖 — 원칙 4: 파편은 화면 밖에서 들어온다.
		r = minf(_player_polar.x + outer_spawn_offset_px(data.camera, tuning, _player_polar.x) + WorldScale.to_px(rng.randf() * tuning.outer_spawn_span), g.r_max)
		theta = PolarMath.wrap_angle(rng.randf() * TAU)
	var type_id := choose_type(r, theta)
	if type_id == &"":
		return null
	return _spawn_influx_platform(type_id, r, theta)

## 외곽 유입 최소 오프셋(px, 플레이어 반경 기준). 가장 넓은 시야(ZoomSteps.max_view_size, 1080p 1440×810)에서
## 플레이어가 화면 위에서 player_anchor_y(0.66)에 있을 때, 화면에서 행성 중심으로부터 가장 먼 점(위쪽 모서리)의
## 반경 sqrt((R + anchor·H)² + (W/2)²)보다 여유(outer_spawn_view_margin GDD)만큼 바깥. 각도가 무작위라 모서리까지 본다.
## PhysicsTuning.outer_spawn_above_player(GDD)는 하한으로 남는다. player_r_px = 플레이어 반경(px).
static func outer_spawn_offset_px(cam: CameraConfig, t: PhysicsTuning, player_r_px: float) -> float:
	var view := ZoomSteps.max_view_size(cam)
	var corner_r := Vector2(player_r_px + cam.player_anchor_y * view.y, view.x * 0.5).length()
	var outside := corner_r - player_r_px + WorldScale.to_px(t.outer_spawn_view_margin)
	return maxf(WorldScale.to_px(t.outer_spawn_above_player), outside)

func _spawn_upper_climb_platform() -> OrbitPlatform:
	var g := data.gravity
	var ecology := data.ecology
	var r := _player_polar.x
	var theta := _player_polar.y
	var min_jump_speed := data.jump.base_jump_speed * data.jump.min_jump_efficiency
	# 현재 지점의 중력으로 구한 보수적인 도약 정점 아래에 배치한다.
	var radial_step := minf(ecology.upstream_spawn_above, 0.75 * min_jump_speed * min_jump_speed / (2.0 * OrbitalPhysics.gravity_accel(g, r)))
	var target_r := r + radial_step
	var medium: PlatformTypeDef = data.platform_types.get(&"standard_medium")
	var half_width := (medium.default_width if medium != null else 80.0) * 0.5
	if medium != null and OrbitPlatform.ART_FOR_TYPE.has(&"standard_medium"):
		var span: Vector2i = OrbitPlatform.ART_SURFACE[OrbitPlatform.ART_FOR_TYPE[&"standard_medium"]]
		half_width = float(span.y - span.x) * 0.5
	# 지금 지지 발판에서 바로 완충 점프했을 때 target_r을 내려오며 지나는 각도에 맞춘다(차징·체공 동안의 상대 공전 반영).
	# 발판 반폭 × climb_wait_slack만큼 앞에 둬서, 바로 뛰어도 착지하고 기다렸다 뛰어도 맞출 수 있게 한다.
	var lead := predict_climb_lead(r, theta, target_r)
	if is_nan(lead):
		return null
	lead += tuning.climb_wait_slack * half_width / target_r
	var target_theta := PolarMath.wrap_angle(theta + lead)
	if _is_barren(target_r, target_theta):
		# 희박대 안이면 순행 방향 출구 바로 바깥에 둔다. 지지 발판이 표적보다 빨리 돌아 착지점이 앞으로 오므로
		# 플레이어가 기다리거나 앵커 위를 걸어 맞출 수 있다(발판 반폭 × climb_max_shift 이내만).
		var exit_deg := -g.barren_theta_min_deg if PolarMath.wrap_angle(target_theta) < 0.0 else g.barren_theta_max_deg
		var exit_theta := deg_to_rad(exit_deg) + 0.5 * half_width / target_r
		var shift := PolarMath.wrap_angle(exit_theta - target_theta)
		if shift <= 0.0 or shift > tuning.climb_max_shift * half_width / target_r:
			return null
		target_theta = PolarMath.wrap_angle(exit_theta)
	var window := half_width / target_r
	for p in platforms:
		if p.type_id in [&"standard_medium", &"standard_light", &"anchor"] and p.orbit_r > r + radial_step * 0.5 \
				and p.orbit_r <= target_r and absf(PolarMath.wrap_angle(p.orbit_theta - target_theta)) <= window \
				and not _is_barren(p.orbit_r, p.orbit_theta):
			return null
	return _spawn_influx_platform(&"standard_medium", target_r, target_theta)

## (r, θ)의 지지 발판에서 완충 점프로 target_r에 내려올 때, 그 시점 target_r 궤도 발판 대비 필요한 앞섬 각도(rad).
## 닿지 못하면 NAN. 플레이어 점프식(PlayerBody.execute_jump)과 같은 수식·같은 60Hz 적분을 쓴다.
func predict_climb_lead(r: float, theta: float, target_r: float) -> float:
	var g := data.gravity
	var j := data.jump
	var support := _support_below(r, theta)
	var tangent := support.tangent_speed() if support != null else OrbitalPhysics.orbit_speed(g, r)
	var eff := OrbitalPhysics.jump_efficiency(support.mass, j.player_mass, j.min_jump_efficiency) if support != null else j.min_jump_efficiency
	var t := j.charge_full_time
	var p_theta := tangent / maxf(r, g.r_event_horizon) * t
	var pos := PolarMath.to_world(r, p_theta)
	var er := PolarMath.radial_unit(pos)
	var vel := er * (j.base_jump_speed * eff) + Vector2(-er.y, er.x) * tangent * PhysicsDefaults.INHERITED_TANGENT_SHARE
	var dt := 1.0 / float(Engine.physics_ticks_per_second)
	for i in 900:
		var res := OrbitalPhysics.integrate_air(g, pos, vel, 0.0, dt, j.air_control)
		pos = res[0]
		vel = res[1]
		t += dt
		if vel.dot(PolarMath.radial_unit(pos)) < 0.0 and pos.length() <= target_r:
			var land_theta := atan2(pos.x, -pos.y)
			var platform_turn := OrbitalPhysics.orbit_speed(g, target_r) / maxf(target_r, g.r_event_horizon) * t
			return PolarMath.wrap_angle(land_theta - platform_turn)
	return NAN

func _support_below(r: float, theta: float) -> OrbitPlatform:
	for p in platforms:
		if not p.removed and absf(p.orbit_r - r) <= PhysicsDefaults.LANDING_RADIAL_BAND and absf(p.arc_offset_of(theta)) <= p.surface_width * 0.5 + PhysicsDefaults.LANDING_EDGE_SLACK:
			return p
	return null

func _spawn_influx_platform(type_id: StringName, r: float, theta: float) -> OrbitPlatform:
	var p := spawn_platform(type_id, r, theta)
	if p != null and rng.randf() < data.ecology.debris_chance_influx:
		attach_debris(p, rng.randf() < data.ecology.debris_heavy_chance)
	return p

# ── 매 스텝 ──────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if data == null:
		return
	step(SimClock.step(delta))

func step(dt: float) -> void:
	if dt <= 0.0:
		return
	var eh := data.gravity.r_event_horizon
	for i in range(platforms.size() - 1, -1, -1):
		var p := platforms[i]
		if p.removed:
			_remove_at(i)
			continue
		p.step_orbit(dt)
		if p.removed or p.orbit_r < eh - data.gravity.remove_below_eh:
			_remove_at(i)
	check_fusion()
	for p in platforms:
		p.ground_beam_pending = false # 발판 간 충돌 없음(§9-1): 접지 빔으로 겹쳐도 분리하지 않는다
	for i in range(debris.size() - 1, -1, -1):
		var d := debris[i]
		if not is_instance_valid(d) or d.is_queued_for_deletion():
			debris.remove_at(i)
			continue
		d.step(dt)
	if _swallow_pending > 0:
		var left := 0
		for p in platforms:
			if p.swallowing:
				left += 1
		if left == 0:
			_swallow_pending = 0
			tutorial_swallow_finished.emit()
	if not influx_enabled:
		spawn_timer = 0.0
		return
	var interval := influx_interval()
	spawn_timer = minf(spawn_timer + dt, interval)
	if spawn_timer >= interval and spawn_influx() != null:
		spawn_timer = 0.0

## 보정 4: 경량 2개가 겹치고 상대 속도 > fusion_min_relative_speed면 중량 1개로 합성.
## 경량만 골라 반경순으로 정렬한 뒤, 반경 차가 겹침 거리 안인 쌍만 본다(O(n log n)).
func check_fusion() -> void:
	var medium: PlatformTypeDef = data.platform_types.get(&"standard_medium")
	if medium == null:
		return
	var lights: Array[OrbitPlatform] = []
	var max_w := 0.0
	for p in platforms:
		if p.is_fusable():
			lights.append(p)
			max_w = maxf(max_w, p.surface_width)
	if lights.size() < 2:
		return
	lights.sort_custom(func(x: OrbitPlatform, y: OrbitPlatform) -> bool: return x.orbit_r < y.orbit_r)
	var consumed := {}
	for i in lights.size():
		var a := lights[i]
		if consumed.has(a):
			continue
		for j in range(i + 1, lights.size()):
			var b := lights[j]
			if b.orbit_r - a.orbit_r > max_w:
				break
			if consumed.has(b) or not a.is_fusable():
				continue
			var dist := a.world_position().distance_to(b.world_position())
			var rel := (Vector2(a.vr, a.vt) - Vector2(b.vr, b.vt)).length()
			if OrbitalPhysics.can_fuse(true, true, dist, (a.surface_width + b.surface_width) * 0.5, rel, data.jump):
				consumed[b] = true
				fuse(a, b, medium)
				break

func fuse(a: OrbitPlatform, b: OrbitPlatform, medium: PlatformTypeDef) -> void:
	var a_id := a.platform_id
	var b_id := b.platform_id
	a.ground_beam_pending = a.ground_beam_pending or b.ground_beam_pending
	a.become(medium)
	if a.art_index < 0:
		a.surface_width = minf(PhysicsDefaults.FUSED_MAX_WIDTH, (a.surface_width + b.surface_width) * 0.65)
	if b.rider != null and b.rider.has_method("transfer_ground"):
		b.rider.transfer_ground(b, a)
	for d in debris:
		if is_instance_valid(d) and d.host == b:
			d.host = a
	b.removed = true
	_remove_at(platforms.find(b))
	fusion_count += 1
	EventBus.platforms_fused.emit(a, a_id, b_id)

## 부서진 발판은 다음 step()의 루프가 removed 표시를 보고 치운다(루프 도중 배열 변경 방지).
## 위에 서 있던 플레이어는 즉시 공중으로.
func _on_platform_shattered(p: OrbitPlatform) -> void:
	EventBus.platform_shattered.emit(p)
	if p.rider != null and p.rider.has_method("on_ground_lost"):
		p.rider.on_ground_lost(p)
	p.visible = false

func _remove_at(i: int) -> void:
	if i < 0 or i >= platforms.size():
		return
	var p := platforms[i]
	platforms.remove_at(i)
	p.removed = true
	if p.rider != null and p.rider.has_method("on_ground_lost"):
		p.rider.on_ground_lost(p)
	platform_removed.emit(p)
	if p.is_inside_tree():
		p.queue_free()
	else:
		p.call_deferred(&"free") # 트리 밖(테스트) 발판도 정리

# ── 질의 ────────────────────────────────────────────────────────────────
func get_platforms() -> Array[OrbitPlatform]:
	return platforms

func get_available_debris() -> Array[PenroseDebris]:
	var out: Array[PenroseDebris] = []
	for d in debris:
		if is_instance_valid(d) and d.is_available():
			out.append(d)
	return out

## 가장 가까운 쉘터(외곽선 색 판정용)
func nearest_shelter(position: Vector2, max_distance: float) -> OrbitPlatform:
	var best: OrbitPlatform = null
	var best_d := max_distance
	for p in platforms:
		if p.is_shelter():
			var d := p.world_position().distance_to(position)
			if d < best_d:
				best_d = d
				best = p
	return best

# ── 튜토리얼 삼키기 (§9-2) ───────────────────────────────────────────
## 튜토리얼 발판 표시. architect의 튜토리얼이 spawn_platform()으로 만든 발판에 붙인다(그룹 hl_tutorial_platforms도 인정).
func mark_tutorial(p: OrbitPlatform) -> void:
	p.tutorial = true
	p.add_to_group(&"hl_tutorial_platforms")

## 튜토리얼 종료: 튜토리얼 발판을 모두 블랙홀로 삼킨다. 순간 삭제가 아니라 공전을 유지한 채 안쪽으로 가속 낙하하고
## (원칙 4 "안쪽 궤도 수축"과 같은 방향), R_EH 아래로 내려가면 평소처럼 제거된다. 모두 사라지면 tutorial_swallow_finished.
## 반환: 삼키기 시작한 발판 수. 위에 실린 잔해는 숙주가 사라질 때 함께 떨어진다. 위에 선 플레이어는 발판이 사라질 때 공중이 된다.
func swallow_tutorial_platforms() -> int:
	var count := 0
	for p in platforms:
		if (p.tutorial or p.is_in_group(&"hl_tutorial_platforms")) and not p.removed and not p.swallowing:
			p.begin_swallow(WorldScale.to_px(tuning.swallow_initial_speed), WorldScale.to_px(tuning.swallow_accel))
			count += 1
	if count > 0:
		_swallow_pending += count
	return count

# ── 튜토리얼 → 자유 시점 (§9-2, architect TutorialFlow가 has_method로 호출) ──────────
## 외곽 유입 켜기/끄기. 끄면 유입 시한을 0으로 두고 매 스텝 유입을 건너뛴다(켤 때 한 주기 뒤부터 유입).
func set_influx_enabled(enabled: bool) -> void:
	influx_enabled = enabled
	if not enabled:
		spawn_timer = 0.0

## 코스 발판을 제자리에 고정한다(공전·지속 추락 없음, 점프 반동·빔은 받는다). 빈 배열이면 튜토리얼 표시 발판 전부.
## swallow_tutorial_platforms()가 삼키기 시작할 때 자동으로 풀린다.
func hold_tutorial_platforms(list: Array = []) -> void:
	var targets: Array = list
	if targets.is_empty():
		targets = platforms.filter(func(p: OrbitPlatform) -> bool: return p.tutorial or p.is_in_group(&"hl_tutorial_platforms"))
	for p in targets:
		if p is OrbitPlatform and is_instance_valid(p) and not p.removed and not p.swallowing:
			p.held = true

## 자유 시점 시작: (r px, θ) 기준으로 생태계를 채우고 외곽 유입을 켠다. 이미 있는 발판(다리 앵커, 삼켜지는 코스)은 그대로 둔다.
## 반환: 새 시작 발판(anchor). 다리 앵커와 겹치면 호출자가 하나를 치운다(removed = true → 다음 step에서 제거).
func begin_free_play(start_r: float, start_theta: float) -> OrbitPlatform:
	var start := _populate(start_r, start_theta)
	set_influx_enabled(true)
	return start
