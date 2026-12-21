extends Node2D

const Layers := preload("res://scripts/render/astronaut_layers.gd")
const Colors := preload("res://scripts/render/shelter_colors.gd")
const Trajectory := preload("res://scripts/render/penrose_trajectory_visual.gd")
const WARP := preload("res://shaders/astronaut_warp.gdshader")
const COPY := preload("res://shaders/astronaut_source.gdshader")
const GUN_IDLE := preload("res://assets/imported/papa0601/gravity_body.png")
const GUN_ACTIVE := preload("res://assets/imported/papa0601/gravity_body_active.png")
const GUN_GRIP := Vector2(4, 13)
const GUN_MUZZLE := Vector2(25, 8)
const BUFFER := Vector2i(64, 128)
const FOOT := Vector2i(32, 128)
const CHARGE := &"idle_charge"
const LAND := &"idle_land"
const LOW_POSE_HEIGHT := 13

@export var player: Node2D
@export var animation_source: AnimatedSprite2D

var _art := Layers.new()
var _source := Sprite2D.new()
var _buffer := SubViewport.new()
var _output := Sprite2D.new()
var _gun := Sprite2D.new()
var _material := ShaderMaterial.new()
var _last_frame: Texture2D
var _last_mask: Texture2D
var _last_flip := false
var _frame_cache := {}
var _layers := {}
var _bend := 0.0
var _height := 25
var _width := 16
var _compressed := false
var _trajectory := Trajectory.new()
## 펜로즈 발동 후 상승 잔상: 최근 몇 프레임의 64×128 버퍼를 복사해 같은 워프로 그리고, 알파·색을 계단으로 줄인다.
const GHOST_WINDOW := 0.7 ## 발동 뒤 잔상을 남기는 시간(raw 초)
const GHOST_EVERY := 0.04
const GHOST_LIFE := 0.18
const GHOST_TINTS := [Color("#fbbf24"), Color("#a78bfa")]
var _ghost_window := 0.0
var _ghost_timer := 0.0
var _ghost_count := 0
var _ghosts: Array[Dictionary] = []

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_buffer.size = BUFFER
	_buffer.transparent_bg = true
	_buffer.disable_3d = true
	_buffer.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_buffer.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_buffer)
	_source.centered = false
	var copy_material := ShaderMaterial.new()
	copy_material.shader = COPY
	_source.material = copy_material
	_buffer.add_child(_source)
	_output.texture = _buffer.get_texture()
	_output.centered = false
	_output.position = -Vector2(FOOT)
	_material.shader = WARP
	_material.set_shader_parameter("body_buffer", _output.texture)
	_output.material = _material
	_output.hide()
	add_child(_output)
	_gun.name = "MountedGun"
	_gun.texture = GUN_IDLE
	_gun.centered = false
	_gun.hide()
	add_child(_gun)
	add_child(_trajectory)
	set_clearance(true)
	set_dimensions(16.0, 25.0, 1.0, 0.0)
	# The afterimage needs GPU readback from the viewport texture.
	if DisplayServer.get_name() != "headless":
		EventBus.penrose_leap_fired.connect(_on_penrose_leap)

func _exit_tree() -> void:
	if EventBus.penrose_leap_fired.is_connected(_on_penrose_leap):
		EventBus.penrose_leap_fired.disconnect(_on_penrose_leap)

func _on_penrose_leap(_kind: StringName, _power: float, _origin: Vector2) -> void:
	_ghost_window = GHOST_WINDOW
	_ghost_timer = 0.0

## raw delta(_process, time_scale 1 고정)로 구동. 스케일 변형 없이 위치만 남긴다.
func _update_ghosts(raw: float) -> void:
	if _ghost_window > 0.0 and is_instance_valid(player) and player.has_method("grounded_platform") and player.grounded_platform() != null:
		_ghost_window = 0.0
	if _ghost_window > 0.0:
		_ghost_window -= raw
		_ghost_timer -= raw
		if _ghost_timer <= 0.0 and _output.visible:
			_ghost_timer = GHOST_EVERY
			_spawn_ghost()
	for i in range(_ghosts.size() - 1, -1, -1):
		var ghost: Dictionary = _ghosts[i]
		ghost.life -= raw
		if ghost.life <= 0.0:
			(ghost.sprite as Node).queue_free()
			_ghosts.remove_at(i)
			continue
		var level := ceilf(ghost.life / GHOST_LIFE * 3.0) / 3.0 # 3단 계단 감쇠
		(ghost.material as ShaderMaterial).set_shader_parameter("ghost_alpha", 0.55 * level)

func _spawn_ghost() -> void:
	var image := _buffer.get_texture().get_image()
	if image == null or image.is_empty():
		return
	var texture := ImageTexture.create_from_image(image)
	var ghost_material := _material.duplicate() as ShaderMaterial
	ghost_material.set_shader_parameter("body_buffer", texture)
	ghost_material.set_shader_parameter("ghost_tint", GHOST_TINTS[_ghost_count % GHOST_TINTS.size()])
	ghost_material.set_shader_parameter("ghost_mix", 0.6)
	ghost_material.set_shader_parameter("ghost_alpha", 0.55)
	_ghost_count += 1
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.centered = false
	sprite.texture_filter = TEXTURE_FILTER_NEAREST
	sprite.material = ghost_material
	sprite.top_level = true
	sprite.z_index = -1
	add_child(sprite)
	sprite.global_transform = _output.global_transform
	sprite.global_position = sprite.global_position.round()
	_ghosts.append({"sprite": sprite, "material": ghost_material, "life": GHOST_LIFE})

func _process(delta: float) -> void:
	_update_ghosts(delta)
	_trajectory.follow(player)
	# Keep the foot edge parallel to the supporting surface when walking
	# away from the platform center. The player origin is the contact point.
	var platform: Node2D
	if is_instance_valid(player) and player.has_method("grounded_platform"):
		platform = player.grounded_platform()
	rotation = angle_difference(player.global_rotation, platform.global_rotation) if is_instance_valid(platform) else 0.0
	if is_instance_valid(player):
		var width: Variant = player.get("body_width")
		var height: Variant = player.get("body_height")
		var stretch: Variant = player.get("stretch")
		var compressed: Variant = player.get("compressed")
		if width != null and height != null:
			set_dimensions(float(width), float(height), float(stretch if stretch != null else 1.0), _bend, compressed == true)
	if not is_instance_valid(animation_source) or animation_source.sprite_frames == null:
		return
	var animation := animation_source.animation
	var slot := animation_source.frame
	var frames := animation_source.sprite_frames
	if not frames.has_animation(animation) or slot >= frames.get_frame_count(animation):
		return
	var texture := frames.get_frame_texture(animation, slot)
	var source := Layers.source_frame(texture, animation, slot)
	var pose := _compression_pose(animation, source[0], slot)
	if not pose.is_empty() and pose != source:
		if set_clip_frame(pose[0], pose[1], animation_source.flip_h):
			return
	set_frame(texture, _art.mask_for(source[0], source[1]), animation_source.flip_h)

func _compression_pose(animation: StringName, clip: StringName, slot: int) -> Array:
	# Landing keeps its actual animation timing. At minimum clearance the impact
	# cell fits until there is room to show a recovery cell.
	if animation == &"astronaut_landing" or clip == LAND:
		return [LAND, 0 if _height <= LOW_POSE_HEIGHT else mini(slot, 2)]
	if animation == &"astronaut_charging" or clip == CHARGE or _compressed or _height <= LOW_POSE_HEIGHT:
		if _height <= LOW_POSE_HEIGHT:
			return [CHARGE, 2]
		return [CHARGE, 1 if _height <= 17 else 0]
	return []

func set_clip_frame(clip: StringName, frame: int, flip := false) -> bool:
	var texture := _art.sheet_frame(clip, frame)
	var mask := _art.mask_for(clip, frame)
	if texture == null or mask == null:
		return false
	set_frame(texture, mask, flip)
	return true

func set_frame(frame: Texture2D, mask: Texture2D = null, flip := false) -> void:
	if frame == _last_frame and mask == _last_mask and flip == _last_flip:
		return
	_last_frame = frame
	_last_mask = mask
	_last_flip = flip
	_layers = {}
	if frame != null:
		var key := [frame, mask, flip]
		if not _frame_cache.has(key):
			var image := Layers.frame_image(frame)
			var mask_image := Layers.frame_image(mask) if mask != null else null
			if flip and image != null:
				image.flip_x()
				if mask_image != null:
					mask_image.flip_x()
			_frame_cache[key] = Layers.split(image, mask_image)
		_layers = _frame_cache[key]
	_output.visible = not _layers.is_empty()
	if _layers.is_empty():
		return
	_source.texture = _layers.body
	# Keep the original 64x64 frame at pixel (0,0) inside the 64x128 buffer.
	var rect: Rect2i = _layers.rect
	_material.set_shader_parameter("source_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	_material.set_shader_parameter("endpoints", Vector2(_layers.endpoints))
	_material.set_shader_parameter("visor", _layers.face)
	_update_face()

func set_dimensions(width: float, height: float, stretch: float, bend: float, compressed := false) -> void:
	_width = clampi(roundi(width), 6, 60)
	# Match the physics tolerance at each integer clearance boundary.
	_height = clampi(PlayerBody.visible_height_of(height), 3, BUFFER.y)
	_compressed = compressed
	_bend = clampf(bend, -28.0 + _width * 0.5, 28.0 - _width * 0.5) if _width <= 56 else 0.0
	_material.set_shader_parameter("body_width", float(_width))
	_material.set_shader_parameter("body_height", float(_height - 2))
	_material.set_shader_parameter("u_stretch", stretch)
	_material.set_shader_parameter("u_bend", _bend)
	_material.set_shader_parameter("tension", 1.0 if compressed else clampf(stretch - 1.0, 0.0, 1.0))
	_update_face()

func set_clearance(can_enter: bool) -> void:
	_material.set_shader_parameter("outline_color", Colors.clearance_color(can_enter))

## The grip follows the same feet-relative width, height and bend as the suit.
func aim_gun(target: Vector2, equipped: bool, firing: bool) -> Vector2:
	_gun.visible = equipped and _output.visible
	_gun.texture = GUN_ACTIVE if firing else GUN_IDLE
	var local_aim := to_local(target)
	var hand_row := 0.46
	var side := -1.0 if local_aim.x < 0.0 else 1.0
	_gun.position = Vector2(roundf(_bend * hand_row * hand_row + side * _width * 0.25), -roundf(_height * hand_row))
	var direction := local_aim - _gun.position
	var angle := direction.angle()
	_gun.flip_v = cos(angle) < 0.0
	var grip := GUN_GRIP
	var muzzle := GUN_MUZZLE
	if _gun.flip_v:
		grip.y = GUN_IDLE.get_height() - grip.y
		muzzle.y = GUN_IDLE.get_height() - muzzle.y
	_gun.offset = -grip
	_gun.rotation = angle - asin(clampf((muzzle.y - grip.y) / maxf(direction.length(), 1.0), -1.0, 1.0))
	return _gun.to_global(muzzle - grip).round()

func _update_face() -> void:
	if _layers.is_empty():
		return
	var face: Rect2i = _layers.face_rect
	var body: Rect2i = _layers.rect
	var scale_factor := clampf(float(_height - 4) / maxf(face.size.y + 1, 1), 0.8, 1.0)
	var height := ceili(face.size.y * scale_factor)
	var offset_y := clampi(face.position.y - body.position.y, 0, maxi(0, _height - 2 - height))
	var row := 1.0 - float(offset_y) / maxf(_height - 3, 1.0)
	var x := FOOT.x + roundi(_bend * row * row + (face.position.x - Layers.FOOT.x) * scale_factor)
	var y := FOOT.y - _height + 1 + offset_y
	_material.set_shader_parameter("face_size", Vector2(face.size) if height <= _height - 2 else Vector2.ZERO)
	_material.set_shader_parameter("face_scale", scale_factor)
	_material.set_shader_parameter("face_origin", Vector2(x, y))
	var head_source := clampi(face.end.y + 1 - body.position.y, 0, body.size.y - 1)
	var head_output := mini(_height - 3, offset_y + height + 1)
	var head := Vector3(head_source, head_output, face.size.x * scale_factor + 2.0) if face.has_area() and head_output > 1 else Vector3.ZERO
	_material.set_shader_parameter("head", head)
