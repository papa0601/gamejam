class_name Quake
extends RefCounted
## 큰 펜로즈는 블랙홀의 회전을 뜯어 쓴다. 그때마다 중력장이 출렁이고 빛줄기가 몸으로 빨려 온다.
## 그림만 흔들고 충돌은 건드리지 않는다.

const LEAST_POWER: float = 0.5
const LEAST_APEX: float = 800.0
const FULL_APEX: float = 2300.0
const AMPLITUDE: float = 14.0
const WAVE_SPEED: float = 900.0
const TAIL: float = 320.0
const SHAKE: float = 9.0
const SHAKE_HZ: float = 9.0
const STREAKS: int = 22
const STREAK_TIME: float = 0.55
const TRAIL: int = 12
const COLORS: Array[int] = [0xfff7d6, 0xfbbf24, 0xfb923c]

var scene: Node
var copy: BackBufferCopy
var wave: ColorRect
var lines: Graphics2D
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var strength: float = 0.0
var front: float = 0.0
var left: float = 0.0
var since: float = INF
var streaks: Array[Dictionary] = []


func _init(game_scene: Node, parent_node: Node) -> void:
	scene = game_scene
	rng.seed = 340
	copy = BackBufferCopy.new()
	copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	copy.visible = false
	parent_node.add_child(copy)
	wave = scene._make_shader_rect("res://shaders/gravity_quake.gdshader")
	wave.material.set_shader_parameter("tail", TAIL)
	wave.visible = false
	parent_node.add_child(wave)
	lines = Graphics2D.new()
	lines.set_additive(true)
	parent_node.add_child(lines)


func reset() -> void:
	left = 0.0
	since = INF
	streaks.clear()


func play(boost: Dictionary, player: Player) -> void:
	var apex: float = float(boost.get("apex", 0.0))
	if boost["kind"] != "penrose" or float(boost["power"]) < LEAST_POWER or apex < LEAST_APEX:
		return
	scene.logs.air(LogData.LAST_HARVEST if Flight.open else LogData.FIRST_HARVEST)
	strength = float(boost["power"]) * clampf(apex / FULL_APEX, 0.35, 1.0)
	# 물결은 블랙홀 가장자리에서 떠난다. 멀면 화면 바로 아래에서 시작해 펜로즈와 이어져 보이게 한다
	var zoom: float = float(scene.view["zoom"])
	front = maxf(scene.hole.size * zoom, player.radius * zoom - 220.0)
	left = (540.0 * 1.4 + TAIL * 2.0) / WAVE_SPEED
	since = 0.0
	streaks.clear()
	for i in range(STREAKS):
		var turn: float = rng.randf_range(-0.5, 0.5)
		streaks.append({
			"angle": player.angle_around + turn,
			"bend": signf(turn) * rng.randf_range(0.15, 0.45),
			"delay": rng.randf_range(0.0, 0.3),
			"color": COLORS[i % COLORS.size()],
		})
	scene.sound.play_tone("sawtooth", 1.1, 64.0, 30.0, 0.1 * strength)


func draw_quake(dt: float, player: Player, project: Callable) -> void:
	lines.clear()
	since += dt
	var was: bool = left > 0.0
	left = maxf(0.0, left - dt)
	var active: bool = left > 0.0
	copy.visible = active
	wave.visible = active
	if active:
		front += WAVE_SPEED * dt
		var mat: ShaderMaterial = wave.material
		mat.set_shader_parameter("hole", Vector2(float(scene.view["x"]), float(scene.view["y"])))
		mat.set_shader_parameter("front", front)
		mat.set_shader_parameter("amplitude", AMPLITUDE * strength)
	if active or was:
		_shake(active, player)
	if since < STREAK_TIME * 1.8 and player.alive:
		_draw_streaks(player, project)


func _shake(active: bool, player: Player) -> void:
	var zoom: float = float(scene.view["zoom"])
	for i in range(scene.platform_art.size()):
		var art: Variant = scene.platform_art[i]
		var platform: GamePlatform = art.platform
		var behind: float = front - platform.radius * zoom
		if not active or platform.radius == INF or behind <= 0.0 or (player.grounded and player.standing_on == platform):
			art.holder.position = Vector2.ZERO
			continue
		var size: float = SHAKE * strength * exp(-behind / (TAIL * 1.5)) / zoom
		var phase: float = since * TAU * SHAKE_HZ + float(i) * 1.7
		art.holder.position = Vector2(sin(phase), cos(phase * 0.7)) * size


func _draw_streaks(player: Player, project: Callable) -> void:
	var goal: Vector2 = _screen(project.call(player.angle_around, player.center_radius))
	for s in streaks:
		var t: float = (since - float(s["delay"])) / STREAK_TIME
		if t <= 0.0 or t > 1.3:
			continue
		var from: Vector2 = _screen(project.call(float(s["angle"]), scene.hole.size))
		var span: Vector2 = goal - from
		var middle: Vector2 = from + span * 0.5 + span.orthogonal() * float(s["bend"])
		var last: Variant = null
		for i in range(TRAIL):
			var u: float = clampf(t - float(i) * 0.02, 0.0, 1.0)
			u *= u
			var at: Vector2 = from.lerp(middle, u).lerp(middle.lerp(goal, u), u)
			if last != null and at.distance_to(last) > 0.5:
				lines.line_style(2.6 if i < 5 else 1.4, int(s["color"]), 0.9 * (1.0 - float(i) / float(TRAIL)))
				lines.line_between(last.x, last.y, at.x, at.y)
			last = at


func _screen(spot: Dictionary) -> Vector2:
	return Vector2(float(spot["x"]), float(spot["y"]))
