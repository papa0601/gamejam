class_name GravityWave
extends RefCounted

const CLOSE_COLOR: int = 0x82f6f4
const FAR_COLOR: int = 0xa98bff
const HALF: float = GimmickTuning.WAVE_PERIOD * 0.5
const SEEN: float = 1.5
const REACH_UP: float = 700.0

var scene: Node
var platforms: Array[GamePlatform]
var base_radius: float = 1190.0
var lines: Graphics2D
var time_elapsed: float = 0.0
var warned: bool = false
# 발판을 받아 전원이 끊겼는지 돌려준다. 끊긴 발판은 제자리(spread 0)에 멈춘다.
var halted_cb: Callable = Callable()


func _init(game_scene: Node, parent_node: Node, wave_platforms: Array[GamePlatform]) -> void:
	scene = game_scene
	platforms = wave_platforms
	if platforms.size() > 0:
		base_radius = float(platforms[0].home["radius"])
	lines = Graphics2D.new()
	parent_node.add_child(lines)
	for platform in platforms:
		var p: GamePlatform = platform
		p.path = func(ahead: float) -> float:
			return angle_at(p, 0.0 if is_halted(p) else spread(p, ahead))
	reset()


func is_halted(platform: GamePlatform) -> bool:
	return halted_cb.is_valid() and bool(halted_cb.call(platform))


func reset() -> void:
	time_elapsed = GimmickTuning.WAVE_EASE
	warned = false


func phase(platform: GamePlatform, ahead: float = 0.0) -> float:
	var late: float = (float(platform.home["radius"]) - base_radius) / GimmickTuning.WAVE_SPEED
	return wrapf(time_elapsed + ahead - late, 0.0, GimmickTuning.WAVE_PERIOD)


func spread(platform: GamePlatform, ahead: float = 0.0) -> float:
	var t: float = phase(platform, ahead)
	var moved: float = Easing.sine_in_out(clampf(fposmod(t, HALF) / GimmickTuning.WAVE_EASE, 0.0, 1.0))
	return 1.0 - moved if t < HALF else moved


func angle_at(platform: GamePlatform, sp: float) -> float:
	return float(platform.home["angle"]) + (sp * GimmickTuning.WAVE_SHIFT) / float(platform.home["radius"])


func step(dt: float) -> void:
	time_elapsed += dt
	for platform in platforms:
		platform.move_to(angle_at(platform, 0.0 if is_halted(platform) else spread(platform)))


func draw_wave(player: Player, view: Dictionary, hole_size: float, project: Callable) -> void:
	lines.clear()
	var near: Array[GamePlatform] = []
	for platform in platforms:
		if platform.radius != INF and platform.collapsing == 0.0 and not is_halted(platform) and absf(Easing.wrap_angle(float(platform.home["angle"]) - player.angle_around)) < SEEN:
			near.append(platform)
	if near.is_empty():
		return
	_draw_ripples(view, hole_size, player.radius + REACH_UP)
	for platform in near:
		_draw_platform(platform, float(view["zoom"]), project)
	_tick(near[0])


func _draw_ripples(view: Dictionary, hole_size: float, top: float) -> void:
	var first: int = int(ceil((time_elapsed - (top - base_radius) / GimmickTuning.WAVE_SPEED) / HALF))
	var last: int = int(floor((time_elapsed + (base_radius - hole_size) / GimmickTuning.WAVE_SPEED) / HALF))
	var vx: float = float(view["x"])
	var vy: float = float(view["y"])
	var vz: float = float(view["zoom"])
	for i in range(first, last + 1):
		var r: float = base_radius + (time_elapsed - float(i) * HALF) * GimmickTuning.WAVE_SPEED
		var fade: float = minf(1.0, minf((r - hole_size) / 200.0, (top - r) / 300.0))
		if fade <= 0.0:
			continue
		var color: int = CLOSE_COLOR if (i % 2 == 0) else FAR_COLOR
		lines.line_style(26.0 * vz, color, 0.1 * fade).stroke_circle(vx, vy, r * vz)
		lines.line_style(3.0, color, 0.75 * fade).stroke_circle(vx, vy, r * vz)


func _draw_platform(platform: GamePlatform, zoom: float, project: Callable) -> void:
	var t: float = phase(platform)
	var leaving: bool = t < HALF
	var color: int = FAR_COLOR if leaving else CLOSE_COLOR
	var left: float = HALF - fposmod(t, HALF)
	var warning: bool = left < GimmickTuning.WAVE_WARN
	var blink: float = 0.5 + 0.5 * sin((GimmickTuning.WAVE_WARN - left) * 22.0) if warning else 0.0
	var half: float = platform.length * 0.5
	var r: float = platform.radius

	for sp in [0.0, 1.0]:
		var is_next: bool = (sp == 1.0) if leaving else (sp == 0.0)
		var ang: float = angle_at(platform, sp)
		lines.line_style(2.0, FAR_COLOR if sp == 1.0 else CLOSE_COLOR, (0.45 + 0.55 * blink) if is_next else 0.25)
		var corners: Array = [
			project.call(ang - half / r, r - 22.0),
			project.call(ang - half / r, r + 4.0),
			project.call(ang + half / r, r + 4.0),
			project.call(ang + half / r, r - 22.0),
		]
		lines.line_between(float(corners[0]["x"]), float(corners[0]["y"]), float(corners[1]["x"]), float(corners[1]["y"]))
		lines.line_between(float(corners[2]["x"]), float(corners[2]["y"]), float(corners[3]["x"]), float(corners[3]["y"]))
		for i in range(8):
			var p0: Dictionary = project.call(ang + (-half + (2.0 * half * (float(i) + 0.2)) / 8.0) / r, r + 4.0)
			var p1: Dictionary = project.call(ang + (-half + (2.0 * half * (float(i) + 0.8)) / 8.0) / r, r + 4.0)
			lines.line_between(float(p0["x"]), float(p0["y"]), float(p1["x"]), float(p1["y"]))

	var a: Dictionary = project.call(platform.angle - half / r, r + 1.0)
	var m: Dictionary = project.call(platform.angle, r + 1.0)
	var b: Dictionary = project.call(platform.angle + half / r, r + 1.0)
	var top_col: int = color if warning else (CLOSE_COLOR if leaving else FAR_COLOR)
	lines.line_style((8.0 if warning else 4.0) * zoom, top_col, (0.35 + 0.65 * blink) if warning else 0.7)
	lines.stroke_points([a, m, b])
	if not warning:
		return

	var way: float = 1.0 if leaving else -1.0
	var run: float = fposmod((GimmickTuning.WAVE_WARN - left) * 2.2, 1.0)
	for i in range(3):
		var x: float = way * (-34.0 + 34.0 * (float(i) + run))
		var tip: Dictionary = project.call(platform.angle + (x + way * 15.0) / r, r + 46.0)
		var alpha: float = run if i == 0 else (1.0 - run if i == 2 else 1.0)
		lines.line_style(5.0 * zoom, color, alpha)
		for height_v in [32.0, 60.0]:
			var foot: Dictionary = project.call(platform.angle + x / r, r + height_v)
			lines.line_between(float(foot["x"]), float(foot["y"]), float(tip["x"]), float(tip["y"]))


func _tick(platform: GamePlatform) -> void:
	var t: float = phase(platform)
	var warning: bool = HALF - fposmod(t, HALF) < GimmickTuning.WAVE_WARN
	if warning and not warned:
		var pitch: float = 330.0 if t < HALF else 620.0
		scene.sound.play_tone("square", 0.09, pitch, pitch, 0.05)
		scene.delay_call(0.16, func() -> void:
			scene.sound.play_tone("square", 0.09, pitch, pitch, 0.05)
		)
	warned = warning
