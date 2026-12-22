class_name Rests
extends RefCounted
## 긴 비행 중간의 쉼터 발판. 밟으면 다음부터 여기서 다시 시작하고, 블랙홀은 그 아래까지 따라 부푼다.

const COLOR: int = 0xbfe6ff
const LIT: int = 0x8ff3c8
const STEP_DOWN: float = 1200.0
const CAPTION: Dictionary = {"name": "쉼터", "line": "떨어져도 여기서 다시 시작합니다", "color": 0xbfe6ff}

var scene: Node
var lines: Graphics2D
var glows: SpriteBatch
var rests: Array[Dictionary] = []


func _init(game_scene: Node, world: Node2D, platforms: Array[GamePlatform]) -> void:
	scene = game_scene
	glows = SpriteBatch.create(world, "RestGlowBatch", scene.assets.add_material)
	for platform in platforms:
		if not platform.name.begins_with(Flight.REST):
			continue
		rests.append({"platform": platform})
	lines = Graphics2D.new()
	world.add_child(lines)


func step(player: Player) -> void:
	if not player.grounded or player.standing_on == null:
		return
	var floor_p: GamePlatform = player.standing_on
	if not floor_p.name.begins_with(Flight.REST):
		return
	# 마지막에 밟은 쉼터. 다만 한 단계 아래 쉼터로는 되돌아가지 않는다
	if floor_p == Flight.rest:
		return
	if Flight.rest != null and float(floor_p.home["radius"]) < float(Flight.rest.home["radius"]) - STEP_DOWN:
		return
	Flight.rest = floor_p
	scene.captions.show_caption(CAPTION)
	scene.sound.play_tone("triangle", 0.35, 523.0, 523.0, 0.08)
	scene.delay_call(0.14, func() -> void: scene.sound.play_tone("triangle", 0.5, 784.0, 784.0, 0.08))


func draw_rests(time_v: float) -> void:
	lines.clear()
	glows.begin()
	for item in rests:
		var platform: GamePlatform = item["platform"]
		if platform.radius == INF or not glows.sees(_at(platform.angle, platform.radius), platform.length + 170.0):
			continue
		var color: int = LIT if platform == Flight.rest else COLOR
		var r: float = platform.radius
		var pulse: float = 0.5 + 0.5 * sin(time_v * 2.2)
		glows.add_sized(scene.assets.frame_quad("glow"), _at(platform.angle, r + 40.0), platform.length * 1.7, 260.0, Easing.hex_color(color, 0.35 + 0.15 * pulse), platform.angle)
		for side in [-1.0, 1.0]:
			var a: float = platform.angle + side * (platform.length * 0.5 - 14.0) / r
			var foot: Vector2 = _at(a, r)
			var top: Vector2 = _at(a, r + 44.0)
			lines.line_style(4.0, 0x5c6a85).line_between(foot.x, foot.y, top.x, top.y)
			lines.fill_style(color, 0.6 + 0.4 * pulse).fill_circle(top.x, top.y, 6.0)
	glows.commit()


func _at(angle: float, radius: float) -> Vector2:
	return Vector2(sin(angle), -cos(angle)) * radius
