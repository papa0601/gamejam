class_name Exits
extends RefCounted

const MARGIN_X: float = 70.0
const MARGIN_Y: float = 34.0
const LABEL_HEIGHT: float = 70.0
const ARROW: float = 26.0
const BEAM_UP: float = -500.0
const LABEL_W: float = 240.0
const LABEL_H: float = 36.0

var scene: Node
var fork: GamePlatform
var arrows: Graphics2D
var signs: Array[Dictionary] = []


func _init(game_scene: Node, parent_node: Node, rings: Rings, fork_platform: GamePlatform) -> void:
	scene = game_scene
	fork = fork_platform
	arrows = Graphics2D.new()
	parent_node.add_child(arrows)
	for entry in EndingsData.ENDINGS:
		var color: int = int(entry["color"])
		var glows: Array[Sprite2D] = []
		for tint in [color, 0xffffff]:
			var g: Sprite2D = scene.assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
			g.modulate = Easing.hex_color(tint)
			g.visible = false
			parent_node.add_child(g)
			glows.append(g)
		var label: Label = Label.new()
		label.text = String(entry["name"])
		label.size = Vector2(LABEL_W, LABEL_H)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", scene.assets.font_sans_bold)
		label.add_theme_font_size_override("font_size", AssetsData.px_font_size(17))
		label.add_theme_color_override("font_color", Easing.hex_color(color))
		label.add_theme_color_override("font_outline_color", Easing.hex_color(0x05070f))
		label.add_theme_constant_override("outline_size", 2)
		label.visible = false
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		parent_node.add_child(label)
		signs.append({
			"platform": rings.find_platform(String(entry["exit"])),
			"color": color,
			"glows": glows,
			"label": label,
			"name": String(entry["name"]),
		})


func draw_exits(time_v: float, zoom: float, checkpoint: GamePlatform, project: Callable) -> void:
	var w: float = 960.0
	var h: float = 540.0
	arrows.clear()
	var placed: Array[Vector2] = []
	for sign_d in signs:
		var platform: GamePlatform = sign_d["platform"]
		var color: int = int(sign_d["color"])
		var glows: Array = sign_d["glows"]
		var label: Label = sign_d["label"]
		var shown: bool = platform.radius != INF
		var pulse: float = 1.0 + 0.06 * sin(time_v * 3.0)
		var base: Dictionary = project.call(platform.angle, platform.radius + BEAM_UP if shown else 0.0)
		var widths: Array[float] = [420.0, 120.0]
		var heights: Array[float] = [3600.0, 2400.0]
		for i in range(2):
			var g: Sprite2D = glows[i]
			g.visible = shown
			g.position = Vector2(float(base["x"]), float(base["y"]))
			g.rotation = float(base["lean"])
			scene.assets.set_glow_size(g, widths[i] * zoom * pulse, heights[i] * zoom)
			g.modulate.a = 0.7

		var back: bool = scene.ending.goes_back(platform.name)
		if platform.name == EndingsData.BACK:
			label.text = EndingsData.BACK_NAME if back else String(sign_d["name"])
		if shown and back:
			_draw_pod(platform, color, time_v, zoom, project)
		label.visible = shown and checkpoint == fork
		if not label.visible:
			continue
		var spot: Dictionary = project.call(platform.angle, platform.radius + LABEL_HEIGHT / zoom)
		var sx: float = float(spot["x"])
		var sy: float = float(spot["y"])
		var x: float = clampf(sx, MARGIN_X, w - MARGIN_X)
		var y: float = clampf(sy, MARGIN_Y, h - MARGIN_Y)
		# 오른쪽 아래는 작은 지도 자리
		if x > w - 180.0:
			y = minf(y, h - 160.0)
		# 같은 구석에 몰린 이름은 아래로(아래쪽 구석이면 위로) 비켜 쓴다
		for other in placed:
			if absf(other.x - x) < 110.0 and absf(other.y - y) < 26.0:
				y = other.y + (28.0 if other.y < h * 0.5 else -28.0)
		placed.append(Vector2(x, y))
		label.position = Vector2(x - LABEL_W * 0.5, y - LABEL_H * 0.5)
		var away: float = sqrt(pow(sx - x, 2.0) + pow(sy - y, 2.0))
		if away < 1.0:
			continue
		var toward: float = atan2(sy - y, sx - x)
		var p0: Vector2 = _tip(x, y, toward, 0.0, 9.0)
		var p1: Vector2 = _tip(x, y, toward, 2.4, 8.0)
		var p2: Vector2 = _tip(x, y, toward, -2.4, 8.0)
		arrows.fill_style(color, 0.75 + 0.25 * sin(time_v * 6.0)).fill_triangle(p0.x, p0.y, p1.x, p1.y, p2.x, p2.y)


func _draw_pod(platform: GamePlatform, color: int, time_v: float, zoom: float, project: Callable) -> void:
	# 출구 발판 위의 수송 캡슐(열린 문, 깜빡이는 탑승등)
	var a: float = platform.angle
	var r: float = platform.radius
	var w: float = 24.0 / r
	var shell: Array = []
	for c in [[-w, -2.0], [-w * 1.1, 40.0], [-w * 0.6, 66.0], [0.0, 76.0], [w * 0.6, 66.0], [w * 1.1, 40.0], [w, -2.0]]:
		var pt: Dictionary = project.call(a + float(c[0]), r + float(c[1]))
		shell.append(Vector2(float(pt["x"]), float(pt["y"])))
	arrows.fill_style(0x0d1424, 0.55).fill_points(shell)
	arrows.line_style(3.0 * zoom, color, 0.9).stroke_points(shell, true)
	var lamp: Dictionary = project.call(a, r + 86.0)
	arrows.fill_style(color, 0.5 + 0.5 * sin(time_v * 5.0)).fill_circle(float(lamp["x"]), float(lamp["y"]), 5.0 * zoom)
	for side in [-1.0, 1.0]:
		var d0: Dictionary = project.call(a + side * w * 1.6, r)
		var d1: Dictionary = project.call(a + side * w * 1.7, r + 44.0)
		arrows.line_style(5.0 * zoom, 0xb9a79a, 1.0).line_between(float(d0["x"]), float(d0["y"]), float(d1["x"]), float(d1["y"]))


func _tip(x: float, y: float, toward: float, turn: float, dist: float) -> Vector2:
	return Vector2(
		x + cos(toward) * ARROW * 1.6 + cos(toward + turn) * dist,
		y + sin(toward) * ARROW + sin(toward + turn) * dist
	)
