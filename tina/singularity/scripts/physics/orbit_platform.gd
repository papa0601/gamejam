class_name OrbitPlatform
extends RigidBody2D

## 궤도 발판 = RigidBody2D(원칙 1: 발판은 전부 강체, 변형 없음). 담당: hl-physics-engineer.
## 운동은 극좌표 상태(orbit_r, orbit_theta, vr, vt)로 적분한다: 케플러 차등 공전(순행) + 지속 추락(-r).
## 적분은 PlatformField가 플레이어보다 먼저 step_orbit()으로 하고(같은 프레임에 플레이어가 최신 위치를 씀),
## _integrate_forces(custom_integrator)는 그 결과를 물리 서버 몸체에 써 넣기만 한다.
## 노드 원점 = 윗면 가운데(플레이어 발이 닿는 곳), rotation = θ (로컬 -y = +r).
##
## ── 중력총용 공개 API (hl-gravgun-designer) ──
##   get_mass_class() -> StringName          &"light"/&"medium"/&"heavy" (mass_balance.csv 키)
##   get_platform_mass() -> float            강체 질량
##   get_recoil_shares() -> Vector2          (발판 몫, 플레이어 몫) 0~1, 공중 반동 비율
##   get_beam_range_multiplier() -> float    경량 1.35 (mass_balance.csv)
##   apply_beam_force(force: Vector2, dt: float)        월드 좌표 힘(질량 반영 가속) → 극좌표 속도에 누적
##   apply_beam_force_polar(radial: float, tangential: float, dt: float)  극좌표 기준 힘(+r 바깥, +t 순행)
##   apply_velocity_change(delta_v: Vector2) 질량 무시 속도 변화(래치·브레이크용)
##   get_polar_velocity() -> Vector2         (dr/dt, r·dθ/dt) 공전 포함 실제 속도
##   get_world_velocity() -> Vector2
##   has_rider() -> bool                     플레이어가 이 발판 위에 접지 중
##   is_fusable() -> bool                    경량 강착 합성 대상(일반 경량만)
##   surface_width, orbit_r, orbit_theta, platform_id 읽기 가능

signal shattered(platform: OrbitPlatform)

## papa platforms.png 셀(96×24) 잠정 대응. 인덱스 → 윗면 x구간 [a, b), 그림 크기. 윗면 y = 2 (셀 좌상단 기준)
const ART_SHEET_PATH := "res://assets/imported/papa0601/platforms.png"
## 쉘터 그림은 architect의 ShelterAssembly(scripts/core/shelter_assembly.gd, 원점 = 바닥 윗면 가운데)를 자식으로 붙인다.
const ART_CELL := Vector2i(96, 24)
const ART_COLUMNS := 2
const ART_SURFACE_Y := 2
const ART_SURFACE := [Vector2i(32, 64), Vector2i(32, 64), Vector2i(19, 77), Vector2i(18, 78), Vector2i(8, 88), Vector2i(8, 88)]
const ART_SIZE := [Vector2i(36, 14), Vector2i(36, 14), Vector2i(66, 16), Vector2i(68, 17), Vector2i(92, 21), Vector2i(92, 20)]
## GDD 6종 → 그림 인덱스 잠정 대응표 (오너·pixel-artist 확정 전). 쉘터는 맞는 그림이 없어 데이터 폭 + 임시 사각형.
const ART_FOR_TYPE := {
	&"standard_light": 2, # truss 58
	&"planetesimal": 1, # shield 32
	&"satellite": 3, # harvester 60
	&"standard_medium": 4, # corridor 80
	&"anchor": 5, # bridge 80
}

# new_platforms_only.zip fixed sheet: each opaque landing edge is on row 2.
const VARIANT_SHEET := preload("res://assets/platform_variants/new_fixed_platforms_sheet.png")
const VARIANT_COLUMNS := 3
const VARIANT_WIDTH := [36, 40, 60, 64, 80, 86]
const VARIANT_DEPTH := [14, 17, 15, 16, 18, 18]
const VARIANTS_FOR_TYPE := {
	&"planetesimal": [0, 1], # cargo case, battery stack
	&"standard_light": [2], # pressure manifold
	&"satellite": [3], # avionics rack
	&"standard_medium": [4], # charred heatshield
	&"anchor": [5], # capsule hull pane
}

static var _art_texture: Texture2D

var def: PlatformTypeDef
var gravity: GravityConfig
var type_id: StringName
var mass_class: StringName = &"medium"
var gimmick: int = PlatformTypeDef.Gimmick.NONE
var platform_id := 0
var orbit_r := 1000.0
var orbit_theta := 0.0
var vr := 0.0 ## 외부(점프 반동·빔)로 얻은 반경 속도, 감쇠됨
var vt := 0.0 ## 외부로 얻은 접선 속도, 감쇠됨
var infall_drift := 7.6
var surface_width := 72.0
var thickness := 20.0
var shelter_clearance := 0.0
var roof_thickness := 0.0
var sat_speed := 0.0
var sat_timer := 0.0
var cracking := false
var crack_timer := 0.0
var flash := 0.0
var rider: Node = null
var art_index := -1
var variant_index := -1
var _art_roll := 1.0
var removed := false
var ground_beam_pending := false
var tutorial := false ## 튜토리얼 발판(swallow_tutorial_platforms 대상)
var swallowing := false ## 블랙홀로 삼켜지는 중(가속 낙하, 공전 유지)
var held := false ## 제자리 고정(튜토리얼 코스): 공전·지속 추락 없음. 외부 vr/vt(점프 반동·빔)는 그대로 받는다. 삼키기 시작하면 풀린다
var swallow_speed := 0.0 ## px/s
var swallow_accel := 0.0 ## px/s² (중력 계수 곱)
var _rng := RandomNumberGenerator.new()
var _last_tangent_speed := 0.0
var _last_radial_speed := 0.0

func setup(type_def: PlatformTypeDef, gravity_config: GravityConfig, r: float, theta: float, id: int, seed_value: int) -> void:
	def = type_def
	gravity = gravity_config
	platform_id = id
	orbit_r = r
	orbit_theta = PolarMath.wrap_angle(theta)
	_rng.seed = seed_value
	var art_rng := RandomNumberGenerator.new()
	art_rng.seed = seed_value ^ 0x41B337
	_art_roll = art_rng.randf()
	_apply_type(type_def)
	if gimmick == PlatformTypeDef.Gimmick.SATELLITE:
		sat_speed = (-1.0 if _rng.randf() > 0.4 else 1.0) * _rng.randf_range(def.satellite_speed_min, def.satellite_speed_max)
		sat_timer = _rng.randf_range(def.satellite_flip_min, def.satellite_flip_max)
	if gimmick == PlatformTypeDef.Gimmick.SHELTER:
		# 쉘터 그림 기준 진입 높이 H = 19 ± 6 → 13~25 px 정수(WorldScale.SHELTER_*). HTML 44~58은 키 32·직립 진입 기준이라 버림.
		# 정수 px로 맞춘다(가시 키 ceil(body_height)와 정수 게이트 비교)
		var lim := WorldScale.SHELTER_CLEARANCE_RANGE_PX
		shelter_clearance = clampf(roundf(def.shelter_clearance + _rng.randf_range(-1.0, 1.0) * WorldScale.SHELTER_CLEARANCE_JITTER_PX), lim.x, lim.y)
		surface_width = roundf(surface_width)
	name = "Platform_%d_%s" % [id, type_id]
	_sync_transform()

func _apply_type(type_def: PlatformTypeDef) -> void:
	def = type_def
	type_id = type_def.type_id
	mass_class = type_def.mass_class
	gimmick = type_def.gimmick
	mass = type_def.mass
	infall_drift = type_def.infall_drift
	shelter_clearance = type_def.shelter_clearance
	roof_thickness = type_def.roof_thickness
	art_index = ART_FOR_TYPE.get(type_id, -1)
	var variants: Array = VARIANTS_FOR_TYPE.get(type_id, [])
	variant_index = -1
	var chance := PhysicsTuning.current().platform_variant_chance
	if _art_roll < chance and not variants.is_empty():
		variant_index = variants[mini(variants.size() - 1, floori(_art_roll / chance * variants.size()))]
	if variant_index >= 0:
		surface_width = float(VARIANT_WIDTH[variant_index])
		thickness = float(VARIANT_DEPTH[variant_index])
	elif art_index >= 0:
		var span: Vector2i = ART_SURFACE[art_index]
		surface_width = float(span.y - span.x)
		thickness = float(ART_SIZE[art_index].y)
	else:
		surface_width = type_def.default_width
		thickness = type_def.height

func _ready() -> void:
	custom_integrator = true
	gravity_scale = 0.0
	can_sleep = false
	lock_rotation = true
	collision_layer = PhysicsDefaults.PLATFORM_COLLISION_LAYER
	collision_mask = PhysicsDefaults.PLATFORM_COLLISION_MASK
	add_to_group(&"hl_platforms")
	_build_children()

func _build_children() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for rect in solid_sections():
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		var collider := CollisionShape2D.new()
		collider.shape = shape
		collider.position = rect.get_center()
		add_child(collider)
	if variant_index >= 0:
		_add_platform_sprite(VARIANT_SHEET, variant_index, VARIANT_COLUMNS, ART_CELL.x * 0.5)
	elif art_index >= 0:
		if _art_texture == null and ResourceLoader.exists(ART_SHEET_PATH):
			_art_texture = load(ART_SHEET_PATH)
		if _art_texture != null:
			var span: Vector2i = ART_SURFACE[art_index]
			_add_platform_sprite(_art_texture, art_index, ART_COLUMNS, (span.x + span.y) * 0.5)
	if is_shelter():
		var art := ShelterAssembly.new()
		art.name = "ShelterArt"
		art.centered = true
		art.width = int(surface_width)
		art.clearance = int(shelter_clearance)
		add_child(art)
	queue_redraw()

func _add_platform_sprite(texture: Texture2D, index: int, columns: int, center_x: float) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.region_enabled = true
	sprite.region_rect = Rect2(Vector2((index % columns) * ART_CELL.x, (index / columns) * ART_CELL.y), Vector2(ART_CELL))
	sprite.centered = false
	sprite.offset = Vector2(-center_x, -ART_SURFACE_Y)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(sprite)

func solid_sections() -> Array[Rect2]:
	var left := -floorf(surface_width / 2.0) if is_shelter() else -surface_width * 0.5
	var sections: Array[Rect2] = [Rect2(left, 0.0, surface_width, thickness)]
	if is_shelter():
		sections.append(Rect2(left, -shelter_clearance - roof_thickness, surface_width, roof_thickness))
	return sections

## 접지 빔(지형 편집). §9-1: 발판끼리 충돌하지 않으므로 겹쳐도 밀어내지 않는다(경량 겹침은 합성 판정으로만).
## ground_beam_pending은 중력총이 "이번 스텝에 접지 빔을 받았다"를 확인하는 표시로만 남는다(다음 step에서 지움).
func apply_ground_beam_velocity(delta_v: Vector2) -> void:
	ground_beam_pending = true
	apply_velocity_change(delta_v)

## 경량 2개 강착 합성 결과로 종류가 바뀔 때
func become(type_def: PlatformTypeDef) -> void:
	_apply_type(type_def)
	flash = 0.55
	if is_inside_tree():
		_build_children()

# ── 적분 ────────────────────────────────────────────────────────────────
func step_orbit(dt: float) -> void:
	if dt <= 0.0 or removed:
		return
	var gf := OrbitalPhysics.gravity_factor(gravity, orbit_r)
	var tangent := vt
	if gimmick == PlatformTypeDef.Gimmick.SATELLITE:
		sat_timer -= dt
		if sat_timer <= 0.0:
			sat_speed = -sat_speed
			sat_timer = _rng.randf_range(def.satellite_flip_min, def.satellite_flip_max)
		tangent += sat_speed
	elif not held:
		tangent += OrbitalPhysics.orbit_speed(gravity, orbit_r)
	_last_tangent_speed = tangent
	if swallowing:
		swallow_speed += swallow_accel * gf * dt
	_last_radial_speed = vr - (0.0 if held else infall_drift * gf) - swallow_speed
	orbit_theta = PolarMath.wrap_angle(orbit_theta + tangent / maxf(orbit_r, gravity.r_event_horizon) * dt)
	orbit_r += _last_radial_speed * dt
	vr *= pow(PhysicsDefaults.PLATFORM_VR_DAMP, dt)
	vt *= pow(PhysicsDefaults.PLATFORM_VT_DAMP, dt)
	flash = maxf(0.0, flash - dt)
	if cracking:
		crack_timer += dt
		if crack_timer >= def.break_delay:
			shatter()
	if is_inside_tree():
		_sync_transform()

func _sync_transform() -> void:
	position = world_position()
	rotation = orbit_theta

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	state.transform = Transform2D(orbit_theta, world_position())
	state.linear_velocity = get_world_velocity()
	state.angular_velocity = 0.0

func world_position() -> Vector2:
	return PolarMath.to_world(orbit_r, orbit_theta)

func radial_unit() -> Vector2:
	return PolarMath.radial_unit(world_position())

func tangent_unit() -> Vector2:
	return PolarMath.tangent_unit(world_position())

## 플레이어가 이어받는 접선 속도(공전/위성 자체 속도 + 외부 vt)
func tangent_speed() -> float:
	if gimmick == PlatformTypeDef.Gimmick.SATELLITE:
		return sat_speed + vt
	if held:
		return vt
	return OrbitalPhysics.orbit_speed(gravity, orbit_r) + vt

# ── 중력총 API ──────────────────────────────────────────────────────────
func get_mass_class() -> StringName:
	return mass_class

func get_platform_mass() -> float:
	return mass

func get_recoil_shares() -> Vector2:
	return GameData.data.recoil_shares(mass_class) if GameData.data != null else Vector2(0.5, 0.5)

func get_beam_range_multiplier() -> float:
	if GameData.data == null:
		return 1.0
	var row: Dictionary = GameData.data.mass_classes.get(mass_class, {})
	return float(row.get("beam_range_multiplier", 1.0))

func apply_beam_force(force: Vector2, dt: float) -> void:
	apply_velocity_change(force / maxf(mass, 0.001) * dt)

func apply_beam_force_polar(radial: float, tangential: float, dt: float) -> void:
	vr += radial / maxf(mass, 0.001) * dt
	vt += tangential / maxf(mass, 0.001) * dt

func apply_velocity_change(delta_v: Vector2) -> void:
	var pos := world_position()
	vr += delta_v.dot(PolarMath.radial_unit(pos))
	vt += delta_v.dot(PolarMath.tangent_unit(pos))

func get_polar_velocity() -> Vector2:
	return Vector2(_last_radial_speed, _last_tangent_speed)

func get_world_velocity() -> Vector2:
	return radial_unit() * _last_radial_speed + tangent_unit() * _last_tangent_speed

func has_rider() -> bool:
	return rider != null

func is_fusable() -> bool:
	return type_id == &"standard_light" and not removed and not swallowing

## 블랙홀로 삼키기 시작(§9-2 튜토리얼 종료). 강체 그대로 공전하며 안쪽으로 가속 낙하 → R_EH 아래에서 PlatformField가 제거.
func begin_swallow(initial_speed: float, accel: float) -> void:
	if swallowing or removed:
		return
	swallowing = true
	held = false
	swallow_speed = initial_speed
	swallow_accel = accel

func is_shelter() -> bool:
	return gimmick == PlatformTypeDef.Gimmick.SHELTER

## 파괴 미행성체: 착지하면 균열 시작(break_delay 뒤 부서짐), 도약하면 즉시 부서짐
func on_landed() -> void:
	flash = 0.16
	if gimmick == PlatformTypeDef.Gimmick.BREAKABLE and not cracking:
		cracking = true
		crack_timer = 0.0

func shatter() -> void:
	if removed:
		return
	removed = true
	shattered.emit(self)

## 각도 거리(호 길이)로 이 발판 윗면 위인지. 반환: 윗면 가운데에서의 호 길이(부호 있음)
func arc_offset_of(theta: float) -> float:
	return PolarMath.wrap_angle(theta - orbit_theta) * orbit_r

func _draw() -> void:
	# 그림이 없는 종류만 임시 사각형. 정수 좌표만.
	if variant_index >= 0 or (art_index >= 0 and _art_texture != null):
		return
	if is_shelter() and has_node(^"ShelterArt") and (get_node(^"ShelterArt") as ShelterAssembly).is_ready_to_draw():
		return
	var w := roundf(surface_width)
	var color := Color("#64748b")
	if gimmick == PlatformTypeDef.Gimmick.SHELTER:
		color = Color("#475569")
		var roof_y := -roundf(shelter_clearance) - roundf(roof_thickness)
		draw_rect(Rect2(-w * 0.5, roof_y, w, roundf(roof_thickness)), color)
	draw_rect(Rect2(-w * 0.5, 0, w, roundf(thickness)), color)
