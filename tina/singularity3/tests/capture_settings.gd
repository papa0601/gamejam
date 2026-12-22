extends SceneTree

## [singularity3] 확인용 캡처: 타이틀(설정 버튼)과 설정창을 user://capture_*.png로 저장한다. 창이 필요하다(헤드리스 불가).
## 실행: Godot --windowed --position 6000,0 --path tina/singularity3 -s res://tests/capture_settings.gd

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = current_scene.get_node("World/WorldView/WorldViewport").get_texture().get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	img.save_png("user://capture_%s.png" % name)
	print("saved ", ProjectSettings.globalize_path("user://capture_%s.png" % name), " ", img.get_size())

func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	DisplayServer.window_set_position(Vector2i(6000, 0)) # 화면 밖: 사용 중인 화면·입력을 방해하지 않게
	root.get_node("SaveService").use_path("user://test/capture.json", false)
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(240)
	await _shot("title")
	var game: Node = main.get_node("World/WorldView/WorldViewport/GameScene")
	game.credits.open()
	await _frames(5)
	await _shot("credits")
	game.credits.close()
	await _frames(3)
	game.settings.open(true)
	await _frames(5)
	await _shot("settings")
	# 버튼 상태 견본: 마우스 올림·눌림·켜짐·비활성을 한 장에
	var menu = game.settings
	menu.main_button.disabled = false
	menu.main_button.add_theme_stylebox_override("normal", menu.main_button.get_theme_stylebox("hover"))
	menu.close_button.add_theme_stylebox_override("normal", menu.close_button.get_theme_stylebox("pressed"))
	menu.sliders[&"Master"].value = 0.0
	menu.fullscreen_button.set_pressed_no_signal(true)
	menu.fullscreen_button.icon = PixelUi.lamp(true)
	menu.fullscreen_button.text = "켜짐"
	await _frames(5)
	await _shot("states")
	quit(0)
