extends Node2D

const Visual := preload("res://scenes/render/astronaut_visual.tscn")
const Beam := preload("res://scenes/render/laser_beam_visual.tscn")
const Space := preload("res://scenes/render/space_background.tscn")
const Gate := preload("res://scripts/render/shelter_gate_visual.gd")
const ViewPolicy := preload("res://scripts/render/pixel_world_view.gd")

var world := SubViewport.new()
var camera := Camera2D.new()
var presenter := TextureRect.new()
var background: CanvasLayer
var astronauts: Array[Node2D] = []
var beams: Array[Node2D] = []
var art_loaded := false
var beam_loaded := false
var angle_deg := 0
var span := Vector2i(240, 135)

func _ready() -> void:
	world.disable_3d = true
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	world.snap_2d_transforms_to_pixel = true
	world.snap_2d_vertices_to_pixel = true
	add_child(world)
	background = Space.instantiate()
	world.add_child(background)
	camera.ignore_rotation = false
	world.add_child(camera)
	camera.make_current()
	art_loaded = true
	for i in 3:
		var visual := Visual.instantiate()
		visual.position = Vector2(-61 + i * 58, 13)
		world.add_child(visual)
		var clip := &"idle_charge" if i == 2 else &"idle_breath"
		art_loaded = visual.set_clip_frame(clip, 2 if i == 2 else 0) and art_loaded
		var allowed := i != 1
		visual.set_clearance(allowed)
		var widths := [16, 4, 22]
		var heights := [25, 63, 13]
		visual.set_dimensions(widths[i], heights[i], 2.4 if i == 1 else 1.0, 12.0 if i == 1 else 0.0, i == 2)
		astronauts.append(visual)
		var gate := Gate.new()
		gate.preview_enabled = true
		gate.position = visual.position
		gate.clearance = 28
		gate.opening_width = 32
		gate.set_clearance(allowed, i == 2)
		world.add_child(gate)
	for i in 2:
		var beam := Beam.instantiate()
		world.add_child(beam)
		beam.set_endpoints(Vector2(-96 + 103 * i, 39), Vector2(-19 + 103 * i, 39))
		beam_loaded = beam.show_frame(i, 1, 0)
		beams.append(beam)
	presenter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	presenter.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	presenter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	presenter.texture = world.get_texture()
	add_child(presenter)
	get_viewport().size_changed.connect(_layout)
	if get_viewport() is Window:
		var window := get_window()
		window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		window.title = "Horizon Leap - Render Preview | 1/2/3 zoom | R rotate"
	configure(span, angle_deg)

func configure(world_span: Vector2i, degrees: int) -> void:
	span = world_span
	angle_deg = degrees
	camera.rotation = deg_to_rad(degrees)
	camera.force_update_scroll()
	background.set_flight_state(camera.rotation, Vector2(180, 50))
	_layout()

func _layout() -> void:
	var layout := ViewPolicy.layout(span, Vector2i(get_viewport_rect().size))
	world.size = layout.world_size
	presenter.position = Vector2(layout.rect.position)
	presenter.size = Vector2(layout.rect.size)

func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match event.keycode:
		KEY_1: configure(Vector2i(240, 135), angle_deg)
		KEY_2: configure(Vector2i(480, 270), angle_deg)
		KEY_3: configure(Vector2i(960, 540), angle_deg)
		KEY_R:
			var angles := [0, 45, 90, 180]
			configure(span, angles[(angles.find(angle_deg) + 1) % angles.size()])
