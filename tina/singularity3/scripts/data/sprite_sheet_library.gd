class_name SpriteSheetLibrary
extends RefCounted

## data/sprite_sheets.csv + sprite_animations.csv → SpriteFrames / AtlasTexture.
## 모든 프레임은 정수 픽셀 Rect2i로 자른다. 배율은 건드리지 않는다(원칙 3).

static func frame_region(sheet: Dictionary, frame: int) -> Rect2i:
	var columns := int(sheet.columns)
	var size := Vector2i(int(sheet.frame_width), int(sheet.frame_height))
	return Rect2i(Vector2i(frame % columns, frame / columns) * size, size)

static func frame_texture(sheet: Dictionary, frame: int) -> AtlasTexture:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(String(sheet.path)) as Texture2D
	atlas.region = Rect2(frame_region(sheet, frame))
	atlas.filter_clip = true
	return atlas

## anim_ids의 애니메이션을 담은 SpriteFrames. fps 0은 정지 프레임 목록(5fps로 넣고 코드가 직접 고른다).
static func build_sprite_frames(data: GameDataSet, anim_ids: Array[StringName]) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for anim_id in anim_ids:
		var anim: Dictionary = data.sprite_animations.get(anim_id, {})
		if anim.is_empty():
			push_error("SpriteSheetLibrary: 애니메이션 없음 %s" % anim_id)
			continue
		var sheet: Dictionary = data.sprite_sheets[StringName(anim.sheet_id)]
		frames.add_animation(anim_id)
		frames.set_animation_speed(anim_id, anim.fps if anim.fps > 0.0 else 5.0)
		frames.set_animation_loop(anim_id, anim.loop)
		for frame in anim.frames:
			frames.add_frame(anim_id, frame_texture(sheet, frame))
	return frames

## 시트의 원점(발밑·중심 등)을 Sprite2D/AnimatedSprite2D offset으로. centered=false로 쓴다.
static func origin_offset(sheet: Dictionary) -> Vector2i:
	return -Vector2i(int(sheet.origin_x), int(sheet.origin_y))
