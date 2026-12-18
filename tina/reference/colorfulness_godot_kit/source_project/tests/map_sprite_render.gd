extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _capture() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://map_sprites_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.save_system.is_ready = false
	var map: CsvMap = main.map
	map.open_map()
	await process_frame
	await process_frame
	for marker in map.planet_markers:
		assert(marker.visible == main.memory_system.is_planet_navigation_unlocked(marker.planet))
		assert(marker.get_child(0).size == Vector2(104, 104))
		assert(marker.selection_animation.scale == Vector2(4, 4))
		assert(marker.name_label.position.y >= 76)
		for style in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			assert(marker.get_theme_stylebox(style) is StyleBoxEmpty)
	assert(map.current_position_marker.size == Vector2(72, 72))
	var planet = map.planets[1]
	main.memory_system._set_navigation_unlocked(planet, true)
	assert(map.planet_markers[1].visible)
	map._on_planet_selected(planet)
	assert(map.planet_markers[1].selection_animation.is_playing())
	map.close_map()
	assert(map.selected_planet == null)
	assert(not map.planet_markers[1].selection_effect.visible)
	map.open_map()
	main.spaceship.is_travelling = true
	map._on_galactic_position_changed(map.last_ship_position + Vector2.RIGHT)
	assert(is_equal_approx(map.current_position_marker.rotation, PI * 0.5))
	map._on_galactic_position_changed(map.last_ship_position + Vector2.UP)
	assert(is_zero_approx(map.current_position_marker.rotation))
	main.spaceship.is_travelling = false
	await process_frame
	await process_frame
	main.memory_system._set_navigation_unlocked(planet, false)
	assert(not map.planet_markers[1].visible and map.selected_planet == null)
	map.scroll.scroll_horizontal = 400
	map.scroll.scroll_vertical = 400
	var before := await _capture()
	map.scroll.scroll_horizontal = 432
	var after := await _capture()
	assert(map.grid_material.get_shader_parameter("scroll_offset") == Vector2(432, 400))
	var origin := Vector2i(map.scroll.global_position) + Vector2i(800, 64)
	var changed := false
	for y in range(0, 96, 4):
		for x in range(0, 96, 4):
			var p := origin + Vector2i(x, y)
			assert(before.get_pixelv(p + Vector2i(32, 0)) == after.get_pixelv(p), "Grid must move with map")
			changed = changed or before.get_pixelv(p) != after.get_pixelv(p)
	assert(changed, "Grid must not be screen-fixed")
	map.center_on_ship()
	map._on_planet_selected(map.planets[0])
	var docked_marker = map.planet_markers[0]
	var preview = docked_marker.get_child(0)
	assert(is_equal_approx(preview.modulate.a, 0.85))
	var dock_position: Vector2 = (map.galactic_to_screen(main.spaceship.galactic_position) + map.ship_visual_offset).snapped(Vector2(4, 4))
	assert(map.current_position_marker.position == dock_position)
	main.spaceship.is_travelling = true
	map._update_current_position_marker()
	assert(map.current_position_marker.position == dock_position, "Travel state alone must never relocate the marker")
	main.spaceship.is_travelling = false
	map._update_current_position_marker()
	assert(map.current_position_marker.position == dock_position)
	var final := await _capture()
	var panel: Control = map.get_node("Canvas/Panel")
	assert(panel.global_position.y >= 400 and panel.size.y < 680, "Panel must remain compact at bottom left")
	final.save_png("res://.godot/map-sprites.png")
	main.free()
	print("Map sprites, unlock visibility, selection reset and scrolling grid GPU PASS")
	quit()
