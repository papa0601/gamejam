extends "res://tests/support/test_case.gd"

## AudioManager (GDD §9-6): 버스 구조, BGM 재생/없을 때 무오류, 로그 보간 DSP·구역 병합, 빔 덕킹, 펜로즈 암전, 디버그 토글.

func run() -> void:
	var root: Window = tree.root
	check(root.has_node("AudioManager"), "AudioManager 오토로드")
	var am = root.get_node("AudioManager")
	var master := AudioServer.get_bus_index(&"Master")
	var world := AudioServer.get_bus_index(&"WorldMix")
	var bgm := AudioServer.get_bus_index(&"BGM")
	var gun := AudioServer.get_bus_index(&"Gravgun")
	check(world > 0 and bgm > 0 and gun > 0, "버스 WorldMix·BGM·Gravgun")
	check_eq(AudioServer.get_bus_send(world), &"Master", "WorldMix → Master")
	check_eq(AudioServer.get_bus_send(bgm), &"WorldMix", "BGM → WorldMix")
	check_eq(AudioServer.get_bus_send(gun), &"Master", "Gravgun → Master")
	check(AudioServer.get_bus_effect_count(master) >= 1, "Master 리미터")
	check_eq(AudioServer.get_bus_effect_count(bgm), 4, "BGM HPF·LPF·Amplify·Reverb")
	check(AudioServer.get_bus_effect(bgm, 0) is AudioEffectHighPassFilter and AudioServer.get_bus_effect(bgm, 1) is AudioEffectLowPassFilter, "BGM 필터 순서")
	check_eq((AudioServer.get_bus_effect(bgm, 0) as AudioEffectFilter).db, AudioEffectFilter.FILTER_24DB, "HPF 24dB/oct")
	check(AudioServer.get_bus_effect(bgm, 2) is AudioEffectAmplify and AudioServer.get_bus_effect(bgm, 3) is AudioEffectReverb, "덕킹 Amplify → Reverb")
	check_eq((AudioServer.get_bus_effect(gun, 0) as AudioEffectFilter).cutoff_hz, 500.0, "Gravgun HPF 500")
	check_eq((AudioServer.get_bus_effect(gun, 1) as AudioEffectFilter).cutoff_hz, 3000.0, "Gravgun LPF 3000")
	var options := SaveService.options.duplicate()
	var auto_save := SaveService.auto_save
	SaveService.auto_save = false
	SaveService.options = SaveService.DEFAULT_OPTIONS.duplicate()
	am.ensure_buses()
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(bgm)), 0.3), "기본 BGM 선형 게인 0.3")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(gun)), 0.8), "기본 SFX 선형 게인 0.8")
	SaveService.set_option("music_volume", 0.42)
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(bgm)), 0.42), "저장 옵션의 사용자 BGM 게인 적용")
	SaveService.options = options
	SaveService.auto_save = auto_save
	am.ensure_buses()
	var has_file := ResourceLoader.exists(GameData.data.audio.bgm_path)
	check_eq(am.bgm_available, has_file, "BGM 파일 유무 반영")
	if has_file:
		check(am.is_bgm_playing(), "BGM 재생 중")
		check_eq(am.bgm_players[0].bus, &"BGM", "재생 BGM은 필터 버스로 출력")
		check(am.bgm_stream.get_length() > GameData.data.audio.bgm_crossfade_seconds * 2.0, "곡 길이 > 크로스페이드 2배(심리스 루프 조건)")

	# BGM 파일이 없을 때: 경고만, 무음으로 계속
	var cfg := AudioConfig.new()
	cfg.bgm_path = "res://assets/audio/__missing_bgm__.mp3"
	var probe: Node = load("res://scripts/core/audio_manager.gd").new()
	probe.config_override = cfg
	root.add_child(probe)
	check(not probe.bgm_available and not probe.is_bgm_playing() and probe.bgm_players.is_empty(), "BGM 없음 → 무음 폴백")
	probe.play_bgm()
	for i in 3:
		await tree.process_frame
	check(not probe.is_bgm_playing(), "BGM 없음 → play_bgm 무시")

	# DSP: 고도·각도·상태 → 목표값 (probe로 계산, 전역 버스에도 쓰므로 끝에 되돌린다)
	var g := GameData.data.gravity
	probe.player_r = g.r_ergo - 100.0
	probe.player_theta = 0.0
	probe._recompute_target(0.0)
	check_eq(probe.target.lpf, 22000.0, "에르고스피어 LPF 22 kHz")
	probe.player_r = g.r_target
	probe._recompute_target(0.0)
	check(absf(probe.target.lpf - 9000.0) < 1.0 and absf(probe.target.hpf - 420.0) < 1.0, "R_TARGET 외곽 강함 LPF 9000 / HPF 420")
	probe.dsp_extreme = true
	probe._recompute_target(0.0)
	check(absf(probe.target.lpf - 6200.0) < 1.0, "극한 LPF 6200")
	probe.dsp_extreme = false
	# 실제 이벤트와 버스 효과를 통해 고도에 따른 보간 결과를 확인한다.
	root.get_node("EventBus").altitude_changed.emit(g.r_ergo, 0.0)
	probe._recompute_target(0.0)
	probe.step_dsp(10.0)
	var hpf := AudioServer.get_bus_effect(bgm, 0) as AudioEffectHighPassFilter
	var lpf := AudioServer.get_bus_effect(bgm, 1) as AudioEffectLowPassFilter
	check(AudioServer.is_bus_effect_enabled(bgm, 0) and AudioServer.is_bus_effect_enabled(bgm, 1), "실제 BGM 필터 활성")
	check(absf(hpf.cutoff_hz - 20.0) < 1.0 and absf(lpf.cutoff_hz - 22000.0) < 1.0, "저고도 실제 BGM 필터")
	root.get_node("EventBus").altitude_changed.emit(g.r_target, 0.0)
	probe._recompute_target(0.0)
	probe.step_dsp(10.0)
	check(absf(hpf.cutoff_hz - 420.0) < 1.0 and absf(lpf.cutoff_hz - 9000.0) < 1.0, "목표 고도 실제 BGM 필터")
	check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(gun)), float(SaveService.options.sfx_volume)), "고도 변경 후 SFX 게인 유지")
	probe.player_theta = deg_to_rad(-60.0)
	probe._recompute_target(0.0)
	check(absf(probe.target.lpf - 3200.0) < 1.0 and probe.target.wet >= 0.34 - 0.001, "L5 min(LPF) 3200·max(wet)")
	probe.player_theta = deg_to_rad(150.0)
	probe._recompute_target(0.0)
	check(absf(probe.target.lpf - 340.0) < 1.0, "L3 LPF 340")
	probe.player_theta = 0.0
	probe._recompute_target(0.0)
	var base_duck: float = probe.target.duck
	probe._on_beam_started(null, &"attract", true)
	probe._recompute_target(0.0)
	check_eq(probe.target.duck, base_duck + GameData.data.audio.beam_duck_db, "빔 덕킹 −3.2 dB(데이터)")
	probe._on_beam_ended(null, &"released")
	root.get_node("EventBus").dive_state_changed.emit(1.0, false, 0.0)
	probe._recompute_target(0.0)
	check(absf(probe.target.lpf - 380.0) < 1.0, "EventBus.dive_state_changed dive_charge 1 → LPF 380 최우선")
	root.get_node("EventBus").dive_state_changed.emit(0.2, true, 0.3)
	probe._recompute_target(0.0)
	check(absf(probe.target.lpf - 380.0) < 1.0, "skim_active 중 응축 최대")
	root.get_node("EventBus").dive_state_changed.emit(0.0, false, 0.0)
	# 로그 보간: 절반 시간이면 로그 공간 중간쯤
	probe.current.lpf = 22000.0
	probe.target.lpf = 220.0
	var k_time := log(2.0) / GameData.data.audio.smooth_speed
	probe.step_dsp(k_time)
	check(absf(probe.current.lpf - sqrt(22000.0 * 220.0)) < 5.0, "주파수 로그 보간(%.1f)" % probe.current.lpf)

	# 펜로즈 암전: −80 dB → 유지 → 0 dB 복귀 (실시간)
	probe.on_hitstop(0.2)
	probe._step_blackout(0.02)
	check(probe.world_mix_db <= -79.0, "암전 0.01s → −80 dB")
	probe._step_blackout(0.2)
	check(probe.world_mix_db <= -79.0, "히트스톱 + 0.06s 유지")
	for i in 60:
		probe._step_blackout(1.0 / 60.0)
	check(probe.world_mix_db > -0.01 and probe.blackout_phase == 0, "0.42s 복귀 → 0 dB")

	# 디버그 바이패스
	probe.dsp_enabled = false
	check(not AudioServer.is_bus_effect_enabled(bgm, 0) and not AudioServer.is_bus_effect_enabled(bgm, 3), "dsp_enabled=false → BGM 효과 바이패스")
	probe.dsp_enabled = true
	check(AudioServer.is_bus_effect_enabled(bgm, 1), "dsp_enabled=true → 복귀")
	probe.queue_free()
	await tree.process_frame
	am._apply_dsp()
