extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main: Node2D = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://tutorial_render.json"
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main.dialogue_presentation.bubble.click_advance()
	await _capture("tutorial_1x")
	root.size = Vector2i(3840, 2160)
	await _capture("tutorial_2x")
	main.free()
	quit()

func _capture(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png("res://.godot_test_data/%s.png" % name) != OK:
		push_error("튜토리얼 렌더 캡처 실패: %s" % name)
		quit(1)
