extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var catalog: PlanetCatalog = load("res://03 data/planets/catalog.tres")
	for planet in catalog.planets:
		assert(planet.world_scene != null)
		var view: PlanetView = planet.world_scene.instantiate()
		assert(view.is_valid_view())
		var light := PointLight2D.new()
		light.range_layer_min = 2
		light.range_layer_max = 3
		view.get_node("Lights").add_child(light)
		root.add_child(view)
		assert(light.range_layer_min == 0 and light.range_layer_max == 0)
		assert(view.get_node("Surface").texture == planet.texture)
		assert(view.get_landing_anchor() == Vector2.ZERO)
		var initial := view.get_visible_horizontal_bounds(0, 60)
		assert(initial.x > -512 and initial.y < 512)
		var decoration := Sprite2D.new()
		var small_texture := GradientTexture2D.new()
		small_texture.width = 64
		small_texture.height = 64
		decoration.texture = small_texture
		decoration.position = Vector2(600, 16)
		view.get_node("Decorations").add_child(decoration)
		assert(view.get_visible_horizontal_bounds(0, 60).y >= 632)
		decoration.hide()
		assert(view.get_visible_horizontal_bounds(0, 60) == initial)
		view.extra_visual_bounds = Rect2(-700, 0, 32, 32)
		assert(view.get_visible_horizontal_bounds(0, 60).x == -700)
		view.extra_visual_bounds = Rect2()
		var small_planet := GradientTexture2D.new()
		small_planet.width = 256
		small_planet.height = 256
		view.get_node("Surface").texture = small_planet
		view.get_node("Surface").position = Vector2(0, 128)
		assert(view.get_visible_horizontal_bounds(0, 60).x > initial.x)
		view.free()
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://planet_scene_smoke_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var current: CurrentPlanet = main.get_node("CurrentPlanet")
	var old_view: WeakRef = weakref(current.planet_view)
	var old_npc: WeakRef = weakref(main.dialogue_presentation.npcs[&"terra_trader"])
	var arrivals: Array[StringName] = []
	current.arrival_presented.connect(func(id: StringName) -> void: arrivals.append(id))
	main.player_state.credit_ether(2000)
	assert(main.navigation_system.try_start_travel(catalog.planets[1].galactic_position))
	main.background._process(2.0)
	main.spaceship.galactic_position = catalog.planets[1].galactic_position
	main.spaceship.galactic_position_changed.emit(main.spaceship.galactic_position)
	main.spaceship.stop_travel()
	assert(arrivals.is_empty())
	main.background._process(10.0)
	assert(arrivals == [catalog.planets[1].planet_id])
	assert(main.dialogue_director.current.dialogue_id == &"lumi_arrival")
	await process_frame
	assert(old_view.get_ref() == null and old_npc.get_ref() == null)
	assert(main.dialogue_presentation.npcs.is_empty())
	assert(main.dialogue_presentation.npc_buttons.is_empty())
	main.free()
	print("Planet scenes: catalog, bounds, scene lifetime, interaction, normal arrival signal PASS")
	quit()
