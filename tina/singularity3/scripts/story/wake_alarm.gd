class_name WakeAlarm
extends RefCounted
## 깨어나는 장면: 느린 붉은 경보와 단말 문구. 일어나고 잠시 뒤 사라진다. 조작을 막지 않는다.

const TEXT: String = "수확률 340%.\n안전 한계 초과."
const RED: int = 0xff3b2e
const PER_LETTER: float = 0.06
const PULSE: float = 1.7
const HOLD: float = 2.6
const FADE: float = 0.6
const EDGE: float = 80.0

var scene: Node
var edges: Graphics2D
var label: Label
var clock: float = 0.0
var left: float = 0.0


func _init(game_scene: Node, ui_parent: Node) -> void:
	scene = game_scene
	edges = Graphics2D.new()
	edges.z_index = 800
	ui_parent.add_child(edges)
	label = Label.new()
	label.position = Vector2(0.0, 64.0)
	label.size = Vector2(960.0, 80.0)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", scene.assets.font_sans_bold)
	label.add_theme_font_size_override("font_size", AssetsData.px_font_size(24))
	label.add_theme_color_override("font_color", Easing.hex_color(0xffb4aa))
	label.add_theme_color_override("font_outline_color", Easing.hex_color(0x1a0508))
	label.add_theme_constant_override("outline_size", AssetsData.px_outline(24) * 2)
	label.z_index = 850
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.visible = false
	ui_parent.add_child(label)


## 누워 있는 동안 켜져 있고, 일어나면 HOLD초 뒤 꺼진다
func draw_alarm(dt: float, lying: bool) -> void:
	if lying:
		if left <= 0.0:
			clock = 0.0
		left = HOLD + FADE
	elif left > 0.0:
		left = maxf(0.0, left - dt)
	edges.clear()
	label.visible = left > 0.0
	if left <= 0.0:
		return
	clock += dt
	var alpha: float = minf(1.0, left / FADE)
	label.modulate.a = alpha
	label.text = TEXT
	label.visible_characters = int(clock / (PER_LETTER * Lang.letter_pace()))
	var a: float = (0.5 - 0.5 * cos(clock / PULSE * TAU)) * 0.5 * alpha
	edges.fill_gradient_rect(0.0, 540.0 - EDGE, 960.0, EDGE, RED, 0.0, 0.0, a, a)
	edges.fill_gradient_rect(0.0, 0.0, 960.0, EDGE, RED, a, a, 0.0, 0.0)
	edges.fill_gradient_rect(0.0, 0.0, EDGE, 540.0, RED, a, 0.0, a, 0.0)
	edges.fill_gradient_rect(960.0 - EDGE, 0.0, EDGE, 540.0, RED, 0.0, a, 0.0, a)
