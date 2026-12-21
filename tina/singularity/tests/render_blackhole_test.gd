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
	check_eq(hole.core.scale, Vector2.ONE, "코어는 논리 픽셀 크기로 표시")
	for i in hole.FRAME_COUNT:
		var frame: Texture2D = hole.core.sprite_frames.get_frame_texture(&"default", i)
		var diameter := roundi(hole.horizon_px * 2.0)
		check_eq(frame.get_image().get_used_rect().size, Vector2i(diameter, diameter), "실제 알파 코어 지름 = 지평선 지름 (프레임 %d)" % i)
	check_eq(hole.horizon_px, WorldScale.px_data(GameData.data).gravity.r_event_horizon, "렌더/물리 동일 반경")
	check(not hole.tint.color.is_equal_approx(hole.tint_for(PI)), "L2 틴트 ≠ L3 암전")
	player.set_physics_process(false)
	for r in [GameData.data.gravity.r_start, 2600.0]:
		player.place_at_polar(r, 0.0)
		display.on_altitude_changed(r, 0.0)
		for i in 3:
			await RenderingServer.frame_post_draw
		var buffer := viewport.get_texture().get_image()
		buffer.convert(Image.FORMAT_RGBA8)
		var size := buffer.get_size()
		for corner in [Vector2i.ZERO, Vector2i(size.x - 1, 0), Vector2i(0, size.y - 1), size - Vector2i.ONE]:
			var color := buffer.get_pixelv(corner)
			var neutral := absf(color.r - color.g) < 0.01 and absf(color.g - color.b) < 0.01
			check(color.a > 0.99 and not neutral, "nebula 가장자리 %s, 버퍼 %s" % [corner, size])
	main.queue_free()
	await tree.process_frame
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)
