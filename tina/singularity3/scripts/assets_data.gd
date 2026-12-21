class_name AssetsData
extends RefCounted

const CELL: float = 96.0
const TOP: float = 2.0

const JOIN_ENDS: Array[Vector2] = [Vector2(6.0 / 16.0, 2.0 / 20.0), Vector2(9.0 / 16.0, 2.0 / 20.0)]
const JOIN_SEAM: Vector2 = Vector2(12.0 / 24.0, 2.0 / 20.0)

const FIT: Dictionary = {"fixed": 0.08, "heavy": 0.08, "light": 0.2}

const SHEETS: Dictionary = {
	"walk": {"file": "researcher_walk.png", "fw": 64, "fh": 96},
	"jump": {"file": "researcher_jump.png", "fw": 64, "fh": 96},
	"crouch": {"file": "researcher_crouch_walk.png", "fw": 64, "fh": 96},
	"debris": {"file": "debris.png", "fw": 40, "fh": 36},
	"platforms": {"file": "platforms.png", "fw": 96, "fh": 24},
	"platforms-light": {"file": "platforms_light.png", "fw": 96, "fh": 24},
	"platforms-heavy": {"file": "platforms_heavy.png", "fw": 96, "fh": 40},
	"join-ends": {"file": "platform_join_ends.png", "fw": 16, "fh": 20},
	"join-seam": {"file": "platform_join_seam.png", "fw": 24, "fh": 20},
	"energy-cell": {"file": "energy_cell.png", "fw": 24, "fh": 24},
	"shelter-tunnel": {"file": "shelter_tunnel.png", "fw": 0, "fh": 0},
	"gravity-item": {"file": "gravity_item.png", "fw": 0, "fh": 0},
	"gravity-body": {"file": "gravity_body.png", "fw": 0, "fh": 0},
	"gravity-body-active": {"file": "gravity_body_active.png", "fw": 0, "fh": 0},
	"gravity-beam": {"file": "gravity_beam.png", "fw": 32, "fh": 12},
	"gravity-muzzle": {"file": "gravity_muzzle.png", "fw": 24, "fh": 24},
	"gravity-field": {"file": "gravity_target_field.png", "fw": 40, "fh": 40},
	"gravity-lock": {"file": "gravity_lock_on.png", "fw": 40, "fh": 40},
	"gravity-release": {"file": "gravity_release.png", "fw": 40, "fh": 40},
	"penrose-particles": {"file": "penrose_particles.png", "fw": 16, "fh": 16},
	"penrose-rings": {"file": "penrose_rings.png", "fw": 48, "fh": 48},
	"background-debris": {"file": "background_debris.png", "fw": 80, "fh": 60},
	"background-glass-1": {"file": "background_glass_1.png", "fw": 0, "fh": 0},
	"background-glass-2": {"file": "background_glass_2.png", "fw": 0, "fh": 0},
	"background-glass-3": {"file": "background_glass_3.png", "fw": 0, "fh": 0},
	"micro-debris": {"file": "micro_debris.png", "fw": 16, "fh": 16},
	"flame-small": {"file": "flame_small.png", "fw": 12, "fh": 16},
	"flame-jet": {"file": "flame_jet.png", "fw": 24, "fh": 16},
	"electric-spark": {"file": "electric_spark.png", "fw": 16, "fh": 16},
}

const GUN_PALETTES: Dictionary = {
	"push": {
		0x125367: 0x6b3414, 0x176a83: 0x8a451a, 0x089fad: 0xc4621f, 0x0ac9cc: 0xf0892e,
		0x34e9ed: 0xffa45c, 0x82f6f4: 0xffd09a, 0xdcfdf5: 0xfff3df,
	},
	"jam": {
		0x125367: 0x4a1014, 0x176a83: 0x6e161a, 0x089fad: 0xa8221f, 0x0ac9cc: 0xe0362e,
		0x34e9ed: 0xff6a5c, 0x82f6f4: 0xffa89c, 0xdcfdf5: 0xffe8e2,
	},
}

var textures: Dictionary = {}
var sheet_meta: Dictionary = {}
var beam_frames: Dictionary = {}
var shelter_slices: Array[AtlasTexture] = []
var add_material: CanvasItemMaterial
var font_sans: Font
var font_sans_bold: Font
var font_serif: Font
var font_serif_bold: Font
var font_mono_bold: Font
var _layouts: Dictionary = {}


func _init() -> void:
	add_material = CanvasItemMaterial.new()
	add_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_init_fonts()
	_load_textures()
	_build_glow_texture()
	_build_gun_palettes()
	_build_shelter_slices()
	_build_layouts()


## [singularity2] 글꼴 통일: papa 시스템 글꼴 대신 tina Mona10x12(픽셀 글꼴, 안티앨리어싱·서브픽셀 끔) 하나.
## 굵기·세리프 구분은 없앤다(픽셀 글꼴 가짜 굵게는 1px 번짐을 만든다).
const PIXEL_FONT := preload("res://assets/fonts/Mona10x12.ttf")
const PIXEL_FONT_SIZE := 12


## Mona 원 크기(12px)의 정수배로 내린다. 버림이라 원래 자리보다 넓어지지 않는다.
static func px_font_size(size: int) -> int:
	return maxi(1, floori(float(size) / PIXEL_FONT_SIZE)) * PIXEL_FONT_SIZE


## 픽셀 글꼴 외곽선: 원 크기 배율당 1px.
static func px_outline(size: int) -> int:
	return px_font_size(size) / PIXEL_FONT_SIZE


func _init_fonts() -> void:
	font_sans = PIXEL_FONT
	font_sans_bold = PIXEL_FONT
	font_serif = PIXEL_FONT
	font_serif_bold = PIXEL_FONT
	font_mono_bold = PIXEL_FONT


func _load_textures() -> void:
	for key in SHEETS.keys():
		var spec: Dictionary = SHEETS[key]
		var path: String = "res://assets/%s" % spec["file"]
		var tex: Texture2D = load(path)
		if tex == null:
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			tex = ImageTexture.create_from_image(img)
		textures[key] = tex
		var w: int = int(tex.get_width())
		var h: int = int(tex.get_height())
		var fw: int = int(spec["fw"]) if int(spec["fw"]) > 0 else w
		var fh: int = int(spec["fh"]) if int(spec["fh"]) > 0 else h
		sheet_meta[key] = {
			"fw": fw,
			"fh": fh,
			"hframes": maxi(1, int(w / fw)),
			"vframes": maxi(1, int(h / fh)),
		}


func _build_glow_texture() -> void:
	var size: int = 128
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center: float = 64.0
	for y in range(size):
		for x in range(size):
			var d: float = sqrt(pow(float(x) + 0.5 - center, 2.0) + pow(float(y) + 0.5 - center, 2.0)) / center
			var a: float = 0.0
			if d < 0.3:
				a = lerpf(1.0, 0.35, d / 0.3)
			elif d < 1.0:
				a = lerpf(0.35, 0.0, (d - 0.3) / 0.7)
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, a))
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	textures["glow"] = tex
	sheet_meta["glow"] = {"fw": size, "fh": size, "hframes": 1, "vframes": 1}


func _build_gun_palettes() -> void:
	for part in ["beam", "muzzle", "field", "lock", "release"]:
		var src_key: String = "gravity-%s" % part
		var src_tex: Texture2D = textures[src_key]
		var src_img: Image = src_tex.get_image()
		if src_img.is_compressed():
			src_img.decompress()
		src_img.convert(Image.FORMAT_RGBA8)
		var meta: Dictionary = sheet_meta[src_key]
		if part == "beam":
			beam_frames[src_key] = _extract_horizontal_frames(src_img, 8)
		for style in GUN_PALETTES.keys():
			var pal: Dictionary = GUN_PALETTES[style]
			var dst_img: Image = src_img.duplicate()
			var w: int = dst_img.get_width()
			var h: int = dst_img.get_height()
			for y in range(h):
				for x in range(w):
					var c: Color = dst_img.get_pixel(x, y)
					if c.a <= 0.0:
						continue
					var code: int = (c.r8 << 16) | (c.g8 << 8) | c.b8
					if pal.has(code):
						var repl: int = int(pal[code])
						dst_img.set_pixel(x, y, Easing.hex_color(repl, c.a))
			var dst_key: String = "%s-%s" % [src_key, style]
			textures[dst_key] = ImageTexture.create_from_image(dst_img)
			sheet_meta[dst_key] = meta.duplicate()
			if part == "beam":
				beam_frames[dst_key] = _extract_horizontal_frames(dst_img, 8)


func _extract_horizontal_frames(img: Image, count: int) -> Array[ImageTexture]:
	var fw: int = int(img.get_width() / count)
	var fh: int = img.get_height()
	var frames: Array[ImageTexture] = []
	for i in range(count):
		var sub: Image = img.get_region(Rect2i(i * fw, 0, fw, fh))
		frames.append(ImageTexture.create_from_image(sub))
	return frames


func _build_shelter_slices() -> void:
	var tex: Texture2D = textures["shelter-tunnel"]
	var slice_w: int = 20
	var count: int = int(200 / slice_w)
	for i in range(count):
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * slice_w, 0, slice_w, 62)
		shelter_slices.append(atlas)


func make_sprite(key: String, frame_idx: int = 0, origin: Vector2 = Vector2(0.5, 0.5), additive: bool = false) -> Sprite2D:
	var sp: Sprite2D = Sprite2D.new()
	set_sprite_frame(sp, key, frame_idx, origin)
	if additive:
		sp.material = add_material
	return sp


func set_sprite_frame(sp: Sprite2D, key: String, frame_idx: int = 0, origin: Vector2 = Vector2(0.5, 0.5)) -> void:
	var tex: Texture2D = textures[key]
	var meta: Dictionary = sheet_meta[key]
	if sp.texture != tex:
		sp.texture = tex
	sp.hframes = meta["hframes"]
	sp.vframes = meta["vframes"]
	sp.frame = clampi(frame_idx, 0, sp.hframes * sp.vframes - 1)
	sp.centered = false
	sp.offset = Vector2(-origin.x * float(meta["fw"]), -origin.y * float(meta["fh"]))


## [singularity3] set_sprite_frame과 같은 영역을 SpriteBatch용 조각으로 돌려준다(노드 없이 그리기).
## {"tex", "src"(시트 안 프레임 영역), "dst"(origin 기준 로컬 사각형)}. 같은 키·프레임·origin은 캐시를 재사용한다.
var _quads: Dictionary = {}

func frame_quad(key: String, frame_idx: int = 0, origin: Vector2 = Vector2(0.5, 0.5)) -> Dictionary:
	var cache_key: String = "%s|%d|%s" % [key, frame_idx, origin]
	if _quads.has(cache_key):
		return _quads[cache_key]
	var tex: Texture2D = textures[key]
	var meta: Dictionary = sheet_meta[key]
	var hf: int = int(meta["hframes"])
	var vf: int = int(meta["vframes"])
	var cell: Vector2 = tex.get_size() / Vector2(float(hf), float(vf))
	var f: int = clampi(frame_idx, 0, hf * vf - 1)
	var quad: Dictionary = {
		"tex": tex,
		"src": Rect2(Vector2(float(f % hf), float(f / hf)) * cell, cell),
		"dst": Rect2(Vector2(-origin.x * float(meta["fw"]), -origin.y * float(meta["fh"])), cell),
	}
	_quads[cache_key] = quad
	return quad


func set_glow_size(sp: Sprite2D, width: float, height: float) -> void:
	sp.scale = Vector2(width / 128.0, height / 128.0)


func _piece(sheet: String, height: float, frame: int, width: float, left: float = -1.0) -> Dictionary:
	var actual_left: float = (CELL - width) * 0.5 if left < 0.0 else left
	return {
		"sheet": sheet,
		"frame": frame,
		"width": width,
		"origin": Vector2((actual_left + width * 0.5) / CELL, TOP / height),
	}


func _build_layouts() -> void:
	var walkway: Dictionary = _piece("platforms", 24.0, 0, 32.0)
	var shield: Dictionary = _piece("platforms", 24.0, 1, 32.0)
	var truss: Dictionary = _piece("platforms", 24.0, 2, 58.0)
	var harvester: Dictionary = _piece("platforms", 24.0, 3, 60.0)
	var corridor: Dictionary = _piece("platforms", 24.0, 4, 80.0)
	var bridge: Dictionary = _piece("platforms", 24.0, 5, 80.0)

	var l0: Dictionary = _piece("platforms-light", 24.0, 0, 92.0, 2.0)
	var l1: Dictionary = _piece("platforms-light", 24.0, 1, 96.0, 0.0)
	var l2: Dictionary = _piece("platforms-light", 24.0, 2, 90.0, 3.0)

	var h0: Dictionary = _piece("platforms-heavy", 40.0, 0, 82.0, 14.0)
	var h1: Dictionary = _piece("platforms-heavy", 40.0, 1, 96.0, 0.0)
	var h2: Dictionary = _piece("platforms-heavy", 40.0, 2, 82.0, 0.0)

	_layouts = {
		"light": [
			[l0], [l1], [l2],
			[l0, l1], [l1, l2],
			[l2, l0, l1],
		],
		"heavy": [
			[h0, h1, h2],
			[h0, h1, h1, h2],
		],
		"fixed": [
			[corridor, harvester, bridge, walkway],
			[truss, corridor, harvester, truss],
			[bridge, truss, shield, corridor],
			[harvester, bridge],
			[corridor, truss],
			[truss, harvester, truss],
			[harvester, truss, harvester],
			[corridor, truss, harvester],
			[bridge, harvester, truss],
		],
	}


func _total_width(pieces: Array) -> float:
	var s: float = 0.0
	for p in pieces:
		s += float(p["width"])
	return s


func choose_pieces(length: float, weight: String, variant: int) -> Dictionary:
	var layouts: Array = _layouts[weight]
	var fit_lim: float = float(FIT[weight])
	var close: Array = []
	for pieces in layouts:
		var misfit: float = absf(log(length / _total_width(pieces)))
		if misfit < fit_lim:
			close.append(pieces)
	var chosen: Array
	if close.size() > 0:
		chosen = close[variant % close.size()]
	else:
		chosen = layouts[0]
		var best_misfit: float = absf(log(length / _total_width(chosen)))
		for i in range(1, layouts.size()):
			var m: float = absf(log(length / _total_width(layouts[i])))
			if m < best_misfit:
				best_misfit = m
				chosen = layouts[i]
	return {"pieces": chosen, "scale": length / _total_width(chosen)}
