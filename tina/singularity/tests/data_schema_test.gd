extends "res://tests/support/test_case.gd"

## 실제 res://data가 검사를 통과하고 GDD 초기값을 담고 있는지.

func run() -> void:
	var data := GameDataLoader.load_from("res://data")
	check(data.is_valid(), "데이터 검사 오류 없음: %s" % [data.errors])
	var g := data.gravity
	check_eq(g.r_event_horizon, 1012.8, "R_EH")
	check_eq(g.r_ergo, 1552.8, "R_ERGO")
	# R_TARGET 값은 physics 소유(GDD §9-1 상향). 여기서는 구조만 본다: 상층부 위, R_MAX 아래, 엔딩 중심 = R_TARGET
	check(g.r_target > g.r_middle_band_end and g.r_target < g.r_max, "R_TARGET이 중층부 끝과 R_MAX 사이(%s)" % g.r_target)
	check_eq(g.r_target, 10000.0, "R_TARGET 10000 (GDD §9-1 개정)")
	for row in data.endings:
		check_eq(row.r, g.r_target, "%s 엔딩 중심 반경 = R_TARGET" % row.lagrange_id)
	check(data.physics != null and data.physics.validate().is_empty(), "physics_tuning 로드·검사")
	# 오디오·튜토리얼 데이터(§9-2, §9-6)
	check(data.audio != null and data.tutorial != null, "audio_config·tutorial_tuning 로드")
	for state in DataValidator.AUDIO_STATES_REQUIRED:
		check(data.audio_states.has(StringName(state)), "DSP 상태 %s" % state)
	check_eq(data.audio_states[&"l5"].get("lpf_extreme", -1.0), 1900.0, "L5 LPF 극한 1900 Hz")
	check(not data.audio_states[&"l4"].has("lpf_strong"), "빈 칸 = 유지(L4 LPF 키 없음)")
	check_eq(data.audio.beam_duck_db, -3.2, "빔 덕킹 −3.2 dB")
	check_eq(data.audio.bgm_crossfade_seconds, 1.8, "BGM 크로스페이드 1.8s")
	check(data.tutorial_course.size() >= 4, "튜토리얼 코스 행")
	check_eq(g.r_lower_band_end, 1822.8, "하층부 끝")
	check_eq(g.r_middle_band_end, 2722.8, "중층부 끝")
	check_eq(data.jump.min_jump_efficiency, 0.68, "점프 하한 68%")
	check_eq(data.jump.elastic_window, 0.25, "탄성 0.25s")
	check_eq(data.beam.sticky_lock_time, 0.14, "락온 유예 0.14s")
	check_eq(data.beam.tether_break_multiplier, 1.25, "테더 1.25x")
	check_eq(data.beam.light_range_multiplier, 1.35, "경량 사거리 1.35x")
	check_eq(data.beam.ground_recoil_percent, 0.0, "접지 반동 0%")
	check_eq(data.recoil_shares(&"light"), Vector2(0.85, 0.15), "경량 85:15")
	check_eq(data.recoil_shares(&"medium"), Vector2(0.5, 0.5), "중량 50:50")
	check_eq(data.recoil_shares(&"heavy"), Vector2(0.1, 0.9), "고중량 10:90")
	check_eq(data.mass_classes[&"light"].beam_range_multiplier, 1.35, "mass_balance 경량 사거리 1.35")
	# papa tuning.js 값
	var p := data.penrose
	check_eq(p.ergo_radius, 450.0, "ERGO_RADIUS")
	check_eq(p.full_drop, 520.0, "FULL_DROP")
	# FULL_REACH·WEAK_REACH 값은 physics 소유(2026-12-19 표면 기준 770/150으로 개정, physics_penrose_test가 값 검사). 여기서는 구조만
	check(p.full_reach > p.weak_reach and p.weak_reach > 0.0, "FULL_REACH > WEAK_REACH > 0 (%s, %s)" % [p.full_reach, p.weak_reach])
	check_eq(p.full_reach, 770.0, "FULL_REACH 770 (physics 2차 개정)")
	check_eq(p.release_steps, 10, "RELEASE_STEPS")
	check_eq(p.hit_stop_strong, 0.12, "HIT_STOP[1]")
	# 개수
	check_eq(data.platform_types.size(), 6, "발판 6종")
	check_eq(data.endings.size(), 4, "엔딩 4개")
	check_eq(data.logs.size(), 8, "통신 로그 8개")
	check_eq(data.platform_types[&"shelter"].gimmick, PlatformTypeDef.Gimmick.SHELTER, "쉘터 기믹")
	check_eq(data.platform_types[&"anchor"].mass_class, &"heavy", "앵커 = heavy")
	var l3 := data.get_ending_by_lagrange("L3")
	check_eq(l3.radar_hidden_label, "???", "L3 숨김 라벨")
	check_eq(l3.radar_label, "L3//NOMAD", "L3 해소 라벨")
	check_eq(data.logs[0].log_id, "log_01", "로그 sequence 정렬")
	check(String(data.get_ending(&"ending_l2").body).contains("\"설비 노후화\""), "CSV 따옴표 이스케이프")
