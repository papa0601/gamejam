extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _capture(viewport: SubViewport) -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(128, 288)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var rect := ColorRect.new()
	rect.position = Vector2(12, 16)
	rect.size = Vector2(104, 256)
	var material := ShaderMaterial.new()
	material.shader = load("res://fill_liquid.gdshader")
	material.set_shader_parameter("control_size", rect.size)
	material.set_shader_parameter("fill_per", 0.5)
	material.set_shader_parameter("animation_speed", 0.0)
	material.set_shader_parameter("glow_range", 0.0)
	rect.material = material
	viewport.add_child(rect)
	for alpha in [0.0, 0.5, 1.0]:
		material.set_shader_parameter("glassColour", Color(0.035, 0.065, 0.11, alpha))
		var capture := await _capture(viewport)
		assert(absf(capture.get_pixel(64, 80).a - alpha) < 0.01, "Empty glass must respect alpha")
		assert(capture.get_pixel(64, 208).a > 0.99, "Liquid must remain opaque")
		assert(capture.get_pixel(12, 144).a > 0.99, "Ring must remain opaque")
	viewport.free()
	print("Glass alpha 0/0.5/1, opaque liquid and ring PASS")
	quit()
