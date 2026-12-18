extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _capture(viewport: SubViewport, name: String) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.save_png("res://.godot/fire_%s.png" % name)
	return image

func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "res://.godot/fire_render_%d.json" % Time.get_ticks_usec()
	viewport.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.save_system.is_ready = false
	var fire = main.get_node("Spaceship/Fire")
	fire.process_mode = Node.PROCESS_MODE_ALWAYS
	var idle := await _capture(viewport, "idle")
	main.spaceship.start_travel(Vector2(999, 0))
	await create_timer(0.6).timeout
	await _capture(viewport, "ignition")
	await create_timer(0.8).timeout
	assert(fire.animation == &"fire")
	fire.pause()
	var cruise := await _capture(viewport, "cruise")
	for lamp in fire.light_nodes:
		lamp.enabled = false
	var dark := await _capture(viewport, "unlit")
	var ship_area := Rect2i(480, 500, 960, 340)
	assert(cruise.get_region(ship_area).get_data() != dark.get_region(ship_area).get_data(), "Engine lights must illuminate the hull")
	fire._update_lights()
	main.spaceship.stop_travel()
	await create_timer(0.6).timeout
	await _capture(viewport, "extinguish")
	await create_timer(0.8).timeout
	var stopped := await _capture(viewport, "stopped")
	var effect_area := Rect2i(256, 544, 304, 304)
	assert(idle.get_region(effect_area).get_data() == stopped.get_region(effect_area).get_data(), "No residual flame or light while idle")
	main.free()
	print("GPU ignition/cruise/extinguish captures, hull lighting and idle cleanup PASS")
	quit()
