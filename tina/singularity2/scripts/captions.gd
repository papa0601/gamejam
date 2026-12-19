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
	# 2막
	"r2A1": {"name": "넓어진 간격", "line": "발판 사이가 멉니다. 꾹 눌러 높이 뛰고, 공중에서 방향을 끝까지 유지하세요", "color": 0xa9d4ff},
	"r2Control": {"name": "관제실 · 전력 분배기", "line": "E로 전력을 궤도 고리(동쪽) 또는 중력파 발생기(서쪽)로 돌립니다", "color": 0xf4f8ff},
	"r2L1": {"name": "하부 순환로", "line": "γ 심부 코어로 내려가는 길. 붕괴 2단계가 오면 통째로 삼켜집니다", "color": 0xff6a8a},
	"r2Alpha": {"name": "α 수집로", "line": "E로 코어를 분리하세요. 투석기를 타면 링 반대편으로 날아갑니다", "color": 0xffb45c},
	"r2Beta": {"name": "β 수집로", "line": "E로 코어를 분리하세요. 투석기를 타면 링 반대편으로 날아갑니다", "color": 0x6fd8ff},
	"r2Gamma": {"name": "γ 심부 코어", "line": "쉘터로 튀어 오른 뒤 중력건으로 위의 무거운 블록을 잡으세요", "color": 0xff6a8a},
	"r2Shuttle": {"name": "발사탑 기단", "line": "코어 2기와 두 중계소 회로가 갖춰지면 E로 직결하고, 탑 꼭대기 발사대까지 오릅니다", "color": 0x7dffb0},
	"r2W1": {"name": "무거운 블록 우회로", "line": "궤도 고리가 멈춰 있으면, 아래의 무거운 블록을 중력건으로 당겨 건너세요", "color": 0x34e9ed},
	"r2T1": {"name": "투석 착지대", "line": "다음에 쓰러지면 이곳에서 다시 시작합니다", "color": 0xffd36b},
	"r2T2": {"name": "투석 착지대", "line": "아래 무거운 블록은 α로, 왼쪽 턱은 동쪽 중계소로, 오른쪽 위는 상층 회랑으로 이어집니다", "color": 0xffd36b},
	"r2Archive": {"name": "기록 보관소", "line": "지도에 없는 방입니다. 블랙박스가 남아 있습니다", "color": 0xd6a8ff},
	"r2U3": {"name": "부표 클램프", "line": "건너편이 너무 멉니다. 아래에 떠 있는 부표 블록을 좌클릭으로 당겨 클램프에 물리세요", "color": 0x8ff3c8},
	"r2RelayE": {"name": "동쪽 중계소 · 차폐 외벽", "line": "벽에는 중력건이 듣지 않습니다. 코일을 우클릭으로 밀어 위의 소켓에 넣으세요", "color": 0x8ff3c8},
	"r2RelayW": {"name": "서쪽 중계소", "line": "코일이 멀리 떠내려갔습니다. 당겨 오고, 알맞은 자리에서 밀어 소켓에 넣으세요", "color": 0x8ff3c8},
	"r2C1": {"name": "동쪽 상층 회랑", "line": "멀지만 끝까지 남는 높은 길. 발사탑 기단까지 이어집니다", "color": 0xc9d2e6},
	"r2D1": {"name": "서쪽 상층 회랑", "line": "기록 보관소를 지나 발사탑 기단까지 이어지는 높은 길입니다", "color": 0xc9d2e6},
	"r2K1": {"name": "발사탑", "line": "꼭대기 발사대에 셔틀이 있습니다. 직결한 뒤에는 블랙홀이 쫓아 올라옵니다", "color": 0x7dffb0},
	"r2Pad": {"name": "발사대", "line": "발사 시퀀스가 시작됐다면 E로 셔틀을 점화하세요", "color": 0x7dffb0},
	"r2AnchorBase": {"name": "축퇴 안정탑", "line": "지도에 없는 탑. 관리자 권한이 있어야 깨어납니다", "color": 0xffc46b},
	"r2Zenith": {"name": "천정 제어실", "line": "재기동했다면 E로 닻을 내리세요", "color": 0xffc46b},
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
	lbl.add_theme_font_size_override("font_size", AssetsData.px_font_size(size))
	lbl.add_theme_color_override("font_color", Easing.hex_color(0xf4f8ff))
	lbl.add_theme_color_override("font_outline_color", Easing.hex_color(0x05070f))
	lbl.add_theme_constant_override("outline_size", AssetsData.px_outline(size) * 2)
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
