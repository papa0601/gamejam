class_name Ending
extends RefCounted

const FADE_TIME: float = 0.9
const SHADE: float = 0.78
const READY_TIME: float = 1.4

var scene: Node
var rings: Rings
var seen: Dictionary = {}

var shade: ColorRect
var title_label: Label
var name_label: Label
var story_label: Label
var record_label: Label
var keys_label: Label
var text_parts: Array[Label] = []

var time_elapsed: float = 0.0
var deaths: int = 0
var done: bool = false
var since: float = 0.0


static func clock_text(seconds: float) -> String:
	var mins: int = int(floor(seconds / 60.0))
	var secs: int = int(floor(fposmod(seconds, 60.0)))
	return "%d:%02d" % [mins, secs]


func _init(game_scene: Node, ui_parent: Node, rings_ref: Rings) -> void:
	scene = game_scene
	rings = rings_ref
	var w: float = 960.0
	var h: float = 540.0

	shade = ColorRect.new()
	shade.color = Easing.hex_color(0x05070f, 1.0)
	shade.position = Vector2(-w * 0.1, -h * 0.1)
	shade.size = Vector2(w * 1.2, h * 1.2)
	shade.z_index = 1000
	shade.modulate.a = 0.0
	shade.visible = false
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_parent.add_child(shade)

	title_label = _make_text(ui_parent, -120.0, 44, 0xf4f8ff)
	name_label = _make_text(ui_parent, -62.0, 24, 0xffffff)
	story_label = _make_text(ui_parent, 14.0, 19, 0xdfe6f5)
	record_label = _make_text(ui_parent, 96.0, 18, 0xa9d4ff)
	keys_label = _make_text(ui_parent, 142.0, 15, 0x8a92aa)
	text_parts = [title_label, name_label, story_label, record_label, keys_label]
	begin()


func _make_text(parent: Node, y_off: float, font_size: int, color_hex: int) -> Label:
	var lbl: Label = Label.new()
	lbl.size = Vector2(960.0, 120.0)
	lbl.position = Vector2(0.0, 270.0 + y_off - 60.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", scene.assets.font_sans)
	lbl.add_theme_font_size_override("font_size", AssetsData.px_font_size(font_size))
	lbl.add_theme_color_override("font_color", Easing.hex_color(color_hex))
	lbl.add_theme_constant_override("line_spacing", 8)
	lbl.z_index = 1000
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	return lbl


func begin() -> void:
	time_elapsed = 0.0
	deaths = 0
	resume()


func resume() -> void:
	done = false
	since = 0.0


var ready: bool:
	get:
		return done and since > READY_TIME


func step(dt: float, player: Player) -> bool:
	if done:
		return true
	time_elapsed += dt
	if scene.act2.active or scene.act2.entering:
		return done
	if player.grounded and player.standing_on != null:
		for ending in EndingsData.ENDINGS:
			if rings.find_platform(String(ending["exit"])) == player.standing_on:
				# 관측 기록을 찾고 L3로 나가면 끝이 아니라, 폭주를 멈추러 되돌아간다(2막)
				if goes_back(String(ending["exit"])):
					scene.act2.begin_from_exit(ending)
				else:
					finish(ending)
				break
	return done


func goes_back(exit_name: String) -> bool:
	return exit_name == EndingsData.BACK and scene.lab.found


func finish_custom(title: String, name_text: String, color: int, lines: String, record: String, keys: String) -> void:
	done = true
	since = 0.0
	scene.sound.play_escape()
	title_label.text = title
	name_label.text = name_text
	name_label.add_theme_color_override("font_color", Easing.hex_color(color))
	story_label.text = lines
	record_label.text = record
	keys_label.text = keys


func finish(ending: Dictionary) -> void:
	done = true
	seen[String(ending["exit"])] = true
	scene.sound.play_escape()
	title_label.text = "탈출 성공"
	name_label.text = String(ending["name"])
	name_label.add_theme_color_override("font_color", Easing.hex_color(int(ending["color"])))
	# 관측실의 기록을 찾았으면 결말에 한 줄이 더 붙는다
	story_label.text = Lang.t(String(ending["lines"])) + ("\n" + Lang.t(String(ending["record"])) if scene.lab.found and ending.has("record") else "")
	record_label.text = Lang.f("%s   ·   빨려 들어간 횟수 %d   ·   통신 기록 %d/%d   ·   결말 %d/%d", [
		clock_text(time_elapsed), deaths, scene.logs.found, scene.logs.logs.size(), seen.size(), EndingsData.ENDINGS.size() + int(seen.has(Act2.ANCHORED))
	])
	keys_label.text = "Space  하늘로 돌아가기      R  처음부터 다시"


func draw_ending(dt: float) -> void:
	if done:
		since += dt
	var shade_a: float = SHADE * clampf(since / FADE_TIME, 0.0, 1.0)
	shade.modulate.a = shade_a
	shade.visible = shade_a > 0.0
	for i in range(text_parts.size()):
		var from_t: float = FADE_TIME * (0.4 + 0.15 * float(i))
		var a: float = clampf((since - from_t) / FADE_TIME, 0.0, 1.0)
		text_parts[i].modulate.a = a
		text_parts[i].visible = a > 0.0
