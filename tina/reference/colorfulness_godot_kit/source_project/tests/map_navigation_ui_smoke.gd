extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://map_ui_%s.json" % str(Time.get_unix_time_from_system())
	root.add_child(main)
	await process_frame
	main.get_node("SaveSystem").set_process(false)
	var ship: Spaceship = main.spaceship
	var nav: NavigationSystem = main.navigation_system
	var map: CsvMap = main.map
	var hud = main.get_node("CanvasLayer/Canvas/NavigationHUD")
	ship.set_process(false)
	nav.set_process(false)
	main.memory_system._set_navigation_unlocked(map.planets[5], true)
	map.open_map()
	await process_frame
	await process_frame
	assert(map.scroll.get_h_scroll_bar().max_value > map.scroll.size.x)
	assert(map.scroll.get_v_scroll_bar().max_value > map.scroll.size.y)
	var panel: Control = map.get_node("Canvas/Panel")
	assert(panel.anchor_top == 1.0 and panel.size.y < 1080)
	var panel_position := panel.global_position
	# Drag_Pan 1: 왼쪽 위 방향(포인터가 왼쪽·위로 이동)으로 드래그하면 스크롤 오프셋이 증가해야 한다
	# (raw_offset = press_scroll_offset - (current - press)이므로, 포인터가 -x/-y로 이동하면 오프셋은 +x/+y로 이동).
	var drag_press := map.scroll.get_global_rect().position + Vector2(512, 320)
	var before_drag := Vector2(map.scroll.scroll_horizontal, map.scroll.scroll_vertical)
	map._on_pointer_pressed(drag_press)
	map._on_pointer_moved(drag_press + Vector2(-80, -40))
	assert(map.drag_gesture.dragging)
	var after_first_drag := Vector2(map.scroll.scroll_horizontal, map.scroll.scroll_vertical)
	assert(after_first_drag.x >= before_drag.x and after_first_drag.y >= before_drag.y)
	assert(fmod(after_first_drag.x, 4.0) == 0.0 and fmod(after_first_drag.y, 4.0) == 0.0)
	map._on_pointer_released(drag_press + Vector2(-80, -40))
	assert(not map.drag_gesture.dragging and not map.drag_gesture.tracking)

	# Drag_Pan 2: 반대 방향(포인터가 오른쪽·아래로 이동)으로 드래그하면 스크롤 오프셋이 감소해야 한다.
	var before_second_drag := Vector2(map.scroll.scroll_horizontal, map.scroll.scroll_vertical)
	map._on_pointer_pressed(drag_press)
	map._on_pointer_moved(drag_press + Vector2(80, 40))
	assert(map.drag_gesture.dragging)
	var after_second_drag := Vector2(map.scroll.scroll_horizontal, map.scroll.scroll_vertical)
	assert(after_second_drag.x <= before_second_drag.x and after_second_drag.y <= before_second_drag.y)
	assert(fmod(after_second_drag.x, 4.0) == 0.0 and fmod(after_second_drag.y, 4.0) == 0.0)
	map._on_pointer_released(drag_press + Vector2(80, 40))

	# Drag_Pan 3: 특정 목표 스크롤 오프셋(400, 200)을 향해 큰 이동량으로 드래그해 마커 위치 단언에 사용할 상태를 만든다.
	var target_offset := Vector2(400, 200)
	var press_scroll_offset := Vector2(map.scroll.scroll_horizontal, map.scroll.scroll_vertical)
	var move_delta := press_scroll_offset - target_offset
	map._on_pointer_pressed(drag_press)
	map._on_pointer_moved(drag_press + move_delta)
	var max_scroll := Vector2(map.scroll.get_h_scroll_bar().max_value - map.scroll.size.x, map.scroll.get_v_scroll_bar().max_value - map.scroll.size.y)
	var expected_offset := MapDragGesture.clamp_then_snap(target_offset, max_scroll, CsvMap.UI_GRID)
	assert(Vector2(map.scroll.scroll_horizontal, map.scroll.scroll_vertical) == expected_offset)
	map._on_pointer_released(drag_press + move_delta)
	await process_frame
	await process_frame
	assert(panel.global_position == panel_position)
	assert(map.marker_container.position.x == -expected_offset.x)
	for marker in map.planet_markers:
		assert(Rect2(Vector2.ZERO, map.marker_container.size).encloses(marker.get_rect()))
		assert(marker.position == marker.position.snapped(Vector2(4, 4)))
		var expected_marker_position := (map.galactic_to_screen(marker.planet.galactic_position) - marker.custom_minimum_size * 0.5).snapped(Vector2.ONE * CsvMap.UI_GRID)
		assert(marker.position == expected_marker_position)
		assert(marker.get_child(0).size == Vector2(104, 104))
		assert(marker.visible == main.memory_system.is_planet_navigation_unlocked(marker.planet))
	map._on_planet_selected(map.planets[5])
	main.player_state.ether = 0
	map._on_travel_pressed()
	assert(map.visible and not nav.is_travelling())
	main.player_state.credit_ether(2000)
	map._on_travel_pressed()
	assert(nav.is_travelling() and not map.visible)
	assert(hud.cancel_button.visible and not hud.cancel_button.disabled)
	if DisplayServer.get_name() != "headless":
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://navigation-cancel-ui.png")
	ship._process(0.1)
	hud.cancel_button.pressed.emit()
	assert(nav.get_current_phase() == TravelSession.Phase.RETURNING)
	assert(hud.cancel_button.disabled)
	ship._process(0.2)
	assert(not nav.is_travelling() and not hud.cancel_button.visible)
	map.open_map()
	map._on_travel_pressed()
	assert(map.visible and not nav.is_travelling())
	map._on_planet_selected(map.planets[5])
	map._on_travel_pressed()
	assert(not map.visible and nav.is_travelling())
	nav._process(2.0)
	ship._process(1.0)
	var stop_position := ship.galactic_position
	hud.cancel_button.pressed.emit()
	assert(not nav.is_travelling() and ship.galactic_position == stop_position)
	assert(not hud.cancel_button.visible)
	map.open_map()
	await process_frame
	await process_frame
	map.center_on_ship()
	await process_frame
	var viewport_size := map.scroll.size
	root.size = Vector2i(2400, 1200)
	await process_frame
	await process_frame
	assert(map.scroll.size.x > viewport_size.x)
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://map-navigation-ui.png")
	print("Scroll map, bounds, resize, rejected/successful departure, HUD return/stop: PASS")
	main.free()
	quit()
