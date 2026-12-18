extends "res://tests/support/test_case.gd"

const PixelDraw := preload("res://scripts/render/gravgun_pixel_draw.gd")
const Reticle := preload("res://scripts/gravgun/gravgun_reticle.gd")
const Overlay := preload("res://scripts/gravgun/gravgun_overlay.gd")
const ViewPolicy := preload("res://scripts/render/pixel_world_view.gd")
const SPANS := [Vector2i(240, 135), Vector2i(480, 270), Vector2i(960, 540)]

class DrawState extends Node:
	enum Mode { NONE, REPEL, ATTRACT }
	var settings := BeamSettings.new()
	var energy := settings.energy_max * 0.5
	var overheated := false
	var out_of_range_hint := false
	var mode := Mode.NONE
	var player := Node2D.new()
	var tether: OrbitPlatform
	var hovered: OrbitPlatform
	var fusion_guide: OrbitPlatform
	var field: PlatformField
	var target_center := Vector2(78, 58)
	var aim_world := Vector2(-38, 0)
	var grounded := true
	var show_reticle := true
	var beam_visual: Node2D

	func _ready() -> void:
		add_child(player)

	func world_to_buffer(world: Vector2) -> Vector2:
		return world + target_center

	func ghost_points() -> PackedVector2Array:
		return PackedVector2Array([Vector2.ZERO, Vector2(16, -9), Vector2(22, -12), Vector2(28, -13)])

	func is_beaming() -> bool:
		return is_instance_valid(tether)

	func is_player_grounded() -> bool:
		return grounded

	func muzzle_position() -> Vector2:
		return Vector2(-22, 8)

	func gauge_state() -> Dictionary:
		var palette := GravgunGaugeSpec.Palette.OVERHEAT if overheated else GravgunGaugeSpec.Palette.GROUND_IDLE
		return {"ratio": energy / settings.energy_max, "palette": palette, "color": GravgunGaugeSpec.color_for(palette),
			"warn_on": false, "flash": 0.0, "flash_hold": false}

func requires_gpu() -> bool:
	return true

func run() -> void:
	var output := SubViewport.new()
	output.size = Vector2i(960, 540)
	output.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(output)
	var world := SubViewport.new()
	world.size = SPANS[0]
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	output.add_child(world)
	var presenter := TextureRect.new()
	presenter.texture = world.get_texture()
	presenter.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	presenter.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	presenter.size = Vector2(output.size)
	output.add_child(presenter)
	var state := DrawState.new()
	world.add_child(state)
	var target := OrbitPlatform.new()
	target.orbit_r = 0.0
	state.hovered = target
	var partner := OrbitPlatform.new()
	partner.orbit_r = 30.0
	partner.orbit_theta = PI / 2.0
	state.fusion_guide = partner
	var overlay := Overlay.new()
	overlay.gun = state
	world.add_child(overlay)
	var reticle := Reticle.new()
	reticle.gun = state
	world.add_child(reticle)
	reticle.refresh()
	await _frame()
	var image := world.get_texture().get_image()
	check(_rgb(image.get_pixel(37, 58), PixelDraw.CYAN), "grounded crosshair is cyan")
	check(_rgb(image.get_pixel(41, 47), GravgunGaugeSpec.GROUND), "gauge shader lights twelve o'clock clockwise")
	check(_rgb(image.get_pixel(50, 58), GravgunGaugeSpec.GROUND), "gauge shader lights three o'clock at half energy")
	check(not _rgb(image.get_pixel(38, 69), GravgunGaugeSpec.GROUND), "gauge shader leaves the second half dim")
	check(not _rgb(image.get_pixel(29, 58), GravgunGaugeSpec.GROUND), "gauge shader leaves nine o'clock dim")
	check(_rgb(image.get_pixel(78, 44), PixelDraw.SKY), "hover lock ring is sky blue")
	check(_rgb(image.get_pixel(108, 47), PixelDraw.YELLOW), "fusion guide ring is yellow")
	check(not _rgb(image.get_pixel(106, 45), image.get_pixel(107, 45)), "hover ghost arc has a visible prediction dot")
	state.grounded = false
	reticle.refresh()
	await _frame()
	image = world.get_texture().get_image()
	check(_rgb(image.get_pixel(36, 54), PixelDraw.CORAL), "airborne bracket is coral")
	state.tether = target
	state.mode = DrawState.Mode.ATTRACT
	overlay.queue_redraw()
	await _frame()
	image = world.get_texture().get_image()
	check(_rgb(image.get_pixel(67, 62), PixelDraw.CYAN), "missing atlas uses a pixel beam")
	state.beam_visual = Node2D.new()
	state.add_child(state.beam_visual)
	overlay.queue_redraw()
	await _frame()
	image = world.get_texture().get_image()
	check(not _rgb(image.get_pixel(67, 62), PixelDraw.CYAN), "sprite beam suppresses the pixel fallback")
	for tier in SPANS.size():
		world.size = SPANS[tier]
		for mode in [DrawState.Mode.ATTRACT, DrawState.Mode.REPEL]:
			state.mode = mode
			reticle.queue_redraw()
			overlay.queue_redraw()
			await _frame()
			image = world.get_texture().get_image()
			var color := PixelDraw.CYAN if mode == DrawState.Mode.ATTRACT else PixelDraw.CORAL
			check(_rgb(image.get_pixel(36, 54), PixelDraw.AMBER), "airborne recoil bracket is amber")
			check(_rgb(image.get_pixel(78, 44), color), "latched ring uses the mode color")
			check(_rgb(image.get_pixel(106, 45), color), "latched prediction uses the mode color")
			var presented := output.get_texture().get_image()
			var factor := ViewPolicy.layout(SPANS[tier], output.size).scale as int
			check(PixelGridCheck.find_off_grid(presented, factor).is_empty(), "integer cursor grid at tier %d" % tier)
			presented.save_png(output_path("render_gravgun_tier_%d_mode_%d.png" % [tier, mode]))
	target.free()
	partner.free()
	output.queue_free()
	await tree.process_frame

func _frame() -> void:
	await tree.process_frame
	await RenderingServer.frame_post_draw

func _rgb(a: Color, b: Color) -> bool:
	return absi(a.r8 - b.r8) <= 1 and absi(a.g8 - b.g8) <= 1 and absi(a.b8 - b.b8) <= 1
