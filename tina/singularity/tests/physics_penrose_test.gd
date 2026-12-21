extends "res://tests/support/test_case.gd"

## 펜로즈 부스터 규칙(GDD §9-3, papa Godot 4.8판 → 런타임 px): 반경 배율 (R_ERGO-R_EH)/ERGO_WIDTH, 캐릭터 배율 25/33,
## 세기 단조성, 정점 목표(표면 기준 + MAX_LIFT), 밀기(경량 1.0x/중량 1.6x), 다이빙 슬로우, 유예 세기, 히트스톱 임계, sim/raw 분리.

func run() -> void:
	var data := WorldScale.px_data(GameData.data)
	var k := WorldScale.px_per_unit
	var gdd_rules := PenroseRules.from_data(GameData.data.penrose, GameData.data.gravity)
	var s_gdd := 540.0 / 140.0
	check_eq(gdd_rules.scale, s_gdd, "GDD 데이터 기준 배율 = (1552.8-1012.8)/140")
	var rules := PenroseRules.from_data(data.penrose, data.gravity)
	var sp := s_gdd * k
	check_eq(rules.scale, sp, "px 배율 = 3.857k")
	check_eq(rules.ergo_radius, data.gravity.r_ergo, "에르고 반경 = R_ERGO px")
	check_eq(rules.hole, data.gravity.r_event_horizon, "블랙홀 표면 = R_EH px")
	check_eq(rules.full_drop, 520.0 * sp, "FULL_DROP 520 x s")
	check_eq(rules.weak_reach, 150.0 * sp, "WEAK_REACH 150 x s (표면 기준)")
	check_eq(rules.full_reach, 770.0 * sp, "FULL_REACH 770 x s (표면 기준)")
	check_eq(rules.max_lift, 2.0, "MAX_LIFT 2")
	check_eq(rules.push_speed, 250.0 * sp, "PUSH_SPEED 250 x s")
	check_eq(rules.slow_gap, 70.0 * sp, "SLOW_GAP 70 x s (≈270 GDD)")
	check_eq(rules.preview_steps, 280, "PREVIEW_STEPS 280")
	check_eq(rules.hover, 28.0 * data.penrose.character_scale, "HOVER 28 × 캐릭터 환산")
	check_eq(rules.pickup_distance, 32.0 * data.penrose.character_scale, "PICKUP 32 × 캐릭터 환산")
	check_eq(rules.debris_radius, 8.0, "경량 잔해 반경 8px (그림 17px 폭)")
	check(rules.hover - rules.debris_radius > 0.0, "떠 있는 잔해 아래 끝이 발판 위")
	check_eq(rules.closeness_curve, 1.5, "CLOSENESS_CURVE 그대로")
	check(data.penrose.validate().is_empty(), "penrose_tuning 검사 통과")

	# 가까움: 에르고 가장자리 0, 표면 1, 단조 (4.8판 1 - (d - hole)/ERGO_WIDTH 와 같은 식)
	check_eq(rules.closeness(rules.ergo_radius), 0.0, "가까움 가장자리 0")
	check_eq(rules.closeness(rules.hole), 1.0, "가까움 표면 1")
	check_eq(rules.closeness(rules.ergo_radius + 1.0), 0.0, "에르고 밖 0")
	check_eq(rules.closeness(rules.hole + 70.0 * sp), 0.5, "4.8판 식과 동일: 표면 + ERGO_WIDTH/2 → 0.5")
	# 세기 단조성: 낙하 높이 ↑, 가까움 ↑ 일수록 큼
	var prev := -1.0
	for drop in [0.0, 400.0, 1000.0, 1600.0, 2006.0]:
		var p := rules.boost_power(WorldScale.to_px(drop), 0.7)
		check(p >= prev, "세기 단조(낙하 %s)" % drop)
		prev = p
	prev = -1.0
	for dist in [1080.0, 950.0, 800.0, 650.0, 560.0]:
		var p := rules.boost_power(WorldScale.to_px(800.0), rules.closeness(rules.hole + WorldScale.to_px(dist - 540.0)))
		check(p >= prev, "세기 단조(거리 %s)" % dist)
		prev = p
	check_eq(rules.boost_power(WorldScale.to_px(50000.0), 1.0), 1.0, "세기 상한 1")
	check_eq(rules.boost_power(rules.full_drop, 0.0), 0.0, "에르고 가장자리에서는 0")
	# 정점 목표: 표면 + lerp(WEAK, FULL, lift), lift = clamp(drop/FULL, 0, 2) × near^1.5, 최소 distance + 40s
	var r600 := rules.hole + WorldScale.to_px(60.0)
	check(rules.boost_reach(rules.full_drop, 1.0, r600) > rules.boost_reach(rules.full_drop * 0.3, 1.0, r600), "정점 목표 단조")
	check_eq(rules.boost_reach(rules.full_drop, 1.0, r600), rules.hole + rules.full_reach, "lift 1 = 표면 + FULL_REACH")
	check_eq(rules.boost_reach(rules.full_drop * 5.0, 1.0, r600), rules.hole + lerpf(rules.weak_reach, rules.full_reach, 2.0), "lift 상한 MAX_LIFT 2(외삽)")
	check_eq(rules.boost_reach(0.0, 0.0, rules.ergo_radius + WorldScale.to_px(20.0)), rules.ergo_radius + WorldScale.to_px(20.0) + 40.0 * sp, "약할 때 최소 여유 40 x s")
	# 펜로즈 속도는 세기에 단조
	var v_weak := OrbitalPhysics.speed_to_reach(data.gravity, r600, rules.boost_reach(rules.full_drop * 0.1, 0.9, r600))
	var v_strong := OrbitalPhysics.speed_to_reach(data.gravity, r600, rules.boost_reach(rules.full_drop * 0.9, 0.9, r600))
	check(v_strong > v_weak, "펜로즈 발사 속도 단조: %.0f > %.0f" % [v_strong, v_weak])
	# 밀기: 무거운 잔해가 더 멀리, 솟는 속도 합성
	check(rules.push_launch_speed(0.0, rules.heavy_weight) > rules.push_launch_speed(0.0, rules.light_weight), "무거운 잔해 밀기 반동 큼")
	check_eq(rules.light_weight, 1.0, "경량 잔해 무게 1.0x")
	check_eq(rules.heavy_weight, 1.6, "중량 잔해 무게 1.6x")
	check_eq(rules.push_launch_speed(0.0, rules.light_weight), rules.push_speed, "밀기 경량 = PUSH_SPEED x 1.0")
	check_eq(rules.push_launch_speed(0.0, rules.heavy_weight), rules.push_speed * 1.6, "밀기 중량 = PUSH_SPEED x 1.6")
	check_eq(rules.push_launch_speed(300.0, 1.0), Vector2(300.0, rules.push_speed).length(), "밀기: 솟는 속도와 운동량 합성")
	# 히트스톱: 펜로즈 + 세기 0.35 이상만
	check_eq(rules.hit_stop_for(&"penrose", 0.2), 0.0, "약하면 히트스톱 없음")
	check_eq(rules.hit_stop_for(&"push", 1.0), 0.0, "밀기는 히트스톱 없음")
	check_eq(rules.hit_stop_for(&"penrose", 1.0), 0.12, "최대 0.12s")
	# 다이빙 슬로우: 표면에 가까울수록 느림, 풀리면 1로 복귀
	var dive := PenroseRules.DiveTime.new(rules)
	dive.dive(rules.slow_gap + 10.0, WorldScale.to_px(800.0))
	check_eq(dive.scale, 1.0, "슬로우 시작 전 1")
	dive.dive(rules.slowest_gap, WorldScale.to_px(800.0))
	check_eq(dive.scale, rules.crawl_speed / WorldScale.to_px(800.0), "가장 느릴 때 = CRAWL/낙하속도")
	check_eq(dive.charge_for(rules.slowest_gap), 1.0, "dive_charge 지평선 근처 1")
	check_eq(dive.charge_for(rules.slow_gap + 1.0), 0.0, "dive_charge 슬로우 밖 0")
	var fast := PenroseRules.DiveTime.new(rules)
	fast.dive(rules.slowest_gap, WorldScale.to_px(100000.0))
	check_eq(fast.scale, rules.dive_min_scale, "슬로우 최저 배속 0.042 하한")
	var slowest := dive.scale
	for i in rules.release_steps:
		dive.release()
	check_eq(dive.scale, 1.0, "RELEASE_STEPS 뒤 정상 속도")
	check(slowest < 0.2, "슬로우 체감")
	# Horizon Skim Grace 수치(데이터)
	check_eq(rules.skim_time, 0.46, "유예 0.46s")
	check_eq(rules.skim_power(0.0), 0.86, "유예 발동 세기 하한 0.86")
	check_eq(rules.skim_power(1.0), 1.0, "유예 발동 세기 상한 1.0")
	check_eq(rules.skim_speed_mult, 1.08, "유예 발동 속도 1.08x")
	check(rules.skim_floor < rules.skim_gap and rules.skim_gap < rules.slow_gap, "유예 하한 < 유예 진입 < 슬로우 시작")

	# 시간 분리: SimClock은 Engine.time_scale을 쓰지 않고 sim = raw × dive_scale, 히트스톱은 raw로 줄어든다
	SimClock.reset()
	var ts_before := Engine.time_scale
	SimClock.dive_scale = 0.1
	var sim := SimClock.step(1.0 / 60.0)
	check_eq(sim, 0.1 / 60.0, "sim_delta = raw × dive_scale")
	check_eq(SimClock.raw_delta, 1.0 / 60.0, "raw_delta 그대로")
	check_eq(Engine.time_scale, ts_before, "Engine.time_scale 불변")
	SimClock.reset()
	SimClock.request_hitstop(0.1)
	check(SimClock.hitstop_active(), "히트스톱 상태 노출")
	SimClock.reset()
