extends "res://tests/support/test_case.gd"

const Preview := preload("res://scenes/render/render_preview.tscn")
const ViewPolicy := preload("res://scripts/render/pixel_world_view.gd")
const Colors := preload("res://scripts/render/shelter_colors.gd")
const Visual := preload("res://scenes/render/astronaut_visual.tscn")
const Layers := preload("res://scripts/render/astronaut_layers.gd")
const Player := preload("res://scenes/player/player.tscn")
const Main := preload("res://scenes/main.tscn")
const Space := preload("res://scenes/render/space_background.tscn")
const Gate := preload("res://scripts/render/shelter_gate_visual.gd")
const Trajectory := preload("res://scripts/render/penrose_trajectory_visual.gd")
const Beam := preload("res://scripts/render/laser_beam_visual.gd")
const CLIP_HEIGHTS := {
	&"idle_breath": [25, 25, 25, 25, 25, 25, 24, 24, 24, 24, 24, 24],
	&"idle_walk": [25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 25, 25],
	&"idle_jump": [25, 23, 22, 25, 25, 25, 25, 22],
	&"idle_charge": [21, 17, 13],
	&"idle_land": [13, 16, 21],
}
const BEAM_LENGTHS := [0, 1, 7, 27, 28, 29, 56, 57, 58]
const ANGLES := [0, 45, 90, 180]
const SPANS := [Vector2i(240, 135), Vector2i(480, 270), Vector2i(960, 540)]

func requires_gpu() -> bool:
	return true

func run() -> void:
	var policy := ViewPolicy.new()
	check_eq(policy.requested_size(1349, false), SPANS[0], "lower tier")
	check_eq(policy.requested_size(1409, true), SPANS[1], "near tactical")
	check_eq(policy.requested_size(1410, false), SPANS[1], "far crossing")
	check_eq(policy.requested_size(1291, true), SPANS[2], "far tactical")
	check_eq(policy.requested_size(1290, false), SPANS[0], "near crossing")
	policy.configure_zoom_thresholds(843.75, 37.5)
	check_eq(policy.requested_size(844.0, false), SPANS[1], "configured far boundary in runtime pixels")
	check_eq(policy.requested_size(806.26, false), SPANS[1], "configured near crossing has hysteresis")
	check_eq(policy.requested_size(806.25, true), SPANS[1], "configured near crossing with tactical zoom")
	check_eq(policy.requested_size(881.24, false), SPANS[0], "configured far crossing has hysteresis")
	check_eq(policy.requested_size(881.25, false), SPANS[1], "configured far crossing in runtime pixels")
	check_eq(ViewPolicy.layout(SPANS[2], Vector2i(800, 450)).world_size, Vector2i(800, 450), "small output crops tactical span")
	check_eq(ViewPolicy.layout(SPANS[1], Vector2i(2560, 1440)).rect, Rect2i(80, 45, 2400, 1350), "fractional scale letterboxes")
	var output := SubViewport.new()
	output.size = Vector2i(960, 540)
	output.disable_3d = true
	output.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	output.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(output)
	var preview := Preview.instantiate()
	output.add_child(preview)
	check(preview.art_loaded, "registered astronaut sheets and mask index")
	var expects_beam := FileAccess.file_exists(Beam.ASSET_ROOT.path_join("laser_beam.palette.json"))
	for phase in Beam.SHEETS:
		var path := Beam.ASSET_ROOT.path_join("laser_beam_%s_96x96.png" % phase)
		expects_beam = expects_beam and ResourceLoader.exists(path, "Texture2D")
	check_eq(preview.beam_loaded, expects_beam, "local beam availability")
	await _draw_frame()
	if preview.art_loaded:
		for i in 3:
			var key := "idle_charge/2" if i == 2 else "idle_breath/0"
			await _check_astronaut(preview.astronauts[i], [25, 63, 13][i], i == 1, key, true)
		preview.astronauts[0].set_dimensions(16.0, 48.01, 1.5, 0.0)
		await _check_astronaut(preview.astronauts[0], 49, false, "idle_breath/0", true)
		preview.astronauts[0].set_dimensions(16.0, 48.00005, 1.5, 0.0)
		await _check_astronaut(preview.astronauts[0], 48, false, "idle_breath/0")
		preview.astronauts[0].set_dimensions(16.0, 25.0, 1.0, 0.0)
	await _check_all_frames(output)
	await _check_player_transitions(output)
	var stars: Node2D = preview.background.get_child(1)
	var same_seed: Node2D = stars.get_script().new()
	preview.background.add_child(same_seed)
	check_eq(same_seed.stars, stars.stars, "seed reproduces the star field")
	same_seed.queue_free()
	preview.background.set_flight_state(PI, Vector2.ZERO)
	await _draw_frame()
	var dark: Color = preview.world.get_texture().get_image().get_pixel(1, 1)
	preview.background.set_flight_state(0.0, Vector2.ZERO)
	await _draw_frame()
	var light: Color = preview.world.get_texture().get_image().get_pixel(1, 1)
	check(dark.get_luminance() < light.get_luminance(), "L3 background darkens")
	if expects_beam and preview.beam_loaded:
		await _check_beams(preview)
		await _check_beam_taps(preview)
	else:
		for beam in preview.beams:
			beam.begin(Beam.Mode.PULL)
			check(not beam.visible, "missing assets keep beam hidden")
	for i in SPANS.size():
		for degrees in ANGLES:
			preview.configure(SPANS[i], degrees)
			await _draw_frame()
			var image := output.get_texture().get_image()
			var world_image: Image = preview.world.get_texture().get_image()
			var scale_factor := 4 >> i
			var name := "render_tier_%d_angle_%03d.png" % [i, degrees]
			image.save_png(output_path(name))
			check(PixelGridCheck.find_off_grid(image, scale_factor).is_empty(), "%s integer pixel blocks" % name)
			image.resize(SPANS[i].x, SPANS[i].y, Image.INTERPOLATE_NEAREST)
			check(image.get_data() == world_image.get_data(), "%s exact nearest presentation" % name)
			check(_find_rgb(image, Rect2i(Vector2i.ZERO, image.get_size()), Colors.CYAN), "%s has cyan gate/outline" % name)
	output.queue_free()
	await _check_world_rendering()
	await _check_starting_clearance()

func _check_beams(preview: Node2D) -> void:
	for mode in 2:
		var beam: Node2D = preview.beams[mode]
		preview.beams[1 - mode].hide()
		for distance in BEAM_LENGTHS:
			beam.set_endpoints(Vector2(-31, 39), Vector2(-31 + distance, 39))
			check(beam.show_frame(mode, 1, 0), "beam loads")
			await _draw_frame()
			var image: Image = preview.world.get_texture().get_image()
			var expected := Color("#AC78F6") if mode == 0 else Color("#91CA35")
			if distance > 0:
				var open_columns := 0
				for x in range(89, 89 + distance):
					var has_beam := false
					for y in range(102, 112):
						var pixel := image.get_pixel(x, y)
						if (pixel.r > 0.24 and pixel.b > pixel.g * 1.15 and mode == 0) or (pixel.g > 0.30 and pixel.g > pixel.b * 1.2 and mode == 1):
							has_beam = true
					open_columns += int(not has_beam)
				check_eq(open_columns, 0, "no beam gap across D=%d, mode=%d" % [distance, mode])
			if distance >= 28:
				check(_find_rgb(image, Rect2i(120 - 31, 67 + 35, distance, 8), expected), "beam length %d mode %d main color" % [distance, mode])
			if distance == 57 and preview.beam_loaded:
				await _check_beam_alpha(beam)
		beam.set_endpoints(Vector2(-96 + 103 * mode, 39), Vector2(-19 + 103 * mode, 39))
	for mode in 2:
		preview.beams[mode].show_frame(mode, 1, 0)

func _check_beam_taps(preview: Node2D) -> void:
	for mode in 2:
		preview.beams[1 - mode].hide()
		var beam: Node2D = preview.beams[mode]
		beam.set_process(false)
		beam.set_endpoints(Vector2(-31, 39), Vector2(26, 39))
		var color := Color("#AC78F6") if mode == 0 else Color("#91CA35")
		for instant in [false, true]:
			beam.begin(mode)
			if instant:
				beam.release()
			await _draw_frame()
			var image: Image = preview.world.get_texture().get_image()
			check(_find_rgb(image, Rect2i(79, 100, 19, 15), color), "first draw has muzzle, mode %d" % mode)
			check(_find_rgb(image, Rect2i(100, 102, 34, 10), color), "first draw has body, mode %d" % mode)
			if not instant:
				beam.release()
			await _draw_frame()
			check_eq(beam._phase, Beam.Phase.END, "release switches to afterglow")
			image = preview.world.get_texture().get_image()
			check(_find_rgb(image, Rect2i(79, 100, 80, 15), color), "afterglow is visible after tap")
			if instant:
				image.save_png(output_path("render_beam_tap_end_%d.png" % mode))
			beam._process(0.5)
			check(not beam.visible, "afterglow expires")
		beam.begin(mode)
		await _draw_frame()
		beam._process(70.0 / Beam.FPS)
		await _draw_frame()
		check_eq(beam._phase, Beam.Phase.LOOP, "long hold stays in loop")
		check_eq(beam._slot, 6, "long hold wraps animation")
		check(_find_rgb(preview.world.get_texture().get_image(), Rect2i(100, 100, 34, 12), color), "long hold beam is visible")
		beam.release()
		beam._process(0.5)
		beam.set_process(true)
		beam.set_endpoints(Vector2(-96 + 103 * mode, 39), Vector2(-19 + 103 * mode, 39))
	for mode in 2:
		preview.beams[mode].show_frame(mode, 1, 0)

func _check_starting_clearance() -> void:
	var main := Main.instantiate()
	tree.root.add_child(main)
	var player := main.get_node_or_null("%Player") as PlayerBody
	var field := main.platform_field as PlatformField
	check(player != null and field != null, "real startup initializes player and platform field")
	if player == null or field == null:
		main.queue_free()
		await tree.process_frame
		return
	player.set_physics_process(false)
	field.set_physics_process(false)
	await RenderingServer.frame_post_draw
	var visual := player.get_node("AstronautVisual") as Node2D
	var world := main.get_node("%WorldViewport") as SubViewport
	var clearance: float = player.data.platform_types[&"shelter"].shelter_clearance
	var shelter := field.nearest_shelter(player.position, PhysicsDefaults.SHELTER_PROBE_RANGE)
	if shelter != null:
		clearance = shelter.shelter_clearance
	var allowed := player.visible_height() <= clearance
	check_eq(visual._height, player.visible_height(), "startup visible height agrees with physics")
	check_eq(main.can_enter_shelter, allowed, "bootstrap startup clearance agrees with physics")
	check(not allowed, "start height exceeds current shelter clearance")
	var image := world.get_texture().get_image()
	image.save_png(output_path("render_main_start_clearance.png"))
	visual.hide()
	await _draw_frame()
	var without := world.get_texture().get_image()
	var foot := Vector2i((world.get_canvas_transform() * player.global_position).round())
	var roi := Rect2i(foot - Vector2i(30, 80), Vector2i(61, 84)).intersection(Rect2i(Vector2i.ZERO, image.get_size()))
	var outline_pixels := 0
	for y in range(roi.position.y, roi.end.y):
		for x in range(roi.position.x, roi.end.x):
			if _rgb_near(image.get_pixel(x, y), Colors.clearance_color(allowed)) and not _rgb_near(image.get_pixel(x, y), without.get_pixel(x, y)):
				outline_pixels += 1
	check(outline_pixels > 0, "physics-selected outline appears on the real startup frame")
	print("render start: r=", player.r, " base=", Vector2(player.data.jump.player_base_width, player.data.jump.player_base_height),
		" world_scale=", WorldScale.px_per_unit, " stretch=", player.stretch, " height=", player.visible_height(),
		" clearance=", clearance, " allowed=", allowed, " outline_pixels=", outline_pixels)
	main.queue_free()
	await tree.process_frame

func _check_world_rendering() -> void:
	var output := SubViewport.new()
	output.size = Vector2i(256, 192)
	output.transparent_bg = true
	output.disable_3d = true
	output.snap_2d_transforms_to_pixel = true
	output.snap_2d_vertices_to_pixel = true
	output.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(output)
	var player_node := Player.instantiate()
	if not player_node is PlayerBody:
		player_node.set_script(preload("res://scripts/physics/player_body.gd"))
	var player := player_node as PlayerBody
	player.auto_input = false
	output.add_child(player)
	var field := PlatformField.new()
	field.populate_on_ready = false
	field.setup(GameData.data, output, output)
	output.add_child(field)
	field.set_physics_process(false)
	player.field = field
	var camera := Camera2D.new()
	camera.ignore_rotation = false
	output.add_child(camera)
	camera.make_current()
	for degrees in [0, 35, 90]:
		var angle := deg_to_rad(degrees)
		var platform := field.spawn_platform(&"anchor", field.data.gravity.r_start, angle)
		player.place_at_polar(GameData.data.gravity.r_start + 0.1, angle)
		player.velocity = -platform.radial_unit() * 30.0
		player.simulate(1.0 / 60.0, {})
		check_eq(player.grounded_platform(), platform, "player lands on real anchor at %d degrees" % degrees)
		if player.grounded_platform() == platform:
			await _check_contact(output, camera, player, platform, degrees, 0.0)
			player.local_offset = 25.0
			player.simulate(1.0 / 60.0, {"move": 1.0})
			await _check_contact(output, camera, player, platform, degrees, deg_to_rad(4.0))
		platform.shatter()
		await tree.process_frame
	await _check_gate(output, camera, field)
	await _check_trajectory(output, camera, player)
	output.queue_free()
	await tree.process_frame

func _check_contact(output: SubViewport, camera: Camera2D, player: PlayerBody, platform: OrbitPlatform, degrees: int, lag: float) -> void:
	camera.position = player.global_position
	camera.rotation = platform.global_rotation - lag
	camera.force_update_scroll()
	await _draw_frame()
	await _draw_frame()
	var composite := output.get_texture().get_image()
	var contact := output.get_canvas_transform() * player.global_position
	check(absf(platform.to_local(player.global_position).y) < 0.001, "physical foot is on the platform surface")
	player.hide()
	await _draw_frame()
	var surface := output.get_texture().get_image()
	player.show()
	var min_gap := 128
	for x in range(roundi(contact.x) - 15, roundi(contact.x) + 16):
		var last_foot := -1
		var first_surface := -1
		for y in range(roundi(contact.y) - 12, roundi(contact.y) + 8):
			if surface.get_pixel(x, y).a8 > 0 and first_surface < 0:
				first_surface = y
			if composite.get_pixel(x, y).to_rgba32() != surface.get_pixel(x, y).to_rgba32():
				last_foot = y
		if last_foot >= 0 and first_surface >= 0:
			min_gap = mini(min_gap, first_surface - last_foot - 1)
	var tolerance := 0 if is_zero_approx(lag) else 1
	check(absi(min_gap) <= tolerance, "GPU foot to platform: %dpx blank (angle %d, lag %s)" % [min_gap, degrees, rad_to_deg(lag)])
	if degrees == 35 and is_zero_approx(lag):
		composite.save_png(output_path("render_contact_anchor.png"))

func _check_gate(output: SubViewport, camera: Camera2D, field: PlatformField) -> void:
	var platform := field.spawn_platform(&"shelter", field.data.gravity.r_start, deg_to_rad(35.0))
	camera.position = platform.global_position
	camera.rotation = platform.global_rotation
	camera.force_update_scroll()
	var art := platform.get_node("ShelterArt") as ShelterAssembly
	var gameplay_gate := platform.get_node_or_null("ShelterGate") as Node2D
	check(gameplay_gate == null, "gameplay instantiates ShelterAssembly only")
	if gameplay_gate == null:
		gameplay_gate = Gate.new()
		gameplay_gate.configure_opening(platform.shelter_clearance, platform.surface_width)
		platform.add_child(gameplay_gate)
	check(art.is_ready_to_draw(), "gameplay shelter assembly tile resource is ready")
	await _draw_frame()
	var tiled := output.get_texture().get_image()
	tiled.save_png(output_path("render_shelter_tiles.png"))
	gameplay_gate.hide()
	await _draw_frame()
	check(output.get_texture().get_image().get_data() == tiled.get_data(), "gameplay shelter pixels come from tiles without an overlapping procedural gate")
	art.hide()
	await _draw_frame()
	var without_tiles := output.get_texture().get_image()
	gameplay_gate.show()
	await _draw_frame()
	check(output.get_texture().get_image().get_data() == without_tiles.get_data(), "gameplay never substitutes the procedural gate when tiles are absent")

	var gate := Gate.new()
	gate.preview_enabled = true
	gate.configure_opening(platform.shelter_clearance, platform.surface_width)
	output.add_child(gate)
	gate.global_transform = platform.global_transform
	var contact := Vector2i((output.get_canvas_transform() * platform.global_position).round())
	var roof := contact + Vector2i(0, -gate.clearance - 1)
	var post := contact + Vector2i(-floori(gate.opening_width / 2.0) - 1, -1)
	await _draw_frame()
	var image := output.get_texture().get_image()
	check(_rgb_near(image.get_pixelv(roof), Colors.CYAN), "rigid gate roof aligns to local clearance")
	check(_rgb_near(image.get_pixelv(post), Colors.CYAN), "rigid gate post reaches the local surface")
	gate.set_clearance(false, true)
	await _draw_frame()
	image = output.get_texture().get_image()
	var a := image.get_pixelv(roof)
	var b := image.get_pixelv(roof + Vector2i.RIGHT)
	var dark := Colors.CORAL.darkened(0.32)
	check((_rgb_near(a, Colors.CORAL) and _rgb_near(b, dark)) or (_rgb_near(b, Colors.CORAL) and _rgb_near(a, dark)), "blocked rigid gate uses coral checker")
	image.save_png(output_path("render_shelter_gate.png"))
	gate.queue_free()
	platform.shatter()
	await tree.process_frame

func _check_trajectory(output: SubViewport, camera: Camera2D, player: PlayerBody) -> void:
	var background := Space.instantiate()
	output.add_child(background)
	background.set_flight_state(0.0, Vector2(1000.0, 0.0))
	camera.position = Vector2.ZERO
	camera.rotation = 0.0
	camera.force_update_scroll()
	player.penrose_heat = 1.0
	var gap := player.penrose.dot_gap
	var path_start := Vector2(-80.0, -30.0)
	player.preview_points = PackedVector2Array([path_start, path_start, path_start + Vector2(160.0, 0.0)])
	await _draw_frame()
	await _draw_frame()
	var image := output.get_texture().get_image()
	var dot := Vector2i((output.get_canvas_transform() * (path_start + Vector2(gap, 0.0)).round()).round())
	check(_rgb_near(image.get_pixelv(dot), Trajectory.HOT), "hot dot center stays readable over fast star trails")
	check(_rgb_near(image.get_pixelv(dot + Vector2i(1, 0)), Trajectory.BORDER), "trajectory dot has one pixel of contrast border")
	var legacy := player.get_node_or_null("PenrosePreview") as Node2D
	check(legacy == null or not legacy.visible, "there is only one trajectory renderer")
	image.save_png(output_path("render_penrose_stars.png"))
	player.penrose_heat = 0.0
	await _draw_frame()
	image = output.get_texture().get_image()
	check(_rgb_near(image.get_pixelv(dot), Trajectory.COLD), "cold trajectory uses the warm tint")
	player.preview_points = PackedVector2Array()
	await _draw_frame()
	image = output.get_texture().get_image()
	check(not _rgb_near(image.get_pixelv(dot), Trajectory.COLD), "cleared trajectory disappears")

func _draw_frame() -> void:
	await tree.process_frame
	await RenderingServer.frame_post_draw

func _find_rgb(image: Image, region: Rect2i, color: Color) -> bool:
	for y in range(region.position.y, region.end.y):
		for x in range(region.position.x, region.end.x):
			var p := image.get_pixel(x, y)
			if p.r8 == color.r8 and p.g8 == color.g8 and p.b8 == color.b8:
				return true
	return false

func _reference_image(key: String, folder: String) -> Image:
	var parts := key.split("/")
	var directory := ProjectSettings.globalize_path("res://").path_join("../assets/character_astronaut")
	var filename := "%s_%02d.png" % [parts[0], int(parts[1])]
	var image := Image.load_from_file(directory.path_join(folder).path_join(parts[0]).path_join(filename))
	if image != null:
		image.convert(Image.FORMAT_RGBA8)
	return image

func _check_all_frames(output: SubViewport) -> void:
	var art := Layers.new()
	var source := AnimatedSprite2D.new()
	var frames := SpriteFrames.new()
	source.sprite_frames = frames
	source.hide()
	output.add_child(source)
	var visual := Visual.instantiate()
	visual.animation_source = source
	visual.position = Vector2(32, 128)
	output.add_child(visual)
	var count := 0
	for clip: StringName in CLIP_HEIGHTS:
		frames.add_animation(clip)
		var heights: Array = CLIP_HEIGHTS[clip]
		for slot in heights.size():
			frames.add_frame(clip, art.sheet_frame(clip, slot))
		source.animation = clip
		for slot in heights.size():
			var key := "%s/%d" % [clip, slot]
			var texture := frames.get_frame_texture(clip, slot)
			var mask := art.mask_for(clip, slot)
			check(texture != null and mask != null, key + " registered frame and mask")
			if texture == null or mask == null:
				continue
			count += 1
			var original := _reference_image(key, "frames")
			var mask_reference := _reference_image(key, "masks")
			var body := _reference_image(key, "layers/body")
			var visor := _reference_image(key, "layers/visor")
			check_eq(_pixel_errors(Layers.frame_image(texture), original), 0, key + " atlas cell matches source")
			var flags := Layers.frame_image(mask)
			check(flags.get_data() == mask_reference.get_data(), key + " selected mask matches source")
			var errors := 0
			for y in 64:
				for x in 64:
					var pixel := original.get_pixel(x, y)
					var flag := flags.get_pixel(x, y)
					var expected_body := pixel
					var expected_visor := Color.TRANSPARENT
					if flag.g8 == 255:
						expected_body = Layers.HELMET_FILL
						expected_visor = pixel
					elif flag.r8 == 255:
						expected_body = Color.TRANSPARENT
					errors += int(not _same_pixel(body.get_pixel(x, y), expected_body))
					errors += int(not _same_pixel(visor.get_pixel(x, y), expected_visor))
			check_eq(errors, 0, key + " R removal, G extraction and dark fill")
			source.frame = slot
			var height: int = heights[slot]
			visual.set_dimensions(16.0, height, 1.0, 0.0)
			await _check_astronaut(visual, height, false, key)
	check_eq(count, 42, "all five clips and 42 registered frames captured")
	source.queue_free()
	visual.queue_free()

func _check_player_transitions(output: SubViewport) -> void:
	var player := Player.instantiate()
	player.position = Vector2(32, 128)
	if player is PlayerBody:
		player.auto_input = false
	output.add_child(player)
	var visual: Node2D = player.get_node("AstronautVisual")
	var body: AnimatedSprite2D = player.get_node("Body")
	check(visual.animation_source == body and not body.visible, "real player scene links its hidden Body")
	check(body.sprite_frames != null, "game data populated the real AnimatedSprite2D")
	if body.sprite_frames != null:
		await _check_player_pose(player, visual, &"idle", 7, 25, false, "idle_breath/7")
		await _check_player_pose(player, visual, &"move", 10, 25, false, "idle_walk/10", -1)
		await _check_player_pose(player, visual, &"airborne", 2, 29, false, "idle_jump/5")
		await _check_player_pose(player, visual, &"landing", 0, 13, true, "idle_land/0")
		await _check_player_pose(player, visual, &"landing", 1, 13, true, "idle_land/0")
		await _check_player_pose(player, visual, &"landing", 1, 16, false, "idle_land/1")
		await _check_player_pose(player, visual, &"landing", 2, 21, false, "idle_land/2")
		body.play()
		await body.animation_finished
		body.pause()
		check_eq(body.animation, &"astronaut_idle", "landing completion restores the source animation")
		_set_player_dimensions(player, visual, 25, false)
		await _check_astronaut(visual, 25, false, "idle_breath/0")
		await _check_player_pose(player, visual, &"charging", 0, 21, false, "idle_charge/0")
		await _check_player_pose(player, visual, &"charging", 0, 17, false, "idle_charge/1")
		await _check_player_pose(player, visual, &"charging", 0, 13, false, "idle_charge/2")
		await _check_player_pose(player, visual, &"airborne", 0, 25, false, "idle_jump/3")
		await _check_player_pose(player, visual, &"move", 3, 13, true, "idle_charge/2")
		await _check_player_pose(player, visual, &"move", 3, 25, false, "idle_walk/3")
	player.queue_free()

func _check_player_pose(player: Node2D, visual: Node2D, state: StringName, slot: int, height: int, compressed: bool, key: String, facing := 1) -> void:
	player.set_visual_state(state, true, facing)
	player.body.pause()
	player.body.frame = slot
	_set_player_dimensions(player, visual, height, compressed)
	await _check_astronaut(visual, height, false, key)

func _set_player_dimensions(player: Node2D, visual: Node2D, height: int, compressed: bool) -> void:
	if player is PlayerBody:
		player.body_width = 16.0
		player.body_height = height
		player.compressed = compressed
	else:
		visual.set_dimensions(16.0, height, 1.0, 0.0, compressed)

func _check_astronaut(visual: Node2D, height: int, coral: bool, key: String, capture := false) -> void:
	var probe := SubViewport.new()
	probe.size = Vector2i(64, 128)
	probe.transparent_bg = true
	probe.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(probe)
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.texture = visual.get_child(0).get_texture()
	sprite.material = visual.get_child(1).material
	probe.add_child(sprite)
	await _draw_frame()
	# Allow the nested source viewport to draw after a texture change.
	await _draw_frame()
	var image := probe.get_texture().get_image()
	var bounds := image.get_used_rect()
	var label := "%s at H=%d" % [key, height]
	if capture:
		image.save_png(output_path("render_astronaut_%d.png" % height))
	if key in ["idle_charge/2", "idle_land/0"] and height == 13:
		image.save_png(output_path("render_%s_H13.png" % key.replace("/", "_")))
	check_eq(bounds.size.y, height, label + " visible height includes outline")
	check_eq(bounds.end.y, 128, label + " visible feet end at contact edge")
	check(bounds.size.x >= 6, label + " visible width meets six-pixel floor")
	var face_scale: float = sprite.material.get_shader_parameter("face_scale")
	check(face_scale >= 0.8 and face_scale <= 1.0, label + " visor scale remains in protection range")
	var face_origin: Vector2i = Vector2i(sprite.material.get_shader_parameter("face_origin"))
	var visor: Texture2D = sprite.material.get_shader_parameter("visor")
	check(visor != null, label + " has a protected visor")
	if visor == null:
		probe.queue_free()
		return
	var face := visor.get_image()
	var body_reference := _reference_image(key, "layers/body")
	var face_reference := _reference_image(key, "layers/visor")
	if is_instance_valid(visual.animation_source) and visual.animation_source.flip_h:
		body_reference.flip_x()
		face_reference.flip_x()
	face.convert(Image.FORMAT_RGBA8)
	check_eq(face.get_size(), face_reference.get_used_rect().size, label + " authored visor bounds")
	check_eq(_pixel_errors(face, face_reference.get_region(face_reference.get_used_rect())), 0, label + " exact authored visor")
	var source_image := sprite.texture.get_image().get_region(Rect2i(0, 0, 64, 64))
	check_eq(_pixel_errors(source_image, body_reference), 0, label + " GPU source buffer matches authored body")
	if height == 13 and key in ["idle_charge/2", "idle_land/0"]:
		check_eq(face.get_size(), Vector2i(10, 6), label + " compact visor dimensions")
		check_eq(face_scale, 1.0, label + " compact visor remains at native scale")
	var face_bounds := Rect2i(Vector2i.ZERO, image.get_size())
	var sampled := 0
	var altered := 0
	for y in ceili(face.get_height() * face_scale):
		for x in ceili(face.get_width() * face_scale):
			var texel := Vector2i(((Vector2(x, y) + Vector2(0.5, 0.5)) / face_scale).floor())
			if Rect2i(Vector2i.ZERO, face.get_size()).has_point(texel):
				var original := face.get_pixelv(texel)
				if original.a8 == 255:
					sampled += 1
					var p := face_origin + Vector2i(x, y)
					altered += int(not face_bounds.has_point(p) or not _rgb_near(image.get_pixelv(p), original))
	check(sampled > 0 and altered == 0, "%s visor at %s with %s at scale %s: %d of %d pixels changed" % [label, face_origin, face.get_size(), face_scale, altered, sampled])
	var color := Colors.CORAL if coral else Colors.CYAN
	var tension: float = sprite.material.get_shader_parameter("tension")
	var dark := color.darkened(0.32 * tension)
	var stencil := Image.create_empty(64, 128, false, Image.FORMAT_RGBA8)
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var p := image.get_pixel(x, y)
			if p.a > 0 and not (_rgb_near(p, color) or _rgb_near(p, dark)):
				stencil.set_pixel(x, y, Color.WHITE)
	var mismatches := 0
	for y in 128:
		for x in 64:
			var p := Vector2i(x, y)
			var connected := false
			for offset in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var neighbor: Vector2i = p + offset
				if Rect2i(0, 0, 64, 128).has_point(neighbor) and stencil.get_pixelv(neighbor).a > 0:
					connected = true
			var expected := stencil.get_pixelv(p).a > 0 or connected
			mismatches += int((image.get_pixelv(p).a > 0) != expected)
	check_eq(mismatches, 0, label + " exact 4-connected one-pixel outline")
	probe.queue_free()

func _rgb_near(a: Color, b: Color) -> bool:
	return absi(a.r8 - b.r8) <= 1 and absi(a.g8 - b.g8) <= 1 and absi(a.b8 - b.b8) <= 1

func _same_pixel(a: Color, b: Color) -> bool:
	return a.a8 == b.a8 and (a.a8 == 0 or a.to_rgba32() == b.to_rgba32())

func _pixel_errors(a: Image, b: Image) -> int:
	if a.get_size() != b.get_size():
		return -1
	var errors := 0
	for y in a.get_height():
		for x in a.get_width():
			errors += int(not _same_pixel(a.get_pixel(x, y), b.get_pixel(x, y)))
	return errors

func _check_beam_alpha(beam: Node2D) -> void:
	var probe := SubViewport.new()
	probe.size = Vector2i(96, 96)
	probe.transparent_bg = true
	probe.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(probe)
	var paint := Node2D.new()
	paint.position = Vector2(19, 48)
	paint.material = beam.material
	paint.draw.connect(func() -> void: paint.draw_rect(Rect2(-19, -48, 96, 96), Color.WHITE))
	probe.add_child(paint)
	var path := Beam.ASSET_ROOT.path_join("laser_beam.palette.json")
	var palette: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var lookup := {}
	var mode: int = beam._mode
	for mapping: Dictionary in palette.mappings:
		lookup[Color.html(mapping.source).to_html(false)] = Color.html(mapping.pull if mode == 0 else mapping.push)
	var source: Image = beam._images[1]
	var seen := {}
	for slot in [0, 18]:
		beam.show_frame(mode, 1, slot)
		await _draw_frame()
		var image := probe.get_texture().get_image()
		image.save_png(output_path("render_beam_%d_slot_%d.png" % [mode, slot]))
		var alpha_errors := 0
		var color_errors := 0
		for y in 96:
			for x in 96:
				var original := source.get_pixel(x + slot % 6 * 96, y + floori(slot / 6.0) * 96)
				var actual := image.get_pixel(x, y)
				alpha_errors += int(actual.a8 != original.a8)
				if original.a8 > 0:
					var key := original.to_html(false)
					seen[key] = true
					var expected: Color = lookup.get(key, Color.MAGENTA)
					var premultiplied := Color(expected.r * original.a, expected.g * original.a, expected.b * original.a)
					color_errors += int(not _rgb_near(actual, premultiplied))
		check_eq(alpha_errors, 0, "beam alpha bytes preserved at D=57")
		check_eq(color_errors, 0, "beam palette matches JSON after framebuffer blend")
	check_eq(seen.size(), 9, "all nine source colors captured")
	beam.show_frame(mode, 1, 0)
	probe.queue_free()
