class_name PixelUi
extends RefCounted

## [singularity3] 픽셀 UI 부품: 버튼·슬라이더·표시등·창 틀을 발판과 같은 재질(어두운 외벽 + 바랜 덮개판 + 리벳)로 그린다.
## - 색은 assets/platforms*.png, shelter_tunnel.png에서 뽑은 색만 쓴다. 주황은 표시등·게이지에만 조금.
## - 모든 그림은 논리 1px 격자에 확대 없이 찍는다. 둥근 모서리 대신 계단으로 깎은 모서리(안티앨리어싱 없음).
## - 늘어나는 부품은 9조각(StyleBoxTexture): 모서리는 그대로, 가운데 단색 부분만 늘어난다.

const INK := Color("0a1020")
const HULL := Color("191f30")
const HULL_WARM := Color("2b2636")
const EDGE := Color("373342")
const PLATE_DARK := Color("4a3c44")
const PLATE_MID := Color("62575d")
const PLATE_DIM := Color("766666")
const PLATE := Color("9e8982")
const PLATE_LIGHT := Color("baa199")
const PLATE_EDGE := Color("e0cabb")
const STEEL := Color("5b6d83")
const RUST := Color("9e6344")
const RUST_LIGHT := Color("b98360")
const LAMP := Color("d9925a")

const TEXT := Color("c3b5b1")
const TEXT_BRIGHT := Color("f3e3d5")
const TEXT_DIM := Color("7f7380")

const CUT := 3 ## 모서리를 깎는 계단 크기
const NONE := Color(0, 0, 0, 0)


# ── 그리기 도구 ────────────────────────────────────────────────────────
## 모서리를 45도 계단으로 깎은 판. 테두리(INK) 1px, 위·왼쪽 밝은 모서리, 아래·오른쪽 어두운 모서리
static func _plate(w: int, h: int, face: Color, light: Color, shade: Color, border: Color = INK) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	for y in h:
		for x in w:
			var corner := mini(x, w - 1 - x) + mini(y, h - 1 - y)
			var side := mini(mini(x, w - 1 - x), mini(y, h - 1 - y))
			var color := face
			if corner < CUT:
				color = NONE
			elif side == 0 or corner == CUT:
				color = border
			elif side == 1 or corner == CUT + 1:
				color = light if x + y < (w + h) / 2 - 1 else shade
			img.set_pixel(x, y, color)
	return img


static func _nine(img: Image, edge: int, pad: Vector2, shift: float = 0.0) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	sb.set_texture_margin_all(edge)
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y + shift
	sb.content_margin_bottom = pad.y - shift
	return sb


# ── 버튼 ──────────────────────────────────────────────────────────────
static func dress_button(btn: Button, font: Font, font_size: int) -> void:
	btn.focus_mode = Control.FOCUS_NONE # 키 입력(Space 등)이 버튼으로 새지 않게
	btn.add_theme_font_override("font", font)
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_constant_override("h_separation", 6)
	btn.add_theme_color_override("font_color", TEXT)
	for state in ["font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(state, TEXT_BRIGHT)
	btn.add_theme_color_override("font_disabled_color", TEXT_DIM)
	var pad := Vector2(8.0, 4.0)
	var pressed := _nine(_plate(16, 16, HULL_WARM, INK, PLATE_DARK), 6, pad, 1.0)
	var looks := {
		"normal": _nine(_plate(16, 16, PLATE_DARK, PLATE_DIM, HULL_WARM), 6, pad),
		"hover": _nine(_plate(16, 16, PLATE_MID, PLATE_LIGHT, EDGE), 6, pad),
		"pressed": pressed,
		"hover_pressed": pressed,
		"disabled": _nine(_plate(16, 16, HULL, HULL_WARM, HULL_WARM), 6, pad),
	}
	for state in looks:
		btn.add_theme_stylebox_override(state, looks[state])


## 켜짐·꺼짐 표시등(버튼 아이콘용 8×8)
static func lamp(on: bool) -> ImageTexture:
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(1, 0, 6, 8), INK)
	img.fill_rect(Rect2i(0, 1, 8, 6), INK)
	img.fill_rect(Rect2i(2, 2, 4, 4), LAMP if on else EDGE)
	img.fill_rect(Rect2i(2, 2, 2, 1), TEXT_BRIGHT if on else PLATE_DARK)
	return ImageTexture.create_from_image(img)


# ── 슬라이더 ───────────────────────────────────────────────────────────
## 칸 하나 = 5%(8px). 용광로 칸처럼 채워지는 게이지. 폭은 8의 배수(160px = 20칸)로 쓴다
static func dress_slider(slider: HSlider) -> void:
	slider.focus_mode = Control.FOCUS_NONE
	slider.add_theme_constant_override("center_grabber", 1)
	var full := _cells(RUST, RUST_LIGHT, PLATE_DARK)
	slider.add_theme_stylebox_override("slider", _cells(HULL_WARM, EDGE, HULL_WARM))
	slider.add_theme_stylebox_override("grabber_area", full)
	slider.add_theme_stylebox_override("grabber_area_highlight", full)
	slider.add_theme_icon_override("grabber", _knob(PLATE, PLATE_EDGE, PLATE_MID))
	slider.add_theme_icon_override("grabber_highlight", _knob(PLATE_LIGHT, TEXT_BRIGHT, PLATE_DIM))
	slider.add_theme_icon_override("grabber_disabled", _knob(PLATE_MID, PLATE_DIM, EDGE))


static func _cells(face: Color, light: Color, shade: Color) -> StyleBoxTexture:
	var img := Image.create_empty(8, 10, false, Image.FORMAT_RGBA8)
	img.fill(INK)
	img.fill_rect(Rect2i(1, 2, 6, 6), face)
	img.fill_rect(Rect2i(1, 2, 6, 1), light)
	img.fill_rect(Rect2i(1, 7, 6, 1), shade)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.content_margin_top = 5.0
	sb.content_margin_bottom = 5.0
	return sb


static func _knob(face: Color, light: Color, shade: Color) -> ImageTexture:
	var img := Image.create_empty(10, 18, false, Image.FORMAT_RGBA8)
	img.fill_rect(Rect2i(1, 0, 8, 18), INK)
	img.fill_rect(Rect2i(0, 1, 10, 16), INK)
	img.fill_rect(Rect2i(1, 1, 8, 16), face)
	img.fill_rect(Rect2i(1, 1, 8, 1), light)
	img.fill_rect(Rect2i(1, 1, 1, 15), light)
	img.fill_rect(Rect2i(8, 2, 1, 15), shade)
	img.fill_rect(Rect2i(1, 16, 8, 1), shade)
	for y in [6, 9, 12]:
		img.fill_rect(Rect2i(3, y, 4, 1), shade)
	return ImageTexture.create_from_image(img)


# ── 창 ────────────────────────────────────────────────────────────────
## 정비 해치 모양 창: 위에 바랜 덮개판(제목 자리), 아래는 이음새와 리벳이 있는 어두운 외벽
class Hatch extends PanelContainer:
	const HEADER := 38
	const STEP := 8 ## 창 모서리를 깎는 크기

	func _init() -> void:
		var pad := StyleBoxEmpty.new()
		pad.content_margin_left = 28.0
		pad.content_margin_right = 28.0
		pad.content_margin_top = 8.0
		pad.content_margin_bottom = 18.0
		add_theme_stylebox_override("panel", pad)

	func _box(x: float, y: float, w: float, h: float, color: Color) -> void:
		draw_rect(Rect2(x, y, w, h), color)

	## 네 모서리를 계단으로 깎은 단색 판(가로줄로 채운다)
	func _cut_box(at: Rect2, cut: int, color: Color) -> void:
		for i in cut:
			var inset := float(cut - i)
			_box(at.position.x + inset, at.position.y + i, at.size.x - inset * 2.0, 1.0, color)
			_box(at.position.x + inset, at.end.y - 1.0 - i, at.size.x - inset * 2.0, 1.0, color)
		_box(at.position.x, at.position.y + cut, at.size.x, at.size.y - cut * 2.0, color)

	func _rivet(x: float, y: float, dark: Color, light: Color) -> void:
		_box(x, y, 2.0, 2.0, dark)
		_box(x, y, 1.0, 1.0, light)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# 외벽
		_cut_box(Rect2(0, 0, w, h), STEP, INK)
		_cut_box(Rect2(2, 2, w - 4, h - 4), STEP - 1, EDGE)
		_cut_box(Rect2(4, 4, w - 8, h - 8), STEP - 2, HULL)
		# 외벽 이음새: 어두운 골 + 옅은 모서리
		for x in [18.0, w - 20.0]:
			_box(x, HEADER + 8, 1.0, h - HEADER - 22, INK)
			_box(x + 1.0, HEADER + 8, 1.0, h - HEADER - 22, HULL_WARM)
		for y in [h - 12.0, h - 9.0]:
			_box(26.0, y, w - 52.0, 1.0, HULL_WARM)
		for x in [10.0, w - 12.0]:
			for y in [HEADER + 14.0, h * 0.5 + 12.0, h - 20.0]:
				_rivet(x, y, INK, PLATE_MID)
		# 덮개판
		var plate := Rect2(8, 6, w - 16, HEADER - 8)
		_cut_box(plate.grow(1.0), 5, INK)
		_cut_box(plate, 4, PLATE)
		_box(plate.position.x + 4, plate.position.y, plate.size.x - 8, 1.0, PLATE_EDGE)
		_box(plate.position.x + 3, plate.position.y + 1, plate.size.x - 6, 1.0, PLATE_LIGHT)
		_box(plate.position.x + 4, plate.end.y - 2, plate.size.x - 8, 2.0, PLATE_DIM)
		for x in [plate.position.x + 8, plate.end.x - 10]:
			_rivet(x, plate.position.y + 7, PLATE_DARK, PLATE_EDGE)
			_rivet(x, plate.end.y - 9, PLATE_DARK, PLATE_EDGE)
		# 덮개판의 긁힌 자국
		for mark in [[44, 9, 9], [50, 10, 6], [w - 92, 19, 12], [w - 86, 20, 5]]:
			_box(mark[0], plate.position.y + mark[1], mark[2], 1.0, PLATE_DIM)
		# 덮개판 아래 철제 띠와 표시등
		_box(12.0, HEADER + 1, w - 24.0, 1.0, STEEL)
		for x in [30.0, w - 38.0]:
			_box(x, HEADER + 4, 8.0, 3.0, HULL_WARM)
			_box(x + 1.0, HEADER + 5, 6.0, 1.0, RUST)
			_box(x + 3.0, HEADER + 5, 2.0, 1.0, LAMP)
