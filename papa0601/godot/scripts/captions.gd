class_name Captions
extends RefCounted

const SHOW_TIME: float = 4.2
const FADE_TIME: float = 0.5

const CAPTIONS: Dictionary = {
	"ledge": {"name": "파편 고리", "line": "앞으로 나온 파편만 밟을 수 있습니다. 깜빡이면 곧 뒤로 돌아갑니다", "color": 0xffd98a},
	"blockA": {"name": "에너지 셀", "line": "지나가면 중력건 에너지가 찹니다. 잠시 뒤 다시 나타납니다", "color": 0x34e9ed},
	"shelf": {"name": "뭉친 쓰레기", "line": "밟으면 떨리다가 조각조각 흩어집니다. 멈추지 말고 건너세요", "color": 0xe6ecfa},
	"shelterA": {"name": "조석 쉘터", "line": "S를 누른 채 낮은 터널을 지나면, 나올 때 튀어 오릅니다", "color": 0x82f6f4},
	"blockC": {"name": "조각 합치기", "line": "틈 아래의 조각을 끌어 올려 합치세요. 그 끝에서 뛰면 중력건이 건너편에 닿습니다", "color": 0x8ff3c8},
	"blockN": {"name": "중력파", "line": "발판이 깜빡이면 곧 움직입니다. 가까워졌을 때 뛰세요", "color": 0xc4b2ff},
	"lab": {"name": "버려진 관측실", "line": "지도에 없는 시설입니다. 안에 무언가 남아 있습니다", "color": 0xffc46b},
	"blockD": {"name": "추격", "line": "블랙홀이 붉은 점선까지 부풀어 오릅니다. 위로 달아나세요", "color": 0xff8a7a},
	"blockJ": {"name": "마지막 발판", "line": "파편을 들고 블랙홀 가까이 떨어져, 큰 펜로즈로 궤도 밖까지 날아오르세요", "color": 0xd9ccff},
	"skyport": {"name": "궤도 밖", "line": "A·D로 날고, 발판을 당기다 놓으면 그 속도로 날아갑니다. 빛기둥 하나를 골라 나가세요", "color": 0xf4f8ff},
}

var name_label: Label
var line_label: Label
var seen: Dictionary = {}
var left: float = 0.0


func _init(assets: AssetsData, ui_parent: Node) -> void:
	name_label = _make_text(assets, ui_parent, 58.0, 30, true)
	line_label = _make_text(assets, ui_parent, 96.0, 17, false)
	begin()


func _make_text(assets: AssetsData, parent: Node, cy: float, size: int, bold: bool) -> Label:
	var lbl: Label = Label.new()
	lbl.size = Vector2(960.0, 56.0)
	lbl.position = Vector2(0.0, cy - 28.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", assets.font_sans_bold if bold else assets.font_sans)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", Easing.hex_color(0xf4f8ff))
	lbl.add_theme_color_override("font_outline_color", Easing.hex_color(0x05070f))
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.z_index = 850
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	return lbl


func begin() -> void:
	seen.clear()
	left = 0.0


func arrive(platform: GamePlatform) -> void:
	if not CAPTIONS.has(platform.name) or seen.has(platform.name):
		return
	seen[platform.name] = true
	show_caption(CAPTIONS[platform.name])


func show_caption(cap: Dictionary) -> void:
	left = SHOW_TIME
	name_label.text = String(cap["name"])
	name_label.add_theme_color_override("font_color", Easing.hex_color(int(cap["color"])))
	line_label.text = String(cap["line"])


func draw_captions(dt: float) -> void:
	left = maxf(0.0, left - dt)
	var alpha: float = minf(1.0, minf(left / FADE_TIME, (SHOW_TIME - left) / FADE_TIME))
	name_label.modulate.a = alpha
	line_label.modulate.a = alpha
	name_label.visible = alpha > 0.0
	line_label.visible = alpha > 0.0
