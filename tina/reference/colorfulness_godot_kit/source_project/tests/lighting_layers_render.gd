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
	main.get_node("SaveSystem").save_path = "res://.godot/light_layers_%d.json" % Time.get_ticks_usec()
	viewport.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.save_system.is_ready = false
	var visual = main.get_node("Spaceship/Sprite2D")
	var fire = main.get_node("Spaceship/Fire")
	main.spaceship_upgrade_system.import_state({"levels": {"collector_lens": 1, "photo_panel": 1, "radio_telescope": 1, "cohesion_module": 1}})
	main.spaceship.start_travel(Vector2(999, 0))
	fire._play_phase(fire.Phase.FIRE)
	fire.pause()
	var lamps: Array[PointLight2D] = []
	lamps.append_array(fire.light_nodes)
	for id in visual.module_views:
		var lamp: PointLight2D = visual.module_views[id].get_node("PointLight2D")
		if lamp.enabled:
			lamps.append(lamp)
	assert(lamps.size() == 5)
	for lamp in lamps:
		assert(lamp.range_layer_min == 0 and lamp.range_layer_max == 0)
	# 월드의 그리기만 제거해 UI 픽셀에 대한 광원 영향을 단독 비교합니다.
	main.background.hide()
	main.get_node("CurrentPlanet").hide()
	visual.self_modulate.a = 0.0
	fire.self_modulate.a = 0.0
	for id in visual.module_views:
		visual.module_views[id].get_node("Sprite2D").hide()
	var canvas: CanvasLayer = main.get_node("CanvasLayer")
	assert(canvas.layer == 1)
	main.map.show()
	# 같은 실제 UI로 종전 레이어 설정에서 간섭이 재현되는지 먼저 확인합니다.
	canvas.layer = 0
	var old_lit := await _capture(viewport)
	for lamp in lamps:
		lamp.enabled = false
	var old_unlit := await _capture(viewport)
	assert(old_lit.get_data() != old_unlit.get_data(), "Old layer 0 must reproduce UI lighting")
	canvas.layer = 1
	for map_visible in [false, true]:
		main.map.visible = map_visible
		for lamp in lamps:
			lamp.enabled = true
		var lit := await _capture(viewport)
		for lamp in lamps:
			lamp.enabled = false
		var unlit := await _capture(viewport)
		assert(lit.get_data() == unlit.get_data(), "UI/map pixels must be unchanged by lights")
	main.free()
	print("Original UI/map light leak reproduced; all five lights excluded from UI/map layer PASS")
	quit()
