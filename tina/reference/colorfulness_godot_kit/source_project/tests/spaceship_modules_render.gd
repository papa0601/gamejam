extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _capture(viewport: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "res://.godot/modules_render_%d.json" % Time.get_ticks_usec()
	viewport.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.save_system.is_ready = false
	var system: SpaceshipUpgradeSystem = main.spaceship_upgrade_system
	system.import_state({"levels": {}})
	var empty := await _capture(viewport)
	main.player_state.credit_ether(1000)
	for definition in system.get_definitions():
		assert(system.try_purchase(definition.upgrade_id))
	var installed := await _capture(viewport)
	assert(empty.get_data() != installed.get_data(), "Purchases must change the rendered ship")
	installed.save_png("res://.godot/spaceship-modules-preview.png")
	var ship_area := Rect2i(480, 320, 960, 512)
	installed.get_region(ship_area).save_png("res://.godot/modules-4px-comparison.png")
	var visual = main.get_node("Spaceship/Sprite2D")
	for id in SkinCatalog.MODULE_IDS:
		var module: Node2D = visual.module_views[id]
		assert(module.visible)
		assert(module.global_position == module.global_position.snapped(Vector2(4, 4)))
	var lens_light: PointLight2D = visual.module_views[&"collector_lens"].get_node("PointLight2D")
	var cohesion_light: PointLight2D = visual.module_views[&"cohesion_module"].get_node("PointLight2D")
	assert(lens_light.texture_scale * lens_light.global_scale.x == 12.0)
	assert(cohesion_light.texture_scale * cohesion_light.global_scale.x == 20.0)
	lens_light.enabled = false
	cohesion_light.enabled = false
	var unlit := await _capture(viewport)
	assert(installed.get_region(ship_area).get_data() != unlit.get_region(ship_area).get_data(), "Lights must affect the rendered ship")
	unlit.get_region(ship_area).save_png("res://.godot/skins-unlit.png")
	visual.apply_skins()
	var selection: SkinSelectionState = main.skin_selection
	var catalog := selection.catalog.duplicate() as SkinCatalog
	selection.catalog = catalog
	var alternate := catalog.get_module(&"module.photo_panel.default", &"photo_panel").duplicate() as ModuleSkinDefinition
	alternate.skin_id = &"module.render_test"
	alternate.region = Rect2i(64, 0, 48, 60)
	alternate.attachment_anchor = Vector2i(20, 58)
	assert(ResourceSaver.save(alternate, "res://.godot/module_render_test.tres") == OK)
	catalog.entries[alternate.skin_id] = "res://.godot/module_render_test.tres"
	assert(selection.set_module_skin(&"photo_panel", alternate.skin_id))
	var mixed := await _capture(viewport)
	assert(installed.get_region(ship_area).get_data() != mixed.get_region(ship_area).get_data())
	assert(visual.module_views[&"photo_panel"].get_node("Sprite2D").global_scale == Vector2(4, 4))
	mixed.get_region(ship_area).save_png("res://.godot/skins-mixed.png")
	selection.import_state({})
	system.import_state({"levels": {}})
	var cleared := await _capture(viewport)
	# 모듈이 위치하는 선체 상단 영역만 비교해 다른 UI의 재화 변화는 제외합니다.
	var area := Rect2i(512, 320, 960, 192)
	assert(empty.get_region(area).get_data() == cleared.get_region(area).get_data())
	print("Module purchase rendering and state restore PASS")
	main.free()
	quit()
