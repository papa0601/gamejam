extends "res://tests/support/test_case.gd"

## 디버그 씬: 본 게임 씬 재사용, 전용 저장 경로, 정상 명령으로 엔딩 분기.

func run() -> void:
	var root: Window = tree.root
	var save = root.get_node("SaveService")
	var debug: Node = load("res://scenes/debug/debug.tscn").instantiate()
	root.add_child(debug)
	await tree.process_frame
	check_eq(save.save_path, "user://debug/progress.json", "디버그 전용 저장 경로")
	check(debug.get_node("Main").scene_file_path == "res://scenes/main.tscn", "본 게임 씬 인스턴스")
	save.delete_save()
	var main = debug.get_node("Main")
	main.trigger_ending("L4")
	check(save.is_ending_unlocked(&"ending_l4"), "디버그 명령으로 L4 엔딩")
	debug._place(main.get_node("%Player"), 1800.0, 0.5)
	await tree.process_frame
	check(debug.get_node("%Info").text.contains("r 1800"), "디버그 정보에 고도 표시")
	save.delete_save()
	debug.queue_free()
	await tree.process_frame
	save.use_path(save.DEFAULT_SAVE_PATH)
