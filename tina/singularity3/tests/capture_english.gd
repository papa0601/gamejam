extends SceneTree

## [singularity3] 확인용 캡처: 영어 화면(타이틀·설정·크레딧·자막·2막 HUD·결말)을 user://english_*.png로 저장한다. 창이 필요하다.
## 실행: Godot --windowed --position 6000,0 --path tina/singularity3 -s res://tests/capture_english.gd

func _initialize() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = current_scene.get_node("World/WorldView/WorldViewport").get_texture().get_image()
	img.save_png("user://english_%s.png" % name)
	print("saved ", name)

func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(960, 540))
	DisplayServer.window_set_position(Vector2i(6000, 0))
	root.get_node("SaveService").use_path("user://test/capture.json", false)
	root.get_node("LanguageSettings").choose("en")
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(240)
	var game: Node = main.get_node("World/WorldView/WorldViewport/GameScene")
	await _shot("title")
	game.credits.open()
	await _frames(5)
	await _shot("credits")
	game.credits.close()
	await _frames(3)
	game.settings.open(true)
	await _frames(5)
	await _shot("settings")
	game.settings.close()
	game.title.start()
	await _frames(150)
	await _shot("opening")
	game._skip_to_flight()
	game.restart()
	await _frames(30)
	game.captions.show_caption(Captions.CAPTIONS["skyport"])
	game.logs.say(LogData.LOGS[3])
	await _frames(60)
	await _shot("flight")
	# 2막: 관리자 권한이 있는 쪽이 문구가 가장 길다
	game.lab.found = true
	game.act2.begin_from_exit(EndingsData.ENDINGS[3])
	for i in 1200:
		await process_frame
		if game.act2.active and not game.act2.entering:
			break
	await _frames(500)
	await _shot("act2")
	var hud = game.act2.hud
	hud.log_queue.clear()
	hud.log_left = 0.0
	hud.say(String(Act2Map.LOGS["launch_base"]["title"]), Act2Map.LOGS["launch_base"]["lines"])
	game.captions.show_caption(Captions.CAPTIONS["r2T2"])
	await _frames(110)
	await _shot("act2_log")
	game.act2._finish("anchor")
	await _frames(240)
	await _shot("ending")
	quit(0)
