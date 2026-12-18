extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "res://.godot/fire_test_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.save_system.is_ready = false
	var fire = main.get_node("Spaceship/Fire")
	fire.process_mode = Node.PROCESS_MODE_ALWAYS
	assert(fire.definition != null)
	assert(not fire.visible and not fire.is_playing())
	assert(fire.position == Vector2(404, 688))
	assert(fire.light_nodes.size() == 3)
	for lamp in fire.light_nodes:
		assert(not lamp.enabled)
	var ship: Spaceship = main.spaceship
	ship.start_travel(Vector2(999, 0))
	assert(fire.animation == &"ignition" and fire.is_playing() and fire.visible)
	await create_timer(1.35).timeout
	assert(fire.animation == &"fire" and fire.is_playing())
	ship.stop_travel()
	assert(fire.animation == &"extinguish")
	await create_timer(1.35).timeout
	assert(not fire.visible and not fire.is_playing())
	for lamp in fire.light_nodes:
		assert(not lamp.enabled)
	ship.start_travel(Vector2(999, 0))
	await create_timer(0.1).timeout
	ship.stop_travel()
	assert(fire.animation == &"extinguish")
	ship.start_travel(Vector2(999, 0))
	assert(fire.animation == &"ignition")
	await create_timer(1.35).timeout
	assert(fire.animation == &"fire")
	ship.start_travel(Vector2(888, 0))
	assert(fire.animation == &"fire", "Repeated travel signal must not restart ignition")
	var selection: SkinSelectionState = main.skin_selection
	selection.catalog = selection.catalog.duplicate() as SkinCatalog
	var alternate := selection.catalog.get_ship(&"ship.default").duplicate() as ShipSkinDefinition
	alternate.skin_id = &"ship.fire_test"
	alternate.engine_effect = alternate.engine_effect.duplicate(true)
	alternate.engine_effect.mount += Vector2i(4, -4)
	alternate.engine_effect.lights[0].color = Color.RED
	assert(ResourceSaver.save(alternate, "res://.godot/fire_ship_test.tres") == OK)
	selection.catalog.entries[alternate.skin_id] = "res://.godot/fire_ship_test.tres"
	assert(selection.set_ship_skin(alternate.skin_id))
	assert(fire.animation == &"fire")
	assert(fire.position == Vector2(420, 672))
	assert(fire.light_nodes[0].color == Color.RED)
	assert(fire.get_child_count() == 3)
	for lamp in fire.light_nodes:
		assert(lamp.enabled and lamp.global_position == lamp.global_position.snapped(Vector2(4, 4)))
	assert(selection.set_ship_skin(&"ship.default"))
	assert(fire.position == Vector2(404, 688))
	ship.stop_travel()
	await create_timer(1.35).timeout
	assert(not fire.visible and not fire.is_playing())
	assert(selection.set_ship_skin(alternate.skin_id))
	assert(not fire.visible and not fire.is_playing())
	var missing := alternate.duplicate() as ShipSkinDefinition
	missing.skin_id = &"ship.no_engine"
	missing.engine_effect = null
	assert(ResourceSaver.save(missing, "res://.godot/fire_ship_none.tres") == OK)
	selection.catalog.entries[missing.skin_id] = "res://.godot/fire_ship_none.tres"
	assert(selection.set_ship_skin(missing.skin_id))
	ship.start_travel(Vector2(999, 0))
	assert(not fire.visible)
	assert(selection.set_ship_skin(&"ship.default"))
	assert(fire.animation == &"fire" and fire.visible)
	ship.stop_travel()
	await create_timer(1.35).timeout
	assert(not fire.visible)
	main.free()
	print("Fire idle/ignition/cruise/extinguish, interruptions, skin changes, three lights and 4px placement PASS")
	quit()
