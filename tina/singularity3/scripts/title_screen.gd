class_name TitleScreen
extends RefCounted

const NAME_TEXT: String = "Fly me from the Singularity"
const LINE_TEXT: String = "무너진 에너지 시설. 남은 길은 바깥뿐이다."

const WIDE_X: float = 660.0
const WIDE_Y: float = 292.0
const WIDE_ZOOM: float = 0.4
const SWAY_ANGLE: float = 0.22
const SWAY_SPEED: float = 0.13
const ZOOM_TIME: float = 2.4
const APPEAR_TIME: float = 1.6

var scene: Node
var shown: bool = true
var time_elapsed: float = 0.0
var away: float = 1.0

var title_glow: Sprite2D
var name_label: Label
var line_label: Label
var hint_label: Label


func _init(game_scene: Node, ui_parent: Node) -> void:
	scene = game_scene

	title_glow = scene.assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
	title_glow.position = Vector2(324.0, 206.0)
	scene.assets.set_glow_size(title_glow, 620.0, 150.0)
	title_glow.modulate = Easing.hex_color(0xff8a3c, 0.0)
	title_glow.z_index = 899
	ui_parent.add_child(title_glow)

	name_label = _make_text(ui_parent, 206.0, NAME_TEXT, 52, 0xfff3e2, true)  # 영문 제목 폭 520px(라벨 600px 안)
	name_label.add_theme_color_override("font_shadow_color", Easing.hex_color(0xff8a3c, 0.35))
	name_label.add_theme_constant_override("shadow_offset_x", 0)
	name_label.add_theme_constant_override("shadow_offset_y", 0)
	name_label.add_theme_constant_override("shadow_outline_size", 2)

	line_label = _make_text(ui_parent, 266.0, LINE_TEXT, 17, 0xc9b6a8, false)
	hint_label = _make_text(ui_parent, 352.0, "아무 키나 누르세요", 16, 0xa9d4ff, false)


func _make_text(parent: Node, cy: float, content: String, size: int, color_hex: int, bold: bool) -> Label:
	var lbl: Label = Label.new()
	lbl.text = content
	lbl.size = Vector2(600.0, 100.0)
	lbl.position = Vector2(64.0, cy - 50.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", scene.assets.font_serif_bold if bold else scene.assets.font_serif)
	lbl.add_theme_font_size_override("font_size", AssetsData.px_font_size(size))
	lbl.add_theme_color_override("font_color", Easing.hex_color(color_hex))
	lbl.z_index = 900
	lbl.modulate.a = 0.0
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	return lbl


func start() -> void:
	if not shown:
		return
	shown = false
	time_elapsed = 0.0
	scene.opening.any_key = false
	scene.ambience.unlock()
	scene.sound.play_start()


func frame(dt: float, view: Dictionary) -> void:
	if away == 0.0:
		return
	time_elapsed += dt
	if not shown:
		away = 1.0 - clampf(time_elapsed / ZOOM_TIME, 0.0, 1.0)
	var far: float = Easing.cubic_in_out(away)
	view["x"] = lerpf(float(view["x"]), WIDE_X, far)
	view["y"] = lerpf(float(view["y"]), WIDE_Y, far)
	view["zoom"] = lerpf(float(view["zoom"]), WIDE_ZOOM, far)
	view["sway"] = SWAY_ANGLE * sin(scene.clock * SWAY_SPEED) * far

	var a_name: float = _appear(0.3)
	var a_line: float = _appear(1.0)
	var a_hint: float = _appear(1.8) * (0.65 + 0.35 * sin(time_elapsed * 3.0))
	name_label.modulate.a = a_name
	title_glow.modulate.a = a_name * 0.45
	line_label.modulate.a = a_line
	hint_label.modulate.a = a_hint
	var any_vis: bool = away > 0.0 or a_name > 0.0 or a_line > 0.0 or a_hint > 0.0
	set_text_visible(any_vis)


func set_text_visible(on: bool) -> void:
	name_label.visible = on
	title_glow.visible = on
	line_label.visible = on
	hint_label.visible = on


func _appear(from_t: float) -> float:
	if shown:
		return clampf((time_elapsed - from_t) / APPEAR_TIME, 0.0, 1.0)
	return clampf(1.0 - time_elapsed / 0.5, 0.0, 1.0)
