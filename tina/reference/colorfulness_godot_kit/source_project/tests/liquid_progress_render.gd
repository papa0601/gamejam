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
	main.get_node("SaveSystem").save_path = "res://.godot/liquid_%d.json" % Time.get_ticks_usec()
	viewport.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.save_system.is_ready = false
	var bars := [main.get_node("CanvasLayer/Canvas/CohesionBar/ProgressBar"), main.get_node("CanvasLayer/Canvas/CohesionBar/CollectionBar")]
	assert(bars[0].material != bars[1].material)
	for bar in bars:
		bar.material.set_shader_parameter("animation_speed", 0.0)
		assert(bar.fill_mode == ProgressBar.FILL_BOTTOM_TO_TOP)
		assert(bar.global_position == bar.global_position.snapped(Vector2(4, 4)))
		assert(bar.size == bar.size.snapped(Vector2(4, 4)))
	var empty_images: Array[Image] = []
	var full_images: Array[Image] = []
	for progress in [0.0, 0.5, 1.0]:
		for bar in bars:
			bar.value = lerpf(bar.min_value, bar.max_value, progress)
			assert(is_equal_approx(bar.material.get_shader_parameter("fill_per"), progress))
		var capture := await _capture(viewport)
		capture.save_png("res://.godot/liquid_%d.png" % roundi(progress * 100))
		for i in bars.size():
			var bar: ProgressBar = bars[i]
			var region := capture.get_region(Rect2i(Vector2i(bar.global_position), Vector2i(bar.size)))
			for y in range(0, region.get_height(), 4):
				for x in range(0, region.get_width(), 4):
					var expected := region.get_pixel(x, y)
					for dy in 4:
						for dx in 4:
							assert(region.get_pixel(x + dx, y + dy).is_equal_approx(expected), "UI must render exact 4px blocks")
			if progress == 0.0:
				empty_images.append(region)
			if progress == 1.0:
				full_images.append(region)
			if progress == 0.5:
				assert(region.get_pixel(region.get_width()/2, region.get_height()/4) == empty_images[i].get_pixel(region.get_width()/2, region.get_height()/4))
				assert(region.get_pixel(region.get_width()/2, region.get_height()*3/4) != empty_images[i].get_pixel(region.get_width()/2, region.get_height()*3/4))
	for i in bars.size():
		assert(empty_images[i].get_data() != full_images[i].get_data())
	for bar in bars:
		bar.value = bar.max_value * 0.5
	var glowing := await _capture(viewport)
	for bar in bars:
		bar.material.set_shader_parameter("glow_range", 0.0)
	var no_halo := await _capture(viewport)
	for bar in bars:
		var outside := Vector2i(bar.global_position) + Vector2i(-8, int(bar.size.y * 0.75))
		assert(glowing.get_pixelv(outside) != no_halo.get_pixelv(outside), "Glow must extend beyond the bar")
		bar.material.set_shader_parameter("glow_range", 16.0)
	bars[0]._on_cohesion_changed(500, 1000)
	bars[0]._process(10.0)
	assert(is_equal_approx(bars[0].material.get_shader_parameter("fill_per"), 0.5))
	var timer := Timer.new()
	main.add_child(timer)
	timer.start(10.0)
	bars[1].set_timer(timer)
	bars[1]._process(0.0)
	assert(bars[1].value < 1.0)
	timer.stop()
	bars[1]._process(0.0)
	assert(bars[1].value == 0.0)
	main.free()
	print("Liquid UI 0/50/100%, vertical direction, 4px raster, independent materials and state binding PASS")
	quit()
