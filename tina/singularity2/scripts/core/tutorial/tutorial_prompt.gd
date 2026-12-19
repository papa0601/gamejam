class_name TutorialPrompt
extends Control

## 튜토리얼 키 안내·마우스 시범(HUD 레이어, 논리 480×270 px). 원본: papa0601 opening/key_prompt.gd, cursor_demo.gd.
## papa는 960×540 기준 2px 도트였다. 여기서는 논리 1px 격자에 정수 사각형만 그린다(Scale 없음, 원칙 3).
## TutorialFlow가 매 프레임 set_keys / set_cursor / set_caption으로 상태를 넣는다(없으면 숨김). 시간은 실시간 초.

const SPACE_WIDTH := 36
const LETTER_WIDTH := 15
const HEIGHT := 13
const DEPTH := 3
const CYCLE := 0.85
const INK := Color("#0e1f3e")
const CREAM := Color("#f3dcc8")
const SIDE := Color("#7f7380")
const MOUSE_BODY := Color("#a89c9b")

## papa CursorDemo 도트 원고 그대로(문자 1개 = 논리 1px)
const ARROW: Array[String] = [
	"#..........", "##.........", "#o#........", "#oo#.......", "#ooo#......", "#oooo#.....", "#ooooo#....",
	"#oooooo#...", "#ooooooo#..", "#oooooooo#.", "#ooooo#####", "#oo#oo#....", "#o#.#oo#...", "##..#oo#...", ".....##....",
]
const MOUSE: Array[String] = [
	"...#######...", "..#LLL#RRR#..", ".#LLLL#RRRR#.", "#LLLL#W#RRRR#", "#LLLL#W#RRRR#", "#LLLL#W#RRRR#", "#LLLLL#RRRRR#",
	"#############", "#ooooooooooo#", "#ooooooooooo#", "#ooooooooooo#", "#ooooooooooo#", ".#ooooooooo#.", "..#ooooooo#..", "...#######...",
]
const C_LEAVE := 0.25
const C_ARRIVE := 1.05
const C_PRESS := 1.25
const C_RELEASE := 2.65
const C_FADE := 2.75
const C_CYCLE := 3.1

var keys: PackedStringArray = [] ## "SPACE" 또는 한 글자
var held := false
var anchor := Vector2.ZERO ## 키 묶음 가운데(HUD px)
var color := Color("#34e9ed")
var caption := ""
var cursor_on := false
var cursor_from := Vector2.ZERO
var cursor_to := Vector2.ZERO
var cursor_button := 0 ## 0 왼쪽, 1 오른쪽
var _key_time := 0.0
var _cursor_time := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)

func clear() -> void:
	keys = PackedStringArray()
	caption = ""
	cursor_on = false

func set_keys(new_keys: PackedStringArray, at: Vector2, is_held: bool, key_color: Color) -> void:
	keys = new_keys
	anchor = at
	held = is_held
	color = key_color

func set_cursor(from: Vector2, to: Vector2, button: int, cursor_color: Color) -> void:
	cursor_on = true
	cursor_from = from
	cursor_to = to
	cursor_button = button
	color = cursor_color

func _process(delta: float) -> void:
	_key_time = _key_time + delta if not keys.is_empty() else 0.0
	_cursor_time = _cursor_time + delta if cursor_on else 0.0
	queue_redraw()

func _draw() -> void:
	if not keys.is_empty():
		_draw_keys()
	if cursor_on:
		_draw_cursor()
	if not caption.is_empty():
		var font := get_theme_default_font()
		if font != null:
			var width := font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			var pos := Vector2(roundf((size.x - width) * 0.5), size.y - 34.0)
			draw_rect(Rect2(pos + Vector2(-4, -11), Vector2(width + 8, 15)), Color(INK, 0.85))
			draw_string(font, pos, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, CREAM)

func _draw_keys() -> void:
	var widths: Array[int] = []
	var total := 0
	for k in keys:
		var w := SPACE_WIDTH if k == "SPACE" else LETTER_WIDTH
		widths.append(w)
		total += w
	total += 4 * (keys.size() - 1)
	var phase := fposmod(_key_time, CYCLE) / CYCLE
	var pressed := phase > 0.5 and phase < (0.97 if held else 0.75)
	var alpha := minf(1.0, _key_time / 0.12)
	var left := roundi(anchor.x - total * 0.5)
	var top := roundi(anchor.y - HEIGHT * 0.5)
	var font := get_theme_default_font()
	for i in keys.size():
		var w := widths[i]
		var push := DEPTH - 1 if pressed else 0
		if phase > 0.5:
			var spread := (phase - 0.5) * 2.0
			var grow := 4 + roundi(13.0 * spread)
			_stroke(Rect2i(left - grow / 2, top - grow / 2 + DEPTH, w + grow, HEIGHT + grow), Color(color, 0.8 * (1.0 - spread) * alpha))
		draw_rect(Rect2i(left - 1, top - 1 + push, w + 2, HEIGHT + 2 + DEPTH - push), Color(INK, alpha))
		draw_rect(Rect2i(left, top + push, w, HEIGHT + DEPTH - push), Color(SIDE, alpha))
		draw_rect(Rect2i(left, top + push, w, HEIGHT), Color(color if pressed else CREAM, alpha))
		if keys[i] == "SPACE":
			draw_rect(Rect2i(left + 11, top + 8 + push, 14, 1), Color(INK, alpha))
			draw_rect(Rect2i(left + 11, top + 5 + push, 1, 3), Color(INK, alpha))
			draw_rect(Rect2i(left + 24, top + 5 + push, 1, 3), Color(INK, alpha))
		elif font != null:
			draw_string(font, Vector2(left + 4, top + 11 + push), keys[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(INK, alpha))
		left += w + 4

func _stroke(rect: Rect2i, c: Color) -> void:
	draw_rect(Rect2i(rect.position, Vector2i(rect.size.x, 1)), c)
	draw_rect(Rect2i(rect.position + Vector2i(0, rect.size.y - 1), Vector2i(rect.size.x, 1)), c)
	draw_rect(Rect2i(rect.position, Vector2i(1, rect.size.y)), c)
	draw_rect(Rect2i(rect.position + Vector2i(rect.size.x - 1, 0), Vector2i(1, rect.size.y)), c)

func _draw_cursor() -> void:
	var t_cyc := fposmod(_cursor_time, C_CYCLE)
	var e := clampf((t_cyc - C_LEAVE) / (C_ARRIVE - C_LEAVE), 0.0, 1.0)
	e = 4.0 * e * e * e if e < 0.5 else 1.0 - pow(-2.0 * e + 2.0, 3.0) * 0.5 # cubic in-out
	var p := Vector2i(cursor_from.lerp(cursor_to, e).round())
	var pressed := t_cyc >= C_PRESS and t_cyc < C_RELEASE
	var alpha := minf(clampf(t_cyc / 0.15, 0.0, 1.0), clampf((C_CYCLE - t_cyc) / (C_CYCLE - C_FADE), 0.0, 1.0))
	if pressed:
		var spread := fposmod(t_cyc - C_PRESS, 0.45) / 0.45
		var radius := 5 + roundi(15.0 * spread)
		var steps := radius * 6
		for i in steps:
			var a := TAU * float(i) / float(steps)
			draw_rect(Rect2i(p + Vector2i(roundi(cos(a) * radius), roundi(sin(a) * radius)), Vector2i.ONE), Color(color, (1.0 - spread) * alpha))
	var sink := 1 if pressed else 0
	_pixels(ARROW, p + Vector2i(sink, sink), {"#": INK, "o": CREAM}, alpha)
	var lit := color if pressed else CREAM
	_pixels(MOUSE, p + Vector2i(14, 7), {"#": INK, "L": lit if cursor_button == 0 else CREAM, "R": lit if cursor_button == 1 else MOUSE_BODY, "W": SIDE, "o": MOUSE_BODY}, alpha)

func _pixels(rows: Array[String], origin: Vector2i, colors: Dictionary, alpha: float) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == ".":
				continue
			draw_rect(Rect2i(origin + Vector2i(x, y), Vector2i.ONE), Color(colors[ch], alpha))
