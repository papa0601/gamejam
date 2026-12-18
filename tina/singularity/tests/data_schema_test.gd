extends "res://tests/support/test_case.gd"

## 실제 res://data가 검사를 통과하고 GDD 초기값을 담고 있는지.

func run() -> void:
	var data := GameDataLoader.load_from("res://data")
	check(data.is_valid(), "데이터 검사 오류 없음: %s" % [data.errors])
	var g := data.gravity
	check_eq(g.r_event_horizon, 540.0, "R_EH")
	check_eq(g.r_ergo, 1080.0, "R_ERGO")
	check_eq(g.r_target, 2920.0, "R_TARGET")
	check_eq(g.r_lower_band_end, 1350.0, "하층부 끝")
	check_eq(g.r_middle_band_end, 2250.0, "중층부 끝")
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
	check_eq(p.full_reach, 1080.0, "FULL_REACH")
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
