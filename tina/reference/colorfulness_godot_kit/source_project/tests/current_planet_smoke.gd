extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://planet_smoke_unused.json"
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	var view: CurrentPlanet = main.get_node("CurrentPlanet")
	var ship: Spaceship = main.spaceship
	var background = main.background
	var nav: NavigationSystem = main.navigation_system
	var terra_position: Vector2 = main.map.planet_catalog.planets[0].galactic_position
	var aurelia_position: Vector2 = main.map.planet_catalog.planets[5].galactic_position
	main.player_state.credit_ether(2000)
	assert(view.current_planet.planet_id == &"terra")
	assert(view.planet_view.get_node("Surface").texture.get_size() == Vector2(1024, 1024))
	assert(view.resting_ship_bottom == Vector2(960, 812))
	assert(view.get_landing_position() == Vector2(960, 844))
	assert(view.planet_view.get_node("Surface").global_position == Vector2(960, 2892))
	assert(view.planet_view.get_node("Surface").texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	main.get_node("Spaceship/Sprite2D").position.y += 16.0
	assert(view.get_landing_position() == Vector2(960, 844))
	main.get_node("Spaceship/Sprite2D").position.y -= 16.0
	var initial_x: float = view.planet_view.get_node("Surface").global_position.x
	assert(nav.try_start_travel(aurelia_position))
	background._process(0.5)
	assert(view.planet_view.get_node("Surface").global_position.x < initial_x)
	assert(fmod(view.planet_view.get_node("Surface").global_position.x, 4.0) == 0.0)
	for i in 60:
		background._process(0.1)
	assert(not view.has_visible_planet())
	ship.galactic_position = aurelia_position
	ship.galactic_position_changed.emit(ship.galactic_position)
	ship.stop_travel()
	assert(view.current_planet.planet_id == &"aurelia")
	var arrival_start: float = view.planet_view.get_node("Surface").global_position.x
	assert(arrival_start > 1920.0)
	background._process(background.deceleration_seconds * 0.5)
	assert(view.planet_view.get_node("Surface").global_position.x > 960.0 and view.planet_view.get_node("Surface").global_position.x < arrival_start)
	background._process(background.deceleration_seconds)
	assert(view.planet_view.get_node("Surface").global_position == Vector2(960, 2892))
	assert(view.motion == CurrentPlanet.Motion.REST)
	assert(nav.try_start_travel(terra_position))
	background._process(0.5)
	ship._process(0.2)
	assert(nav.request_cancel_travel())
	assert(nav.get_current_phase() == TravelSession.Phase.RETURNING)
	ship._process(1.0)
	background._process(background.deceleration_seconds)
	assert(view.current_planet.planet_id == &"aurelia")
	assert(view.horizontal_offset == 0.0)
	assert(nav.try_start_travel(terra_position))
	nav._process(2.0)
	ship._process(3.0)
	background._process(1.0)
	assert(nav.request_cancel_travel())
	background._process(background.deceleration_seconds)
	assert(not view.has_visible_planet() and view.current_planet == null)
	assert(nav.try_start_travel(terra_position))
	assert(not view.has_visible_planet())
	background._process(3.0)
	ship.galactic_position = terra_position
	ship.galactic_position_changed.emit(terra_position)
	ship.stop_travel()
	background._process(background.deceleration_seconds)
	assert(view.current_planet.planet_id == &"terra")
	var missing := CsvPlanetData.new()
	view._show_planet(missing)
	assert(not view.has_visible_planet())
	assert(view.planet_view == null)
	print("Current planet: assets, departure, arrival, return, stop, space restart, 4px snap and landing clearance PASS")
	main.free()
	quit()
