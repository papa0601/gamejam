class_name PlatformField
extends Node

## 발판 생태계: 초기 궤도 채우기, 외곽 파편 유입, 안쪽 궤도 수축(지속 추락), R_EH 아래 제거, 경량 강착 합성,
## 펜로즈 잔해 공급. 원칙 4: 인위적 리스폰(제자리 부활) 없음. 새 발판·잔해는 바깥(위)에서만 들어온다.
## 기준: 프로토타입 HTML initWorld / sectorPlatformAt / step 스포너. 배치 수치는 추후 level-ecologist.
## 연결(hl-godot-architect 요청): bootstrap이 만들고 setup(data, %Platforms, %Pickups) 호출.
## process_physics_priority가 플레이어보다 낮아(-10) 매 물리 프레임 발판을 먼저 움직인다.

signal platform_removed(platform: OrbitPlatform)

@export var seed_value := 20261219
@export var populate_on_ready := true

var data: GameDataSet
var platforms_root: Node
var pickups_root: Node
var platforms: Array[OrbitPlatform] = []
var debris: Array[PenroseDebris] = []
var penrose_rules: PenroseRules
var rng := RandomNumberGenerator.new()
var spawn_timer := 0.0
var fusion_count := 0
var _next_id := 1
var _player_polar := Vector2(1150.0 * WorldScale.DEFAULT_PX_PER_UNIT, 0.0) ## (r px, θ) altitude_changed(GDD r)를 px로 바꿔 갱신

func _init() -> void:
	process_physics_priority = -10

func setup(game_data: GameDataSet, platforms_parent: Node, pickups_parent: Node) -> void:
	data = WorldScale.px_data(game_data) # 런타임 px(반경·속도 ×k)
	platforms_root = platforms_parent
	pickups_root = pickups_parent
	penrose_rules = PenroseRules.from_data(data.penrose, data.gravity)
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
	var shelter_ok := r > WorldScale.to_px(1050.0) and r < WorldScale.to_px(2600.0) and rng.randf() < 0.45
	return &"shelter" if shelter_ok else &"anchor"

func _is_barren(r: float, theta: float) -> bool:
	var g := data.gravity
	var deg := absf(rad_to_deg(PolarMath.wrap_angle(theta)))
	return r > g.r_middle_band_end and deg >= g.barren_theta_min_deg and deg <= g.barren_theta_max_deg

func populate_initial(start_r: float, start_theta: float) -> void:
	var start := spawn_platform(&"anchor", start_r, start_theta)
	if start != null:
		start.infall_drift = start.def.infall_drift * 0.17 # HTML 시작 발판 infallDrift 2.6
	spawn_platform(&"standard_light", start_r + WorldScale.to_px(105.0), start_theta + deg_to_rad(3.0))
	spawn_platform(&"standard_light", start_r + WorldScale.to_px(115.0), start_theta - deg_to_rad(4.0))
	spawn_platform(&"standard_medium", start_r + WorldScale.to_px(225.0), start_theta + deg_to_rad(1.0))
	var g := data.gravity
	var r := data.ecology.fill_r_min
	while r <= data.ecology.fill_r_max:
		var count := 18 if r < WorldScale.to_px(1200.0) else (22 if r < WorldScale.to_px(2100.0) else 24)
		var step := TAU / count
		for i in count:
			var theta := PolarMath.wrap_angle(i * step + (rng.randf() - 0.5) * step * 0.65)
			if absf(r - start_r) < WorldScale.to_px(120.0) and absf(PolarMath.wrap_angle(theta - start_theta)) < 0.1:
				continue
			var abs_deg := absf(rad_to_deg(theta))
			if abs_deg > g.eclipse_theta_deg and abs_deg < 165.0 and rng.randf() < 0.52:
				continue
			var pr := r + (rng.randf() - 0.5) * WorldScale.to_px(45.0)
			var type_id := choose_type(pr, theta)
			if type_id == &"":
				continue
			var p := spawn_platform(type_id, pr, theta)
			if p != null and pr < WorldScale.to_px(1800.0) and rng.randf() < data.ecology.debris_chance_fill_low:
				attach_debris(p, rng.randf() < data.ecology.debris_heavy_chance)
		r += data.ecology.fill_r_step
	# 시작 지점 근처 잔해 하나(펜로즈 도약을 바로 시험할 수 있게). 시작 발판 바로 위 경량 발판에 싣는다.
	if platforms.size() > 1:
		attach_debris(platforms[1], false)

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
		r = data.ecology.outer_spawn_r_min + rng.randf() * data.ecology.outer_spawn_r_span
		theta = PolarMath.wrap_angle(rng.randf() * TAU)
	var type_id := choose_type(r, theta)
	if type_id == &"":
		return null
	return _spawn_influx_platform(type_id, r, theta)

func _spawn_upper_climb_platform() -> OrbitPlatform:
	var g := data.gravity
	var ecology := data.ecology
	var r := _player_polar.x
	var theta := _player_polar.y
	var min_jump_speed := data.jump.base_jump_speed * data.jump.min_jump_efficiency
	# 현재 지점의 중력으로 구한 보수적인 도약 정점 아래에 배치한다.
	var radial_step := minf(ecology.upstream_spawn_above, 0.75 * min_jump_speed * min_jump_speed / (2.0 * OrbitalPhysics.gravity_accel(g, r)))
	var target_r := r + radial_step
	var lead := minf(ecology.upstream_spawn_theta * 0.5, OrbitalPhysics.kepler_omega(g, target_r) * ecology.spawn_interval)
	# 순행으로 처음 만나는 희박대 입구 앞에 배치한다. 진입 금지 각도에서 시작하면 호출하지 않는다.
	var until_barren := minf(fposmod(deg_to_rad(g.barren_theta_min_deg) - theta, TAU),
		fposmod(deg_to_rad(-g.barren_theta_max_deg) - theta, TAU))
	lead = minf(lead, until_barren * 0.5)
	var target_theta := PolarMath.wrap_angle(theta + lead)
	if _is_barren(target_r, target_theta):
		return null
	for p in platforms:
		var ahead := PolarMath.wrap_angle(p.orbit_theta - theta)
		if p.type_id in [&"standard_medium", &"standard_light", &"anchor"] and p.orbit_r > r + radial_step * 0.5 \
				and p.orbit_r <= target_r and ahead >= 0.0 and ahead <= lead * 2.0 and not _is_barren(p.orbit_r, p.orbit_theta):
			return null
	return _spawn_influx_platform(&"standard_medium", target_r, target_theta)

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
		if p.ground_beam_pending:
			p.ground_beam_pending = false
			_resolve_ground_beam_contacts(p)
	for i in range(debris.size() - 1, -1, -1):
		var d := debris[i]
		if not is_instance_valid(d) or d.is_queued_for_deletion():
			debris.remove_at(i)
			continue
		d.step(dt)
	var interval := data.ecology.spawn_interval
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

## 강착에 해당하는 충돌을 먼저 처리한다. 나머지는 빔으로 움직인 발판만 분리한다.
func _resolve_ground_beam_contacts(target: OrbitPlatform) -> void:
	if target.has_rider():
		return
	for _pass in 3:
		var moved := false
		for obstacle in platforms:
			if obstacle == target:
				continue
			var reach := (target.surface_width + obstacle.surface_width) * 0.5
			reach += target.thickness + obstacle.thickness + target.shelter_clearance + obstacle.shelter_clearance + target.roof_thickness + obstacle.roof_thickness
			if target.world_position().distance_squared_to(obstacle.world_position()) > reach * reach:
				continue
			for a in target.solid_sections():
				for b in obstacle.solid_sections():
					var separation := _section_separation(target, a, obstacle, b)
					if separation != Vector2.ZERO:
						target.resolve_ground_beam_contact(separation, obstacle.get_world_velocity())
						moved = true
		if not moved:
			return

## 회전한 두 충돌 사각형을 분리하는 최단 벡터. 로컬 x/y를 각각 축으로 검사한다.
static func _section_separation(a: OrbitPlatform, a_rect: Rect2, b: OrbitPlatform, b_rect: Rect2) -> Vector2:
	var a_x := Vector2.RIGHT.rotated(a.orbit_theta)
	var a_y := a_x.orthogonal()
	var b_x := Vector2.RIGHT.rotated(b.orbit_theta)
	var b_y := b_x.orthogonal()
	var a_center := a.world_position() + a_rect.get_center().rotated(a.orbit_theta)
	var b_center := b.world_position() + b_rect.get_center().rotated(b.orbit_theta)
	var separation := Vector2.ZERO
	var min_depth := INF
	for axis: Vector2 in [a_x, a_y, b_x, b_y]:
		var a_radius := (absf(a_x.dot(axis)) * a_rect.size.x + absf(a_y.dot(axis)) * a_rect.size.y) * 0.5
		var b_radius := (absf(b_x.dot(axis)) * b_rect.size.x + absf(b_y.dot(axis)) * b_rect.size.y) * 0.5
		var offset := (a_center - b_center).dot(axis)
		var depth := a_radius + b_radius - absf(offset)
		if depth <= 0.0:
			return Vector2.ZERO
		if depth < min_depth:
			min_depth = depth
			separation = axis * (depth + 0.01) * (-1.0 if offset < 0.0 else 1.0)
	return separation
