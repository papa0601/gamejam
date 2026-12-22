extends SceneTree

## [singularity2] 병합 스모크: 메인 씬(tina 월드 버퍼 + papa 게임) → 튜토리얼 시작 → 첫 라그랑주 출구(L2, r_target) 도달.
## 실행: Godot --headless --path tina/singularity2 -s res://tests/merge_smoke_test.gd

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

func _run() -> void:
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _frames(10)
	var game = main.get_node("World/WorldView/WorldViewport/GameScene")
	var display = main.get_node("World")
	_check(display.world_size == Vector2i(960, 540), "world buffer fixed 960x540 (got %s, x%d)" % [display.world_size, display.output_scale])
	# [singularity3] 웹: 브라우저 창(정수 배율이 아닌 크기)에서도 화면이 꽉 차고 좌표가 맞아야 한다
	display.fill = true
	for size in [Vector2i(1543, 868), Vector2i(1920, 1080), Vector2i(800, 450)]:
		display.set_output_override(size)
		var shown: Vector2 = Vector2(960, 540) * display.view.scale
		_check((Vector2(size) - shown).abs().x < 2.0 and (Vector2(size) - shown).abs().y < 2.0 and display.viewport.size == Vector2i(960, 540), "web fill %s -> %s" % [size, shown])
		_check(display.buffer_to_screen(display.screen_to_buffer(Vector2(300, 200))).is_equal_approx(Vector2(300, 200)), "web fill coordinates round trip")
	display.fill = false
	display.view.material = null
	display.set_output_override(Vector2i.ZERO)
	_check(ProjectSettings.get_setting("audio/general/default_playback_type.web") == 0, "web audio uses Stream playback (Sample ignores runtime buses)")
	_check(game.has_node("TinaVisualLink"), "tina visual link attached")
	_check(root.get_node("AudioManager").sfx_streams.size() == 11, "AudioManager loaded %d SFX keys" % root.get_node("AudioManager").sfx_streams.size())
	game.sound.prewarm()
	_check(SoundSynth._warm.size() == SoundSynth.LONG_TONES.size() + 3 and game.sound._cache.is_empty(), "long tones prewarmed (%d)" % SoundSynth._warm.size())
	game.sound.play_tone("sawtooth", ChaseTuning.SWELL_TIME, 38.0, 90.0, 0.16)
	game.sound.play_alarm(ChaseTuning.WARN_TIME)
	_check(game.sound._cache.is_empty(), "long tones reuse prewarmed audio")
	# 타이틀 → 아무 키: 입력이 월드 SubViewport로 전달되어 오프닝(튜토리얼)이 시작되어야 한다
	var key := InputEventKey.new()
	key.keycode = KEY_D
	key.physical_keycode = KEY_D
	key.pressed = true
	Input.parse_input_event(key)
	await _frames(5)
	_check(not game.title.shown, "title dismissed by key through world viewport")
	Input.parse_input_event(key)
	await _frames(5)
	key.pressed = false
	Input.parse_input_event(key)
	await _frames(60)
	_check(game.opening.any_key and game.opening.checkpoint != null and not game.opening.learned, "tutorial (opening) running, checkpoint=%s" % game.opening.checkpoint.name)
	# 첫 라그랑주 목표: exitHome(L2)
	var exit_p = game.rings.find_platform("exitHome")
	game._skip_to_flight()
	game.restart()
	await _frames(5)
	_check(exit_p != null and is_equal_approx(exit_p.radius, load("res://scripts/merge/tina_lagrange.gd").target_radius()), "exitHome radius = tina r_target %s" % (exit_p.radius if exit_p else -1.0))
	game.player.respawn(exit_p.angle, exit_p.radius + 4.0)
	var reached := false
	for i in 240:
		await process_frame
		if game.ending.done:
			reached = true
			break
		if not game.player.grounded and game.player.standing_on == null and i % 30 == 29:
			game.player.respawn(exit_p.angle, exit_p.radius + 4.0)
	_check(reached, "L2 exit reached -> ending (standing_on=%s, r=%.0f)" % [game.player.standing_on.name if game.player.standing_on else "none", game.player.radius])
	print("merge_smoke: %s" % ("OK" if fails == 0 else "%d FAIL" % fails))
	quit(1 if fails > 0 else 0)
