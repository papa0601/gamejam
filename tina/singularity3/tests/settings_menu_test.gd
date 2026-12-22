extends SceneTree

## [singularity3] 설정창·오디오 볼륨 구조·발판 배치 노드 검사.
## 실행: Godot --headless --fixed-fps 60 --path tina/singularity3 -s res://tests/settings_menu_test.gd
## 저장은 user://test/settings_menu.json(실제 저장 파일을 건드리지 않음).

var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _key(code: Key) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		Input.parse_input_event(k)
	await _frames(3)

func _bus(name: StringName) -> int:
	return AudioServer.get_bus_index(name)

func _send(name: StringName) -> StringName:
	return AudioServer.get_bus_send(_bus(name))

func _game() -> Node:
	return current_scene.get_node("World/WorldView/WorldViewport/GameScene")

func _run() -> void:
	var save: Node = root.get_node("SaveService")
	save.use_path("user://test/settings_menu.json", false)
	var settings_api: Node = root.get_node("AudioSettings")

	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(10)
	var game: Node = _game()

	# ── 오디오 버스 구조 ──
	for b in [&"Music", &"Effects", &"WorldMix", &"BGM", &"Sfx", &"Gravgun", &"Ambience"]:
		_check(_bus(b) >= 0, "bus %s exists" % b)
	_check(_send(&"Music") == &"Master" and _send(&"Effects") == &"Master", "categories send to Master")
	_check(_send(&"WorldMix") == &"Music" and _send(&"BGM") == &"WorldMix", "BGM → WorldMix → Music")
	_check(_send(&"Ambience") == &"Music", "Ambience → Music")
	_check(_send(&"Sfx") == &"Effects" and _send(&"Gravgun") == &"Effects", "Sfx·Gravgun → Effects")
	_check(_bus(&"Music") < _bus(&"WorldMix") and _bus(&"Effects") < _bus(&"Sfx") and _bus(&"Music") < _bus(&"Ambience"),
		"category buses come before their children (sends only go to earlier buses)")
	var synth_bus: StringName = game.sound._players[0].bus
	_check(synth_bus == &"Effects", "papa SoundSynth plays on Effects (got %s)" % synth_bus)

	settings_api.set_volume(&"Music", 0.5)
	_check(absf(AudioServer.get_bus_volume_db(_bus(&"Music")) - linear_to_db(0.5)) < 0.01, "music 50%% → Music bus %.1f dB" % AudioServer.get_bus_volume_db(_bus(&"Music")))
	_check(is_equal_approx(float(save.options["music_volume"]), 0.5), "music volume saved")
	_check(is_zero_approx(AudioServer.get_bus_volume_db(_bus(&"BGM"))), "BGM DSP bus stays 0 dB (user gain lives on Music)")
	settings_api.set_volume(&"Effects", 0.0)
	_check(AudioServer.is_bus_mute(_bus(&"Effects")), "sfx 0% mutes Effects")
	settings_api.set_volume(&"Effects", 0.8)
	_check(not AudioServer.is_bus_mute(_bus(&"Effects")), "sfx 80% unmutes Effects")
	settings_api.set_volume(&"Master", 0.7)
	_check(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.7)) < 0.01, "master 70% → Master bus")

	# ── 발판 표현: 노드 1개 배치 ──
	_check(game.platform_batch.get_script().resource_path.ends_with("sprite_batch.gd") and game.junk.batch.get_script() == game.platform_batch.get_script(), "platforms and junk draw through SpriteBatch")
	_check(game.world.get_child_count() < 600, "world children %d (< 600, was 2476)" % game.world.get_child_count())

	# ── 타이틀: 설정 버튼, Esc로 열고 닫기 ──
	var menu = game.settings
	await _frames(150) # 타이틀 글자가 나타날 때까지
	_check(menu.title_button.visible, "title shows 설정 button")
	await _key(KEY_ESCAPE)
	_check(menu.is_open and paused, "Esc on title opens settings and pauses")
	_check(game.title.shown, "Esc did not start the game")
	_check(menu.main_button.disabled, "main-screen button disabled on title")
	var clock_before: float = game.clock
	await _frames(20)
	_check(is_equal_approx(game.clock, clock_before), "game clock frozen while settings open")
	await _key(KEY_ESCAPE)
	_check(not menu.is_open and not paused, "Esc closes settings and unpauses")
	_check(game.title.shown, "still on title after closing")

	menu.title_button.pressed.emit()
	await _frames(2)
	_check(menu.is_open, "title 설정 button opens settings")
	menu.close_button.pressed.emit()
	await _frames(2)
	_check(not menu.is_open and game.title.shown, "닫기 closes, title stays")

	# ── 타이틀: 크레딧 ──
	var credits = game.credits
	await _frames(2)
	_check(credits.title_button.visible and credits.title_button.position.y >= menu.title_button.position.y + menu.title_button.size.y, "크레딧 button sits below 설정")
	credits.title_button.pressed.emit()
	await _frames(2)
	_check(credits.is_open and paused and not game.title.name_label.visible, "크레딧 opens, pauses and hides title text")
	var words: Array = credits.list.get_children().map(func(l: Label) -> String: return l.text)
	_check(words == ["커 블랙홀 - 탈출", "skyblue_papa", "먼 궤도 - 360도 맵", "PLaTiNa", "에르고 링 - 스토리", "ddakddaguri27"], "credits text %s" % [words])
	credits.back_button.pressed.emit()
	await _frames(3)
	_check(not credits.is_open and not paused and game.title.shown and game.title.name_label.visible and menu.title_button.visible, "메인 화면 returns to title")
	credits.open()
	await _key(KEY_ESCAPE)
	_check(not credits.is_open and not menu.is_open and game.title.shown, "Esc closes credits only")
	await _key(KEY_ESCAPE)
	_check(menu.is_open and not credits.title_button.visible, "크레딧 button hidden while settings open")
	await _key(KEY_ESCAPE)

	# ── 게임 중: Esc → 메인 화면 ──
	await _key(KEY_D)
	_check(not game.title.shown, "any key starts the game")
	await _frames(30)
	await _key(KEY_ESCAPE)
	_check(menu.is_open and not menu.main_button.disabled, "in-game Esc opens settings with main-screen button enabled")
	menu.main_button.pressed.emit()
	await _frames(10)
	_check(not paused, "tree unpaused after returning to main")
	var fresh: Node = _game()
	_check(fresh != game and fresh.title.shown, "main-screen button reloads to title")
	_check(absf(AudioServer.get_bus_volume_db(_bus(&"Music")) - linear_to_db(0.5)) < 0.01, "volumes survive returning to main")

	print("settings_menu: %s" % ("OK" if fails == 0 else "FAILS %d" % fails))
	save.delete_save()
	quit(1 if fails > 0 else 0)
