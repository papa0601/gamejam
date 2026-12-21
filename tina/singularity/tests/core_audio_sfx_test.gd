extends "res://tests/support/test_case.gd"

## AudioManager 효과음 WAV: EventBus 신호마다 맞는 스트림이 걸리는지, 다이빙 라이저 시작·유예 후 정지, 펜로즈 충격음 지연.

func _expect(am: Node, key: StringName, file: String, label: String) -> void:
	check_eq(am.last_sfx, key, label + " → " + String(key))
	var stream: AudioStream = am.last_sfx_stream
	check(stream != null and stream.resource_path.get_file() == file, label + " 스트림 " + file)

func run() -> void:
	var am = tree.root.get_node("AudioManager")
	check(AudioServer.get_bus_index(&"Sfx") > 0, "Sfx 버스")
	check_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(&"Sfx")), &"Master", "Sfx → Master")
	for key in am.SFX_FILES:
		check(am.sfx_streams.has(key), "효과음 로드 " + String(key))
	am._on_run_restarted()
	EventBus.player_jumped.emit(null, 1.0, false, false)
	_expect(am, &"jump", "sfx_jump_1.wav", "player_jumped")
	EventBus.player_jumped.emit(null, 1.0, false, false)
	_expect(am, &"jump", "sfx_jump_2.wav", "player_jumped 번갈아")
	EventBus.player_landed.emit(null, &"light", 10.0)
	_expect(am, &"land", "sfx_land_1.wav", "player_landed")
	EventBus.platforms_fused.emit(null, 1, 2)
	_expect(am, &"fusion", "sfx_fusion.wav", "platforms_fused")
	EventBus.penrose_debris_picked.emit(null, 1.0)
	_expect(am, &"pickup", "sfx_pickup.wav", "penrose_debris_picked")
	am.last_sfx = &""
	EventBus.item_picked.emit(&"gravity_gun")
	_expect(am, &"pickup", "sfx_pickup.wav", "item_picked")
	EventBus.beam_ended.emit(null, &"released")
	check(am.last_sfx != &"overheat", "beam_ended(released)는 과열음 아님")
	EventBus.beam_ended.emit(null, &"overheat")
	_expect(am, &"overheat", "sfx_overheat.wav", "beam_ended(overheat)")
	EventBus.log_buoy_read.emit(&"log_01")
	_expect(am, &"radio", "sfx_radio.wav", "log_buoy_read")
	EventBus.ending_triggered.emit(&"ending_l2", "L2")
	_expect(am, &"ending", "sfx_ending_chord.wav", "ending_triggered")
	EventBus.platform_shattered.emit(null)
	_expect(am, &"shatter", "sfx_shatter.wav", "platform_shattered")
	EventBus.penrose_leap_fired.emit(&"push", 0.2, Vector2.ZERO)
	_expect(am, &"penrose_push", "sfx_penrose_push_1.wav", "penrose_leap_fired(push)")
	# 펜로즈: 히트스톱이 먼저 오고, 충격음은 히트스톱이 풀릴 때
	EventBus.hitstop_requested.emit(0.2)
	EventBus.penrose_leap_fired.emit(&"penrose", 0.8, Vector2.ZERO)
	check(am.last_sfx != &"penrose_blackout", "펜로즈 충격음은 히트스톱 중엔 대기")
	am._step_sfx(0.1)
	check(am.last_sfx != &"penrose_blackout", "히트스톱 절반: 아직 대기")
	am._step_sfx(0.11)
	_expect(am, &"penrose_blackout", "sfx_penrose_blackout_1.wav", "히트스톱 해제")
	# 다이빙 라이저: 접근 시작 → 유예 중 유지 → 유예 끝나면 정지, 응축 0 전엔 재시작 안 함
	EventBus.dive_state_changed.emit(0.3, false, 0.0)
	check(am.riser_active, "dive_charge > 0 → 라이저 시작")
	_expect(am, &"dive_riser", "sfx_dive_riser.wav", "dive_state_changed")
	EventBus.dive_state_changed.emit(1.0, true, 0.5)
	check(am.riser_active, "유예 중 라이저 유지")
	EventBus.dive_state_changed.emit(0.6, false, 0.0)
	check(not am.riser_active, "유예 끝 → 라이저 정지")
	EventBus.dive_state_changed.emit(0.7, false, 0.0)
	check(not am.riser_active, "응축 0 전에는 다시 틀지 않음")
	EventBus.dive_state_changed.emit(0.0, false, 0.0)
	EventBus.dive_state_changed.emit(0.2, false, 0.0)
	check(am.riser_active, "응축 0 이후 재접근 → 다시 시작")
	am._on_run_restarted()
	check(not am.riser_active, "재시작 → 라이저 정지")
	for p in am.sfx_players.values():
		p.stop()
