extends "res://tests/support/test_case.gd"

## GPU: 블랙홀(코어·광원·흡입 입자·θ 틴트)과 nebula 가장자리 채움을 main.tscn에서 확인한다.
## 실행: <godot_console> --path tina/singularity --resolution 1920x1080 --script res://tests/run_tests.gd -- --filter=render_blackhole

func requires_gpu() -> bool:
	return true

func run() -> void:
	var root: Window = tree.root
	var save = root.get_node("SaveService")
	save.use_path("user://test/render_blackhole.json")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await tree.process_frame
	var display: WorldDisplay = main.get_node("%World")
	var viewport := main.get_node("%WorldViewport") as SubViewport
	var hole := main.get_node("%BlackHole") as Node2D
	var player := main.get_node("%Player")
	check(hole != null and hole.get_viewport() == viewport, "BlackHole은 월드 버퍼 안 원점")
	check_eq(hole.core.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "코어 Nearest")
	check(absf(hole.core.scale.x * hole.CORE_PX * 0.5 - hole.horizon_px) < 0.5, "코어 반경 = 지평선 반경 %.1f" % hole.horizon_px)
	check(not hole.tint.color.is_equal_approx(hole.tint_for(PI)), "L2 틴트 ≠ L3 암전")
	player.place_at_polar(hole.horizon_px * 1.8, 0.0)
	for tactical in [false, true]:
		display.set_tactical(tactical)
		display.on_altitude_changed(hole.horizon_px * 1.8, 0.0)
		for i in 4:
			await RenderingServer.frame_post_draw
		var buffer := viewport.get_texture().get_image()
		buffer.convert(Image.FORMAT_RGBA8)
		var size := buffer.get_size()
		for corner in [Vector2i.ZERO, Vector2i(size.x - 1, 0), Vector2i(0, size.y - 1), size - Vector2i.ONE]:
			var c := buffer.get_pixelv(corner)
			var neutral := absf(c.r - c.g) < 0.01 and absf(c.g - c.b) < 0.01 # 기본 클리어 회색이면 실패
			check(c.a > 0.99 and not neutral, "nebula가 가장자리 %s까지 채움 (버퍼 %s, tactical=%s, %s)" % [corner, size, tactical, c])
		buffer.save_png(output_path("render_blackhole_tactical_%s.png" % tactical))
	main.queue_free()
	await tree.process_frame
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)
