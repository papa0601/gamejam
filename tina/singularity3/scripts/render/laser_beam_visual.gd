extends Node2D

enum Mode { PULL, PUSH }
enum Phase { START, LOOP, END }

const SHADER := preload("res://shaders/laser_beam.gdshader")
const ASSET_ROOT := "res://assets/vfx/pixel_beam"
const SHEETS := ["start", "loop", "end"]
const COUNTS := [7, 32, 10]
const FPS := 24.0

var distance_px := 0
var _phase := Phase.START
var _slot := 0
var _clock := 0.0
var _mode := Mode.PULL
var _follow_animation := false
var _waiting_for_first_draw := false
var _release_pending := false
var _material := ShaderMaterial.new()
var _atlases: Array[Texture2D] = []
var _images: Array[Image] = []
var _palettes: Array[PackedVector3Array] = []
var _seams := {}

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_material.shader = SHADER
	material = _material
	hide()

## Optional assets use Godot's resource remaps in editor runs and exported packs.
func load_local_assets() -> bool:
	if _atlases.size() == SHEETS.size():
		return true
	var palette_path := ASSET_ROOT.path_join("laser_beam.palette.json")
	if not FileAccess.file_exists(palette_path):
		return false
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(palette_path))
	if not data is Dictionary or not data.get("mappings") is Array or data.mappings.size() != 9:
		return false
	var original := PackedVector3Array()
	var pulls := PackedVector3Array()
	var pushes := PackedVector3Array()
	for mapping: Variant in data.mappings:
		if not mapping is Dictionary:
			return false
		for key in ["source", "pull", "push"]:
			if not mapping.get(key) is String or not Color.html_is_valid(mapping[key]):
				return false
		var rgb := Color.html(mapping.source)
		var pull := Color.html(mapping.pull)
		var push := Color.html(mapping.push)
		original.append(Vector3(rgb.r8, rgb.g8, rgb.b8))
		pulls.append(Vector3(pull.r, pull.g, pull.b))
		pushes.append(Vector3(push.r, push.g, push.b))
	var atlases: Array[Texture2D] = []
	var images: Array[Image] = []
	for index in SHEETS.size():
		var file := ASSET_ROOT.path_join("laser_beam_%s_96x96.png" % SHEETS[index])
		var texture := ResourceLoader.load(file, "Texture2D") as Texture2D if ResourceLoader.exists(file, "Texture2D") else null
		var image := texture.get_image() if texture != null else null
		var minimum_height := ceili(float(COUNTS[index]) / 6.0) * 96
		if image == null or image.get_width() != 576 or image.get_height() < minimum_height:
			return false
		image.convert(Image.FORMAT_RGBA8)
		images.append(image)
		atlases.append(texture)
	_images = images
	_atlases = atlases
	_palettes.assign([pulls, pushes])
	_material.set_shader_parameter("original_rgb", original)
	return true

func set_endpoints(muzzle: Vector2, target: Vector2) -> void:
	global_position = muzzle.round()
	var offset := target.round() - global_position
	if offset != Vector2.ZERO:
		global_rotation = offset.angle()
	var length_px := roundi(offset.length())
	if length_px != distance_px:
		distance_px = length_px
		if visible and not _atlases.is_empty():
			_apply_frame()

func begin(mode: Mode) -> void:
	if not load_local_assets():
		return
	_follow_animation = true
	_clock = 0.0
	_release_pending = false
	# Loop 0 already contains the muzzle and a continuous core. Protect one
	# rendered frame even if begin and release occur in the same input tick.
	_waiting_for_first_draw = DisplayServer.get_name() != "headless"
	if _waiting_for_first_draw and not RenderingServer.frame_post_draw.is_connected(_on_first_draw):
		RenderingServer.frame_post_draw.connect(_on_first_draw, CONNECT_ONE_SHOT)
	_select_frame(mode, Phase.LOOP, 0)

func release() -> void:
	if visible and _phase != Phase.END:
		if _waiting_for_first_draw:
			_release_pending = true
			return
		_clock = 0.0
		_select_frame(_mode, Phase.END, 0)

func _on_first_draw() -> void:
	_waiting_for_first_draw = false
	if _release_pending:
		_release_pending = false
		release()

## Also used for paused previews and GPU tests.
func show_frame(mode: Mode, phase: Phase, slot: int) -> bool:
	if not load_local_assets():
		return false
	_follow_animation = false
	_waiting_for_first_draw = false
	_release_pending = false
	_select_frame(mode, phase, clampi(slot, 0, COUNTS[phase] - 1))
	return true

func _select_frame(mode: Mode, phase: Phase, slot: int) -> void:
	_mode = mode
	_phase = phase
	_slot = slot
	show()
	_apply_frame()

func _process(delta: float) -> void:
	if not _follow_animation or not visible or _waiting_for_first_draw:
		return
	_clock += delta * FPS
	var steps := floori(_clock)
	if steps == 0:
		return
	_clock -= steps
	var slot := _slot + steps
	if _phase == Phase.END and slot >= COUNTS[Phase.END]:
		hide()
		_follow_animation = false
	elif _phase == Phase.START and slot >= COUNTS[Phase.START]:
		_select_frame(_mode, Phase.LOOP, (slot - COUNTS[Phase.START]) % COUNTS[Phase.LOOP])
	else:
		_select_frame(_mode, _phase, slot % COUNTS[_phase])

func _apply_frame() -> void:
	var atlas := _atlases[_phase]
	var origin := Vector2i(_slot % 6, floori(_slot / 6.0)) * 96
	_material.set_shader_parameter("sheet", atlas)
	_material.set_shader_parameter("sheet_size", Vector2(atlas.get_size()))
	_material.set_shader_parameter("frame_origin", Vector2(origin))
	_material.set_shader_parameter("selected_rgb", _palettes[_mode])
	_material.set_shader_parameter("distance_px", distance_px)
	_material.set_shader_parameter("phase", int(_phase))
	_material.set_shader_parameter("frame_index", _slot)
	_material.set_shader_parameter("tail_prefix", _tail_prefix(origin))
	queue_redraw()

func _tail_prefix(origin: Vector2i) -> int:
	var remaining := maxi(0, distance_px - 28)
	var remainder := remaining % 29
	if remainder == 0:
		return 0
	var key := Vector4i(_phase, _slot, remainder, int(remaining >= 29))
	if _seams.has(key):
		return _seams[key]
	var image := _images[_phase]
	var best := 0
	var score := 10000
	for prefix in range(remainder + 1):
		var left := 26 + prefix
		var right := 56 - (remainder - prefix)
		if prefix == 0 and remaining >= 29:
			left = 55
		var cost := 0
		for y in 96:
			var a := image.get_pixel(origin.x + left, origin.y + y)
			var b := image.get_pixel(origin.x + right, origin.y + y)
			cost += 97 * int((a.a > 0.0) != (b.a > 0.0)) + int(a != b)
		if cost < score:
			best = prefix
			score = cost
	_seams[key] = best
	return best

func _draw() -> void:
	draw_rect(Rect2(-19, -48, distance_px + 39, 96), Color.WHITE)
