extends SceneTree

var failed := false

## 실제 렌더러에서 1배·2배·확장 화면과 긴 대사의 픽셀 배치/텍스트를 캡처합니다.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://dialogue_render_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var ui: DialoguePresentation = main.dialogue_presentation
	var line := DialogueLine.new()
	line.speaker_id = &"lumi"
	line.text = "에테르를 모으면 응집도가 올라가요. 기억 파편의 조사를 마치면 복원 완료!"
	ui.show_line(line, {"context_id": &"lumi"}, 100)
	ui.bubble.click_advance()
	await _capture("dialogue_lumi", ui)
	line.speaker_id = &"terra_trader"
	line.text = "테라에 오신 것을 환영합니다.\n교환소는 준비 중이에요."
	ui.show_line(line, {"context_id": &"terra_trader", "npc_id": &"terra_trader"}, 101)
	ui.bubble.click_advance()
	await _capture("dialogue_npc", ui)
	line.speaker_id = &"lumi"
	line.text = "에테르·응집도·복원 완료. ".repeat(600)
	ui.show_line(line, {"context_id": &"lumi"}, 102)
	ui.bubble.click_advance()
	await _capture("dialogue_long", ui)
	root.size = Vector2i(2400, 1200)
	ui.bubble.step(0)
	ui.bubble.click_advance()
	await _capture("dialogue_expanded", ui)
	root.size = Vector2i(3840, 2160)
	line.text = "에테르·응집도·복원 완료"
	ui.show_line(line, {"context_id": &"lumi"}, 103)
	ui.bubble.click_advance()
	await _capture("dialogue_integer_2x", ui)
	main.free()
	if not failed:
		print("Dialogue render captures: 1x, NPC anchor, long paging, expanded, 2x PASS")
	quit(1 if failed else 0)

func _capture(filename: String, ui: DialoguePresentation) -> void:
	for i in 4:
		await process_frame
	ui._update_positions()
	await process_frame
	await RenderingServer.frame_post_draw
	var bubble := ui.bubble
	_check(bubble.size.x <= 480, "Maximum width")
	_check(bubble.get_rect().end.x <= root.get_visible_rect().size.x, "Viewport right boundary")
	_check(bubble.get_rect().end.y <= root.get_visible_rect().size.y, "%s: bubble=%s preferred=%s viewport=%s body=%s content_height=%s" % [filename, bubble.get_rect(), bubble.preferred_size, root.get_visible_rect(), bubble.body.size, bubble.body.get_content_height()])
	for value in [bubble.position.x, bubble.position.y, bubble.size.x, bubble.size.y]:
		_check(is_zero_approx(fmod(value, 4.0)), "Bubble must use 4px grid: %s" % bubble.get_rect())
	var image := root.get_texture().get_image()
	_check(image != null and not image.is_empty(), "Rendered image")
	image.save_png("res://.godot_test_data/%s.png" % filename)

func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)
