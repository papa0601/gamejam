extends SceneTree

## [singularity3] 확인용 캡처: 타이틀(설정 버튼)과 설정창을 user://capture_*.png로 저장한다. 창이 필요하다(헤드리스 불가).
## 실행: Godot --path tina/singularity3 --windowed -s res://tests/capture_settings.gd

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("user://capture_%s.png" % name)
	print("saved ", ProjectSettings.globalize_path("user://capture_%s.png" % name), " ", img.get_size())

func _run() -> void:
	root.get_node("SaveService").use_path("user://test/capture.json", false)
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(240)
	await _shot("title")
	var game: Node = main.get_node("World/WorldView/WorldViewport/GameScene")
	game.settings.open(true)
	await _frames(5)
	await _shot("settings")
	quit(0)
