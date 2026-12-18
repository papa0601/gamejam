extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	var save_path := "res://.godot/skin_test_%d.json" % Time.get_ticks_usec()
	main.get_node("SaveSystem").save_path = save_path
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var selection: SkinSelectionState = main.skin_selection
	var catalog := selection.catalog.duplicate() as SkinCatalog
	selection.catalog = catalog
	var visual = main.get_node("Spaceship/Sprite2D")
	var planet: CurrentPlanet = main.get_node("CurrentPlanet")
	var original_count: int = visual.get_child_count()
	assert(original_count == 4)
	assert(not selection.set_ship_skin(&"missing"))
	assert(not selection.set_module_skin(&"photo_panel", &"module.collector_lens.default"))
	assert(selection.ship == &"ship.default")
	assert(catalog.get_ship(selection.ship) == catalog.get_ship(selection.ship))
	main.spaceship_upgrade_system.import_state({"levels": {}})
	for id in SkinCatalog.MODULE_IDS:
		assert(not visual.module_views[id].visible)
	main.player_state.credit_ether(1000)
	for definition in main.spaceship_upgrade_system.get_definitions():
		assert(main.spaceship_upgrade_system.try_purchase(definition.upgrade_id))
	for id in SkinCatalog.MODULE_IDS:
		assert(visual.module_views[id].visible)
		var sprite: Sprite2D = visual.module_views[id].get_node("Sprite2D")
		assert(sprite.texture is CanvasTexture)
		assert(sprite.texture.normal_texture != null)
		assert(sprite.global_scale == Vector2(4, 4))
	var ship := catalog.get_ship(&"ship.default").duplicate() as ShipSkinDefinition
	ship.skin_id = &"ship.test"
	ship.origin = Vector2i(120, 60)
	ship.landing_anchor = Vector2i(120, 108)
	assert(ResourceSaver.save(ship, "res://.godot/ship_test.tres") == OK)
	catalog.entries[ship.skin_id] = "res://.godot/ship_test.tres"
	var module := catalog.get_module(&"module.collector_lens.default", &"collector_lens").duplicate() as ModuleSkinDefinition
	module.skin_id = &"module.test"
	module.region = Rect2i(0, 0, 48, 60)
	module.attachment_anchor = Vector2i(20, 58)
	assert(ResourceSaver.save(module, "res://.godot/module_test.tres") == OK)
	catalog.entries[module.skin_id] = "res://.godot/module_test.tres"
	assert(selection.set_ship_skin(ship.skin_id))
	assert(selection.set_module_skin(module.module_id, module.skin_id))
	var lens: Node2D = visual.module_views[&"collector_lens"]
	var sprite: Sprite2D = lens.get_node("Sprite2D")
	assert(sprite.region_rect.size == Vector2(48, 60))
	assert(sprite.to_global(Vector2(module.attachment_anchor)) == lens.global_position)
	assert(lens.global_position == visual.to_global(Vector2(ship.module_mounts[&"collector_lens"]) - Vector2(ship.origin)))
	assert(planet.resting_ship_bottom == Vector2(960, 844))
	for id in SkinCatalog.MODULE_IDS:
		assert(visual.module_views[id].global_position == visual.module_views[id].global_position.snapped(Vector2(4, 4)))
	var lamp: PointLight2D = lens.get_node("PointLight2D")
	assert(lamp.global_position == lamp.global_position.snapped(Vector2(4, 4)))
	assert(lamp.texture_scale * lamp.global_scale.x == 12.0)
	for i in 10:
		assert(selection.set_ship_skin(&"ship.default"))
		assert(selection.set_ship_skin(&"ship.test"))
	assert(visual.get_child_count() == original_count)
	assert(main.save_system.save_now())
	selection.import_state({})
	assert(selection.ship == &"ship.default")
	assert(main.save_system.load_from_disk())
	assert(selection.ship == &"ship.test")
	assert(selection.modules[&"collector_lens"] == &"module.test")
	var old_payload: Dictionary = main.save_system._build_payload()
	old_payload.erase("skin_selection")
	main.save_system._apply_payload(old_payload)
	assert(selection.ship == &"ship.default")
	selection.import_state({"ship": "missing", "modules": {"collector_lens": "missing", "photo_panel": "module.photo_panel.default"}})
	assert(selection.modules[&"collector_lens"] == &"module.collector_lens.default")
	assert(selection.modules[&"photo_panel"] == &"module.photo_panel.default")
	main.spaceship_upgrade_system.import_state({"levels": {}})
	assert(not lens.get_node("PointLight2D").is_visible_in_tree())
	main.save_system.is_ready = false
	main.free()
	print("Skin keys, cache, combinations, mounts, normals, lights, grid, save compatibility and stable instances PASS")
	quit()
