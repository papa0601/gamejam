class_name KeyPrompt
extends RefCounted

const SPACE_WIDTH: float = 72.0
const LETTER_WIDTH: float = 30.0
const HEIGHT: float = 26.0
const DEPTH: float = 5.0
const CYCLE: float = 0.85

var graphics: Graphics2D
var held: bool = false
var letter_label: Label = null
var time_elapsed: float = 0.0


func _init(assets: AssetsData, parent_node: Node, letter: String = "", is_held: Variant = null) -> void:
	graphics = Graphics2D.new()
	parent_node.add_child(graphics)
	held = bool(is_held) if is_held != null else (letter != "")
	if letter != "":
		letter_label = Label.new()
		letter_label.text = letter
		letter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter_label.add_theme_font_override("font", assets.font_mono_bold)
		letter_label.add_theme_font_size_override("font_size", AssetsData.px_font_size(18))
		letter_label.add_theme_color_override("font_color", Easing.hex_color(0x0e1f3e))
		letter_label.size = Vector2(LETTER_WIDTH, HEIGHT)
		letter_label.visible = false
		parent_node.add_child(letter_label)


func draw_prompt(dt: float, spot: Variant, color: int) -> void:
	time_elapsed = time_elapsed + dt if spot != null else 0.0
	graphics.clear()
	if letter_label != null:
		letter_label.visible = spot != null
	if spot == null:
		return
	var width: float = LETTER_WIDTH if letter_label != null else SPACE_WIDTH
	var x: float = float(spot["x"])
	var y: float = float(spot["y"])

	var phase: float = fposmod(time_elapsed, CYCLE) / CYCLE
	var pressed: bool = phase > 0.5 and phase < (0.97 if held else 0.75)
	var alpha: float = minf(1.0, time_elapsed / 0.12)
	graphics.modulate.a = alpha

	var left: float = round(x - width * 0.5)
	var top: float = round(y - HEIGHT * 0.5)
	var push: float = DEPTH - 1.0 if pressed else 0.0

	if phase > 0.5:
		var spread: float = (phase - 0.5) * 2.0
		var grow: float = 8.0 + 26.0 * spread
		graphics.line_style(2.0, color, 0.8 * (1.0 - spread))
		graphics.stroke_rect(left - grow * 0.5, top - grow * 0.5 + DEPTH, width + grow, HEIGHT + grow)
	graphics.fill_style(0x0e1f3e).fill_rect(left - 2.0, top - 2.0 + push, width + 4.0, HEIGHT + 4.0 + DEPTH - push)
	graphics.fill_style(0x7f7380).fill_rect(left, top + push, width, HEIGHT + DEPTH - push)
	graphics.fill_style(color if pressed else 0xf3dcc8).fill_rect(left, top + push, width, HEIGHT)
	if letter_label != null:
		letter_label.position = Vector2(left, top + push)
		letter_label.modulate.a = alpha
		return
	graphics.fill_style(0x0e1f3e)
	graphics.fill_rect(left + 22.0, top + 15.0 + push, 28.0, 3.0)
	graphics.fill_rect(left + 22.0, top + 9.0 + push, 3.0, 6.0)
	graphics.fill_rect(left + 47.0, top + 9.0 + push, 3.0, 6.0)
