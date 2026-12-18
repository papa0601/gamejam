extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://presentation_render_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	main._open_memory_restore()
	await capture("quest_over_memory_1x", 1)
	main._open_map()
	await capture("quest_over_map_1x", 1)
	root.size = Vector2i(3840, 2160)
	await capture("quest_over_map_2x", 2)
	main.free()
	print("Quest overlay rendered over memory/map at 1x and map at 2x PASS")
	quit()

func capture(name: String, scale_factor: int) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("안내 렌더 이미지 없음")
		quit(1)
		return
	# 안내 내부의 빈 픽셀이 불투명 배경색이면 하위 패널·지도가 비치지 않습니다.
	var pixel := image.get_pixel(688 * scale_factor, 276 * scale_factor)
	if not pixel.is_equal_approx(Color("101827")):
		push_error("안내 배경이 다른 UI에 가려짐: %s %s" % [name, pixel])
		quit(1)
	image.save_png("res://.godot_test_data/%s.png" % name)
