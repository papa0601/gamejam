class_name TinaVisualLink
extends Node

## [singularity2 연결 코드] papa 카메라(view + project())가 tina 시각 요소를 구동한다.
## - 배경: papa backdrop 셰이더 대신 tina SpaceBackground(성운·별)
## - 블랙홀: papa blackhole 셰이더 대신 tina BlackHoleVisual. 화면 반경 = hole.size × zoom
## - 우주인: papa Player(Sprite2D)는 계산만 하고 숨긴다. tina AstronautVisual(마스크·레이어·1px 외곽선)이 발 위치에 그린다
## - 빔: 로컬 pixel_beam 에셋이 있으면 papa 빔 스프라이트 대신 tina LaserBeamVisual
## - EventBus.altitude_changed: tina 반경 단위로 보낸다(지평선 + 블랙홀 위 간격). AudioManager DSP와 블랙홀 색조가 읽는다.
## GameScene 처리가 끝난 뒤 돌도록 process_priority를 높게 둔다.

const SPACE_BACKGROUND := preload("res://scenes/render/space_background.tscn")
const BLACK_HOLE := preload("res://scenes/render/black_hole.tscn")
const ASTRONAUT := preload("res://scenes/render/astronaut_visual.tscn")
const LASER := preload("res://scenes/render/laser_beam_visual.tscn")
const GRAVITY := preload("res://data/gravity_config.tres")
## papa 블랙홀 셰이더의 에르고 경계·위험 점멸·섬광만 tina 격자 스냅 방식으로 다시 그린다
const ERGO_DANGER := preload("res://shaders/ergo_danger.gdshader")
## papa 연구원 그림의 몸 높이(원본 96px 프레임 중 몸통 약 46px) × Player.PLAYER_SCALE
const PAPA_BODY_HEIGHT := 46.0
const BODY_ASPECT := 16.0 / 25.0

var scene: GameScene
var background: CanvasLayer
var hole_visual: Node2D
var astronaut_root: PlayerPlaceholder
var astronaut: Node2D
var beam: Node2D
var beam_ok := false
var _beam_on := false
var _beam_mode := -1
var _facing := 1


static func attach(game_scene: GameScene) -> TinaVisualLink:
	var link := TinaVisualLink.new()
	link.name = "TinaVisualLink"
	link.scene = game_scene
	game_scene.add_child(link)
	return link


func _ready() -> void:
	process_priority = 100
	# 배경: papa backdrop 자리
	scene.backdrop_rect.visible = false
	background = SPACE_BACKGROUND.instantiate()
	scene.add_child(background)
	# 블랙홀: papa blackhole 셰이더 자리(월드 앞, 먼지 뒤)
	hole_visual = BLACK_HOLE.instantiate()
	scene.add_child(hole_visual)
	scene.move_child(hole_visual, scene.blackhole_rect.get_index())
	# papa 셰이더 사각형은 남겨 에르고·위험 덧그림으로 쓴다(블랙홀 본체 위, 유니폼은 game_scene이 그대로 넣는다)
	(scene.blackhole_rect.material as ShaderMaterial).shader = ERGO_DANGER
	# 우주인: tina PlayerPlaceholder(Body 애니 공급) + AstronautVisual
	astronaut_root = PlayerPlaceholder.new()
	astronaut_root.name = "TinaAstronaut"
	var body := AnimatedSprite2D.new()
	body.name = "Body"
	body.visible = false
	astronaut_root.add_child(body)
	astronaut = ASTRONAUT.instantiate()
	astronaut.set(&"player", astronaut_root)
	astronaut.set(&"animation_source", body)
	astronaut_root.add_child(astronaut)
	scene.add_child(astronaut_root)
	scene.move_child(astronaut_root, scene.player.get_index() + 1)
	scene.player.self_modulate.a = 0.0
	scene.player_glow.visible = false
	# 빔
	beam = LASER.instantiate()
	scene.add_child(beam)
	scene.move_child(beam, astronaut_root.get_index())
	beam_ok = beam.call(&"load_local_assets")
	beam.visible = false


func _process(_delta: float) -> void:
	var v: Dictionary = scene.view
	var zoom: float = float(v["zoom"])
	var player: Player = scene.player
	_place_hole(v, zoom)
	_place_astronaut(player, zoom)
	_place_beam(player)
	var theta: float = wrapf(player.angle_around, -PI, PI)
	background.call(&"set_flight_state", theta, Vector2.ZERO)
	var bus := get_node_or_null(^"/root/EventBus")
	if bus != null:
		bus.altitude_changed.emit(tina_radius(player.center_radius, scene.hole.size), theta)


## papa 반경 → tina 고도: 블랙홀 가장자리 위 간격을 tina 사건의 지평선 위에 그대로 얹는다(2A: 같은 단위).
static func tina_radius(papa_r: float, hole_size: float) -> float:
	return GRAVITY.r_event_horizon + maxf(0.0, papa_r - hole_size)


func _place_hole(v: Dictionary, zoom: float) -> void:
	hole_visual.position = Vector2(float(v["x"]), float(v["y"])).round()
	hole_visual.rotation = -float(v["angle"]) - float(v["sway"])
	var horizon: float = float(hole_visual.call(&"core_radius"))
	var s: float = scene.hole.size * zoom / maxf(1.0, horizon)
	hole_visual.scale = Vector2(s, s)


func _place_astronaut(player: Player, zoom: float) -> void:
	astronaut_root.position = player.position.round()
	astronaut_root.rotation = player.rotation
	astronaut_root.modulate = player.modulate
	astronaut_root.visible = player.visible
	var sh: Vector2 = player.shape(scene.hole.size)
	var height: float = PAPA_BODY_HEIGHT * Player.PLAYER_SCALE * zoom * sh.y
	# 웅크리면 쉘터 방 높이(SHELTER_ROOM)로 낮춰 그린다: 화면 높이와 쉘터 판정을 1:1로
	if player.crouching:
		height = minf(height, GimmickTuning.SHELTER_ROOM * zoom)
	var width: float = height * BODY_ASPECT * sh.x / maxf(0.01, sh.y)
	astronaut.call(&"set_dimensions", width, height, sh.y, 0.0, player.crouching)
	if absf(player.speed_around) > 5.0:
		_facing = 1 if player.speed_around > 0.0 else -1
	var state: StringName = &"idle"
	if scene.booster.held != null or player.crouching:
		state = &"charging"
	elif not player.grounded:
		state = &"airborne"
	elif absf(player.speed_around) > 20.0:
		state = &"move"
	elif player.in_pose < 0.26:
		state = &"landing"
	astronaut_root.set_visual_state(state, false, _facing)


func _place_beam(player: Player) -> void:
	var gun: GravityGun = scene.gun
	var owned: bool = scene.opening.pickup.state == "done"
	var target: GamePlatform = gun.target
	var firing: bool = target != null and gun.action != "" and target.radius != INF
	var aim: Vector2 = scene.get_mouse_world()
	if firing:
		var p: Dictionary = scene.project(target.angle, target.radius)
		aim = Vector2(float(p["x"]), float(p["y"]))
	var muzzle: Vector2 = astronaut.call(&"aim_gun", aim, owned, firing)
	if not beam_ok:
		return # 빔 에셋이 없으면(공개 저장소) papa 빔을 그대로 둔다
	gun.fx.beam.visible = false
	gun.fx.muzzle.visible = false
	if firing:
		var mode: int = 0 if gun.action == "pull" else 1
		if not _beam_on or mode != _beam_mode:
			beam.visible = true
			beam.call(&"begin", mode)
			_beam_on = true
			_beam_mode = mode
		beam.call(&"set_endpoints", muzzle, aim)
	elif _beam_on:
		beam.call(&"release")
		_beam_on = false
		_beam_mode = -1
