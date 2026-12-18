extends "res://tests/support/test_case.gd"

## 펜로즈 도약 규칙(papa → 런타임 px 환산): 반경 배율 2.4k(=1.5), 캐릭터 배율 25/33, 세기 단조성, 정점 목표, 밀기, 다이빙 슬로우, 히트스톱 임계.

func run() -> void:
	var data := WorldScale.px_data(GameData.data)
	var k := WorldScale.px_per_unit
	var gdd_rules := PenroseRules.from_data(GameData.data.penrose, GameData.data.gravity)
	check_eq(gdd_rules.scale, 2.4, "GDD 데이터 기준 배율 = 1080/450 = 2.4")
	var rules := PenroseRules.from_data(data.penrose, data.gravity)
	check_eq(rules.scale, 2.4 * k, "px 배율 = 2.4k")
	check_eq(rules.ergo_radius, data.gravity.r_ergo, "에르고 반경 = R_ERGO px")
	check_eq(rules.hole, data.gravity.r_event_horizon, "블랙홀 표면 = R_EH px (papa HOLE 310은 환산하지 않음)")
	check_eq(rules.full_drop, 1248.0 * k, "FULL_DROP 520 x 2.4k")
	check_eq(rules.full_reach, 2592.0 * k, "FULL_REACH 1080 x 2.4k")
	check_eq(rules.push_speed, 600.0 * k, "PUSH_SPEED 250 x 2.4k")
	check_eq(rules.hover, 21.0, "HOVER 21px (papa 28 x 25/33 반올림, 경량 잔해 그림 기준)")
	check_eq(rules.pickup_distance, 24.0, "PICKUP 24px (papa 32 x 25/33 반올림)")
	check_eq(rules.debris_radius, 8.0, "경량 잔해 반경 8px (그림 17px 폭)")
	check(rules.hover - rules.debris_radius > 0.0, "떠 있는 잔해 아래 끝이 발판 위")
	check_eq(rules.closeness_curve, 1.5, "CLOSENESS_CURVE 그대로")

	# 가까움: 에르고 가장자리 0, 표면 1, 단조
	check_eq(rules.closeness(WorldScale.to_px(1080.0)), 0.0, "가까움 가장자리 0")
	check_eq(rules.closeness(WorldScale.to_px(540.0)), 1.0, "가까움 표면 1")
	check_eq(rules.closeness(WorldScale.to_px(1500.0)), 0.0, "에르고 밖 0")
	# 세기 단조성: 낙하 높이 ↑, 가까움 ↑ 일수록 큼
	var prev := -1.0
	for drop in [0.0, 200.0, 600.0, 1000.0, 1248.0]:
		var p := rules.boost_power(WorldScale.to_px(drop), 0.7)
		check(p >= prev, "세기 단조(낙하 %s)" % drop)
		prev = p
	prev = -1.0
	for dist in [1080.0, 950.0, 800.0, 650.0, 560.0]:
		var p := rules.boost_power(WorldScale.to_px(800.0), rules.closeness(WorldScale.to_px(dist)))
		check(p >= prev, "세기 단조(거리 %s)" % dist)
		prev = p
	check_eq(rules.boost_power(WorldScale.to_px(5000.0), 1.0), 1.0, "세기 상한 1")
	check_eq(rules.boost_power(rules.full_drop, 0.0), 0.0, "에르고 가장자리에서는 0")
	# 정점 목표: 세기 ↑ → 더 높이, 최소 distance + 96
	check(rules.boost_reach(1.0, WorldScale.to_px(600.0)) > rules.boost_reach(0.3, WorldScale.to_px(600.0)), "정점 목표 단조")
	check_eq(rules.boost_reach(0.0, WorldScale.to_px(1100.0)), WorldScale.to_px(1100.0) + 96.0 * k, "약할 때 최소 여유 40 x 2.4k")
	# 펜로즈 속도는 세기에 단조
	var v_weak := OrbitalPhysics.speed_to_reach(data.gravity, WorldScale.to_px(600.0), rules.boost_reach(0.1, WorldScale.to_px(600.0)))
	var v_strong := OrbitalPhysics.speed_to_reach(data.gravity, WorldScale.to_px(600.0), rules.boost_reach(0.9, WorldScale.to_px(600.0)))
	check(v_strong > v_weak, "펜로즈 발사 속도 단조: %.0f > %.0f" % [v_strong, v_weak])
	# 밀기: 무거운 잔해가 더 멀리, 솟는 속도 합성
	check(rules.push_launch_speed(0.0, rules.heavy_weight) > rules.push_launch_speed(0.0, rules.light_weight), "무거운 잔해 밀기 반동 큼")
	check_eq(rules.push_launch_speed(0.0, 1.0), rules.push_speed, "밀기 = PUSH_SPEED x 무게")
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
	var slowest := dive.scale
	for i in rules.release_steps:
		dive.release()
	check_eq(dive.scale, 1.0, "RELEASE_STEPS 뒤 정상 속도")
	check(slowest < 0.2, "슬로우 체감")
