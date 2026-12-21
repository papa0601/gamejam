extends Node2D

## 원점 블랙홀(GDD §9-5). 오너 제공 코어 시트를 논리 픽셀 크기로 재표본화(배율 1·Nearest·Unshaded),
## 코드로 만든 부드러운 원형 광원(넓은 주변광 + 광자 고리, GradientTexture2D, 가산), 나선 흡입 GPUParticles2D 하나,
## θ에 따른 CanvasModulate. 오너 결정(2026-12-19): 계단형 대신 랜턴처럼 넓고 부드럽게 퍼지는 광원.
## 다이빙(dive_state_changed)이면 광원을 키운다. 모든 연출 시간은 raw_delta.

const CORE_SHEET := preload("res://assets/blackhole/blackhole_core_sheet.png")
const GRAVITY_DATA := preload("res://data/gravity_config.tres")
const DiveFx := preload("res://scripts/render/dive_fx.gd")
const FRAME := 1013
const FRAME_COUNT := 4
const CORE_PX := 1011 ## 프레임 안 코어 지름(원본 픽셀)
const AMBIENT_SCALE := 2 ## 주변광 텍스처 배율(부드러운 그라디언트라 2배 블록이 보이지 않는다, VRAM 1/4)
## 주변광: 코어 반경 배수 반경, (오프셋 0=중심 → 1=가장자리, 색·알파)
const AMBIENT_RADIUS := 3.4
const AMBIENT_POINTS := [
	[0.0, Color(1.0, 0.62, 0.32, 0.42)],
	[0.29, Color(1.0, 0.56, 0.26, 0.36)],
	[0.40, Color(0.92, 0.42, 0.30, 0.24)],
	[0.56, Color(0.62, 0.28, 0.52, 0.17)],
	[0.76, Color(0.34, 0.16, 0.48, 0.07)],
	[1.0, Color(0.20, 0.10, 0.36, 0.0)],
]
## 광자 고리: 코어 가장자리(오프셋 ≈ 1/RING_RADIUS)에서 밝게 빛난다
const RING_RADIUS := 1.4
const RING_POINTS := [
	[0.0, Color(1.0, 0.7, 0.35, 0.0)],
	[0.64, Color(1.0, 0.7, 0.35, 0.0)],
	[0.715, Color(1.0, 0.85, 0.55, 0.6)],
	[0.79, Color(1.0, 0.62, 0.30, 0.3)],
	[0.9, Color(0.80, 0.40, 0.55, 0.14)],
	[1.0, Color(0.55, 0.25, 0.60, 0.0)],
]
## θ 기준 색(라디안, L2 = 0). 사이는 보간.
const TINTS := [
	[0.0, Color(0.80, 0.86, 1.0)], ## L2 네이비
	[PI / 3.0, Color(0.96, 0.84, 1.0)], ## L4 보라·금
	[PI, Color(0.42, 0.40, 0.50)], ## L3 암전
	[-PI / 3.0, Color(0.78, 1.0, 0.96)], ## L5 청록
]

var horizon_px := 0.0
var core := AnimatedSprite2D.new()
var glow := Sprite2D.new() ## 넓은 주변광
var ring := Sprite2D.new() ## 광자 고리
var particles := GPUParticles2D.new()
var tint := CanvasModulate.new()
var dive_fx: CanvasLayer
var _dive_charge := 0.0
var _skim := false
var _glow_boost := 0.0
var _clock := 0.0

func _ready() -> void:
	var game_data := get_node_or_null(^"/root/GameData") # --script 실행에서도 컴파일되게 오토로드 이름을 직접 쓰지 않는다
	var source: GameDataSet = game_data.get(&"data") if game_data != null else null
	var runtime := WorldScale.px_data(source)
	horizon_px = runtime.gravity.r_event_horizon if runtime != null else GRAVITY_DATA.r_event_horizon * GRAVITY_DATA.world_px_per_unit
	texture_filter = TEXTURE_FILTER_NEAREST
	var unshaded := CanvasItemMaterial.new()
	unshaded.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_build_glow()
	_build_particles()
	_build_core(unshaded)
	tint.name = "ThetaTint"
	add_child(tint)
	dive_fx = DiveFx.new()
	dive_fx.name = "DiveFx"
	add_child(dive_fx)
	EventBus.altitude_changed.connect(_on_altitude)
	EventBus.dive_state_changed.connect(_on_dive)
	set_theta(0.0)

func _exit_tree() -> void:
	if EventBus.altitude_changed.is_connected(_on_altitude):
		EventBus.altitude_changed.disconnect(_on_altitude)
	if EventBus.dive_state_changed.is_connected(_on_dive):
		EventBus.dive_state_changed.disconnect(_on_dive)

func _build_core(unshaded: Material) -> void:
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", 6.0)
	var sheet := CORE_SHEET.get_image()
	var frame_size := core_diameter_px()
	for i in FRAME_COUNT:
		var image := sheet.get_region(Rect2i(i * FRAME + 1, 1, CORE_PX, CORE_PX))
		image.resize(frame_size, frame_size, Image.INTERPOLATE_NEAREST)
		frames.add_frame(&"default", ImageTexture.create_from_image(image))
	core.name = "Core"
	core.sprite_frames = frames
	core.material = unshaded
	core.texture_filter = TEXTURE_FILTER_NEAREST
	add_child(core)
	core.play(&"default")

func core_diameter_px() -> int:
	return roundi(horizon_px * 2.0)

func core_radius() -> float:
	return horizon_px

## 부드러운 방사형 광원 텍스처(코드 생성, Nearest). radius_px = 텍스처 반경(텍스처 px).
static func make_radial(radius_px: int, points: Array) -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array(points.map(func(p: Array) -> float: return p[0]))
	gradient.colors = PackedColorArray(points.map(func(p: Array) -> Color: return p[1]))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = radius_px * 2 + 1
	texture.height = radius_px * 2 + 1
	return texture

func _build_glow() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	add.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.name = "Glow"
	glow.texture = make_radial(ceili(core_radius() * AMBIENT_RADIUS / AMBIENT_SCALE), AMBIENT_POINTS)
	glow.scale = Vector2.ONE * AMBIENT_SCALE
	glow.texture_filter = TEXTURE_FILTER_NEAREST
	glow.material = add
	add_child(glow)
	ring.name = "PhotonRing"
	ring.texture = make_radial(ceili(core_radius() * RING_RADIUS), RING_POINTS)
	ring.texture_filter = TEXTURE_FILTER_NEAREST
	ring.material = add
	add_child(ring)

func _build_particles() -> void:
	var dot := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	dot.fill(Color.WHITE)
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	process.emission_ring_axis = Vector3(0, 0, 1)
	process.emission_ring_radius = core_radius() * 2.6
	process.emission_ring_inner_radius = core_radius() * 1.5
	process.emission_ring_height = 0.0
	process.gravity = Vector3.ZERO
	process.direction = Vector3(0, 0, 0)
	process.spread = 0.0
	process.initial_velocity_min = 0.0
	process.initial_velocity_max = 0.0
	process.radial_accel_min = -90.0
	process.radial_accel_max = -60.0
	process.tangential_accel_min = 40.0
	process.tangential_accel_max = 70.0
	process.particle_flag_disable_z = true
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.75, 0.42, 0.0))
	ramp.set_color(1, Color(1.0, 0.62, 0.3, 0.0))
	ramp.add_point(0.25, Color(1.0, 0.82, 0.5, 0.9))
	ramp.add_point(0.8, Color(0.72, 0.45, 0.95, 0.7))
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	particles.name = "Inflow"
	particles.process_material = process
	particles.texture = ImageTexture.create_from_image(dot)
	particles.texture_filter = TEXTURE_FILTER_NEAREST
	particles.amount = 220
	particles.lifetime = 4.0
	particles.preprocess = 4.0
	particles.visibility_rect = Rect2(-core_radius() * 2.8, -core_radius() * 2.8, core_radius() * 5.6, core_radius() * 5.6)
	add_child(particles)

func set_theta(theta: float) -> void:
	tint.color = tint_for(theta)

static func tint_for(theta: float) -> Color:
	var t := wrapf(theta, -PI, PI)
	# 원 위 순서: L5(-60°) → L2(0) → L4(60°) → L3(±180°) → L5
	var keys := [[-PI, TINTS[2][1]], [-PI / 3.0, TINTS[3][1]], [0.0, TINTS[0][1]], [PI / 3.0, TINTS[1][1]], [PI, TINTS[2][1]]]
	for i in range(keys.size() - 1):
		if t <= keys[i + 1][0]:
			var w := inverse_lerp(keys[i][0], keys[i + 1][0], t)
			return (keys[i][1] as Color).lerp(keys[i + 1][1], smoothstep(0.0, 1.0, w))
	return TINTS[2][1]

func _on_altitude(_r: float, theta: float) -> void:
	set_theta(theta)

func _on_dive(dive_charge: float, skim_active: bool, _skim_left: float) -> void:
	_dive_charge = dive_charge
	_skim = skim_active

## Engine.time_scale은 1로 고정(§9-3)이라 _process delta = raw_delta(실시간)다.
func _process(raw: float) -> void:
	_clock += raw
	var target := clampf(_dive_charge, 0.0, 1.0) + (0.6 if _skim else 0.0)
	_glow_boost = move_toward(_glow_boost, target, raw * 4.0)
	# 코어 글로우 강화: 주변광·광자 고리 밝기만 올린다(skim 중 4 Hz 깜빡임)
	var flicker := 0.15 if _skim and fposmod(_clock * 4.0, 1.0) < 0.5 else 0.0
	var boost := Color(1, 1, 1, 1).lerp(Color(1.8, 1.5, 1.3, 1.0), clampf(_glow_boost + flicker, 0.0, 1.6) / 1.6)
	glow.modulate = boost
	ring.modulate = boost
