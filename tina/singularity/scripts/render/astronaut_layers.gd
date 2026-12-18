extends RefCounted

const CELL := Vector2i(64, 64)
const FOOT := Vector2i(32, 48)
const SIDES := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const ART_ROOT := "res://assets/imported/character_astronaut/"
const MASK_INDEX := ART_ROOT + "frame_masks.json"
const HELMET_FILL := Color("#3e2731")

var _mask_paths := {}
var _masks := {}
var _sheet_frames := {}

func _init() -> void:
	if not FileAccess.file_exists(MASK_INDEX):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MASK_INDEX))
	if data is Dictionary:
		_mask_paths = data
	else:
		push_error("Invalid astronaut frame mask index: " + MASK_INDEX)

func mask_for(clip: StringName, frame: int) -> Texture2D:
	var key := "%s/%d" % [clip, frame]
	if not _mask_paths.has(key):
		return null
	if not _masks.has(key):
		_masks[key] = load(ART_ROOT.path_join(_mask_paths[key])) as Texture2D
	return _masks[key]

## The animation slot may refer to a non-sequential cell in the sheet.
static func source_frame(texture: Texture2D, animation: StringName, frame: int) -> Array:
	if texture is AtlasTexture and texture.atlas != null:
		var path: String = texture.atlas.resource_path
		if path.begins_with(ART_ROOT) and path.ends_with("_sheet.png"):
			var clip := path.get_file().trim_suffix("_sheet.png")
			var cell := Vector2i(texture.region.position) / CELL
			@warning_ignore("integer_division")
			var columns: int = texture.atlas.get_width() / CELL.x
			return [StringName(clip), cell.x + cell.y * columns]
	return [animation, frame]

func sheet_frame(clip: StringName, frame: int) -> Texture2D:
	var key := "%s/%d" % [clip, frame]
	if not _sheet_frames.has(key):
		var result: AtlasTexture
		var path := ART_ROOT.path_join("%s_sheet.png" % clip)
		if ResourceLoader.exists(path, "Texture2D"):
			var atlas := load(path) as Texture2D
			var grid := Vector2i(atlas.get_size()) / CELL
			if grid.x > 0 and frame >= 0 and frame < grid.x * grid.y:
				result = AtlasTexture.new()
				result.atlas = atlas
				@warning_ignore("integer_division")
				var cell := Vector2i(frame % grid.x, frame / grid.x)
				result.region = Rect2(cell * CELL, CELL)
				result.filter_clip = true
		_sheet_frames[key] = result
	return _sheet_frames[key]

static func frame_image(frame: Texture2D) -> Image:
	if frame is AtlasTexture and frame.atlas != null and frame.region.has_area() and not frame.margin.has_area():
		return frame.atlas.get_image().get_region(Rect2i(frame.region))
	return frame.get_image()

## R removes the baked outline. G moves the original pixel to the visor.
static func split(source: Image, mask: Image) -> Dictionary:
	if source == null or source.get_size() != CELL or source.get_used_rect().size == Vector2i.ZERO:
		return {}
	if mask != null and mask.get_size() != CELL:
		push_error("Astronaut layer mask must be 64x64")
		return {}
	var body := source.duplicate() as Image
	body.convert(Image.FORMAT_RGBA8)
	var face := Image.create_empty(CELL.x, CELL.y, false, Image.FORMAT_RGBA8)
	for y in CELL.y:
		for x in CELL.x:
			var p := Vector2i(x, y)
			var color := source.get_pixelv(p)
			if color.a == 0.0:
				continue
			var flags := mask.get_pixelv(p) if mask != null else Color(0, 0, 0, 0)
			if flags.a == 0.0:
				flags = Color(0, 0, 0, 0)
			var is_edge := false
			if mask == null:
				for side in SIDES:
					var neighbor: Vector2i = p + side
					if not Rect2i(Vector2i.ZERO, CELL).has_point(neighbor) or source.get_pixelv(neighbor).a == 0.0:
						is_edge = true
						break
			if flags.g > 0.5:
				face.set_pixelv(p, color)
				body.set_pixelv(p, HELMET_FILL)
			elif flags.r > 0.5 or is_edge:
				body.set_pixelv(p, Color.TRANSPARENT)
	var body_rect := body.get_used_rect()
	if not body_rect.has_area():
		return {}
	var endpoints := Vector2i(
		_row_anchor(body, body_rect.position.y),
		_row_anchor(body, body_rect.end.y - 1)
	)
	var face_rect := face.get_used_rect()
	return {
		"body": ImageTexture.create_from_image(body),
		"rect": body_rect,
		"face": ImageTexture.create_from_image(face.get_region(face_rect)) if face_rect.has_area() else null,
		"face_rect": face_rect,
		"endpoints": endpoints,
	}

static func _row_anchor(body: Image, y: int) -> int:
	for distance in range(32):
		for x in [31 - distance, 32 + distance]:
			if body.get_pixel(x, y).a > 0.0:
				return x
	return 32
