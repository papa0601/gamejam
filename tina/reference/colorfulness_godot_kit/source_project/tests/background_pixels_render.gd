extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _capture(viewport: SubViewport) -> Image:
	await create_timer(0.1).timeout
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func _assert_grid(image: Image) -> void:
	for y in range(0, image.get_height(), 8):
		for x in range(0, image.get_width(), 8):
			var expected := image.get_pixel(x, y)
			for dy in mini(8, image.get_height() - y):
				for dx in mini(8, image.get_width() - x):
					assert(image.get_pixel(x + dx, y + dy).is_equal_approx(expected), "Off-grid background pixel at %s" % Vector2i(x + dx, y + dy))

func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://background_render_unused.json"
	viewport.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.get_node("Canvas").hide()
	main.get_node("Spaceship").hide()
	main.get_node("CurrentPlanet").hide()
	for dimensions in [Vector2i(1920, 1080), Vector2i(2560, 1440)]:
		viewport.size = dimensions
		await process_frame
		for warp in [0.0, 0.5, 1.0]:
			main.background.star_field.set_scroll_offset(1234.567)
			main.background.star_field.set_warp_progress(warp)
			main.background.star_field.queue_redraw()
			main.background.nebula.set_scroll_offset(1234.567)
			var image := await _capture(viewport)
			_assert_grid(image)
			assert(image.get_pixel(dimensions.x - 1, dimensions.y - 1).a > 0.99)
	viewport.size = Vector2i(1920, 1080)
	await process_frame
	main.background.hide()
	var planet: CurrentPlanet = main.get_node("CurrentPlanet")
	planet.show()
	for definition in main.map.planets:
		planet._show_planet(definition)
		planet._update_layout()
		var surface := await _capture(viewport)
		_assert_grid(surface)
		for x in range(1920):
			assert(surface.get_pixel(x, 1079).a > 0.99, "Planet must cover the whole bottom edge")
		assert(planet.get_landing_position().y >= 832.0)
	main.background.show()
	main.get_node("Canvas").show()
	main.get_node("Spaceship").show()
	planet._show_planet(main.map.planets[0])
	planet._update_layout()
	main.background.star_field.set_warp_progress(0.0)
	main.background.star_field.queue_redraw()
	var preview := await _capture(viewport)
	preview.save_png("/tmp/colorfulness-wide-planet.png")
	print("Background grid at rest/warp/resize and full-width planet coverage: PASS")
	quit()
