class_name Logs
extends RefCounted
## 길가에 떨어진 통신 단말. 지나가면 화면 아래에 기록이 뜬다. 멈춰 설 필요는 없다.

const COLOR: int = 0xffc46b
const UP: float = 24.0
const REACH: float = 46.0
const FADE: float = 0.4
const LINGER: float = 2.6
const PER_LETTER: float = 0.075

var scene: Node
var art: Graphics2D
var glows: SpriteBatch
var logs: Array[Dictionary] = []
var who_label: Label
var line_label: Label
var left: float = 0.0
var waiting: Array[Dictionary] = []
var aired: Dictionary = {}
var length: float = 0.0


func _init(game_scene: Node, world: Node2D, rings: Rings) -> void:
	scene = game_scene
	art = Graphics2D.new()
	glows = SpriteBatch.create(world, "LogGlowBatch", scene.assets.add_material)
	for entry in LogData.LOGS:
		logs.append({"data": entry, "floor": rings.find_platform(String(entry["at"])), "found": false})
	world.add_child(art)


func add_labels(ui_parent: Node) -> void:
	who_label = _make_text(ui_parent, 452.0, 15, scene.assets.font_sans_bold, COLOR)
	line_label = _make_text(ui_parent, 480.0, 19, scene.assets.font_sans, 0xf4f8ff)


func _make_text(parent: Node, cy: float, size: int, font: Font, color: int) -> Label:
	var lbl: Label = Label.new()
	lbl.size = Vector2(960.0, 40.0)
	lbl.position = Vector2(0.0, cy - 20.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", AssetsData.px_font_size(size))
	lbl.add_theme_color_override("font_color", Easing.hex_color(color))
	lbl.add_theme_color_override("font_outline_color", Easing.hex_color(0x05070f))
	lbl.add_theme_constant_override("outline_size", AssetsData.px_outline(size) * 2)
	lbl.z_index = 850
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.visible = false
	parent.add_child(lbl)
	return lbl


func begin() -> void:
	left = 0.0
	waiting.clear()
	aired.clear()
	for item in logs:
		item["found"] = false


## 앞의 글이 남아 있으면 끝나고 이어서 띄운다
func say(entry: Dictionary) -> void:
	if left > 0.0:
		waiting.append(entry)
		return
	who_label.text = "[ %s ]" % Lang.t(String(entry["who"]))
	line_label.text = Lang.t(String(entry["line"]))
	length = LINGER + PER_LETTER * Lang.letter_pace() * float(line_label.text.length())
	left = length
	scene.sound.play_tone("square", 0.07, 880.0, 880.0, 0.04)


## 관제 방송은 한 판에 한 번만
func air(entry: Dictionary) -> void:
	if aired.has(entry["line"]):
		return
	aired[entry["line"]] = true
	say(entry)


var found: int:
	get:
		return logs.filter(func(item: Dictionary) -> bool: return item["found"]).size()


func spot(item: Dictionary) -> Dictionary:
	var floor_p: GamePlatform = item["floor"]
	return {"angle": floor_p.angle + float(item["data"]["x"]) / floor_p.radius, "radius": floor_p.radius + UP}


func step(player: Player) -> void:
	for item in logs:
		var floor_p: GamePlatform = item["floor"]
		if item["found"] or floor_p.radius == INF or floor_p.collapsing > 0.0:
			continue
		var at: Dictionary = spot(item)
		var around: float = Easing.wrap_angle(float(at["angle"]) - player.angle_around) * float(at["radius"])
		if sqrt(around * around + pow(float(at["radius"]) - player.center_radius, 2.0)) > REACH:
			continue
		_find(item)


## 단말에 닿지 않아도 들리는 기록
func hear(floor_p: GamePlatform) -> void:
	for item in logs:
		if item["floor"] == floor_p and not item["found"]:
			_find(item)


func _find(item: Dictionary) -> void:
	item["found"] = true
	say(item["data"])
	scene.sound.cue(&"radio")  # [merge]


func draw_logs(dt: float, time_v: float) -> void:
	art.clear()
	glows.begin()
	for i in range(logs.size()):
		var item: Dictionary = logs[i]
		var floor_p: GamePlatform = item["floor"]
		if floor_p.radius == INF or not glows.sees(Vector2(sin(floor_p.angle), -cos(floor_p.angle)) * floor_p.radius, floor_p.length + 110.0):
			continue
		var at: Dictionary = spot(item)
		var blink: float = 0.5 + 0.5 * sin(time_v * 5.0 + float(i))
		_draw_terminal(float(at["angle"]), floor_p.radius, 0.25 if item["found"] else 1.0, blink)
		var r: float = floor_p.radius + 18.0
		if not item["found"]:
			var size: float = 90.0 + 20.0 * blink
			glows.add_sized(scene.assets.frame_quad("glow"), Vector2(sin(float(at["angle"])), -cos(float(at["angle"]))) * r, size, size, Easing.hex_color(COLOR, 0.45 + 0.3 * blink))
	glows.commit()

	left = maxf(0.0, left - dt)
	if left == 0.0 and not waiting.is_empty():
		say(waiting.pop_front())
	var alpha: float = minf(1.0, minf(left / FADE, (length - left) / FADE)) if left > 0.0 else 0.0
	for lbl in [who_label, line_label]:
		lbl.modulate.a = alpha
		lbl.visible = alpha > 0.0


func _draw_terminal(angle: float, floor_r: float, lit: float, blink: float) -> void:
	_box(angle, floor_r, -9.0, 9.0, 0.0, 15.0, 0x2a3346, 1.0)
	_box(angle, floor_r, -9.0, 9.0, 13.0, 15.0, 0x5c6a85, 1.0)
	_box(angle, floor_r, -6.0, 6.0, 4.0, 11.0, COLOR, lit * (0.55 + 0.45 * blink))
	_box(angle, floor_r, 5.0, 6.5, 15.0, 25.0, 0x5c6a85, 1.0)
	_box(angle, floor_r, 4.0, 7.5, 25.0, 28.0, COLOR, lit * blink)


func _box(angle: float, floor_r: float, x0: float, x1: float, y0: float, y1: float, color: int, alpha: float) -> void:
	var pts: Array = []
	for c in [[x0, y0], [x1, y0], [x1, y1], [x0, y1]]:
		var a: float = angle + float(c[0]) / floor_r
		pts.append(Vector2(sin(a), -cos(a)) * (floor_r + float(c[1])))
	art.fill_style(color, alpha).fill_points(pts)
