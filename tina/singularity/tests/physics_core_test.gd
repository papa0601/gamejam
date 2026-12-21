extends "res://tests/support/test_case.gd"

## 극좌표 물리 순수 계산: 중력 감쇠, 케플러 순서, 68% 하한, 0.25s 탄성, 차징, speed_to_reach 정확도.
## 런타임 px(WorldScale k) 기준. 단위 없는 값(효율·탄성·차징)은 GDD와 같아야 한다.

func run() -> void:
	var gdd: GameDataSet = GameData.data
	var data := WorldScale.px_data(gdd)
	var k := WorldScale.px_per_unit
	check(WorldScale.is_px(data) and not WorldScale.is_px(gdd), "px 묶음 표시")
	check(WorldScale.px_data(data) == data, "두 번 환산하지 않음")
	check_eq(gdd.gravity.r_ergo, 1552.8, "데이터 원본은 GDD 그대로")
	check_eq(data.gravity.r_ergo, 1552.8 * k, "R_ERGO px = 1552.8k")
	check_eq(data.jump.player_base_height, 25.0, "플레이어 충돌 키 25px(가시 1:1)")
	check_eq(data.jump.player_base_width, 16.0, "플레이어 충돌 폭 16px")
	# 단위 불변: 각속도에는 §9-1 공전 배율이 적용되고, 접선 속도·중력에는 길이 환산 ×k가 적용된다.
	var orbit_scale := PhysicsTuning.current().orbit_speed_scale
	check_eq(orbit_scale, 3.0, "§9-1 전체 공전 각속도 3배(데이터 초기값)")
	check(absf(OrbitalPhysics.kepler_omega(data.gravity, 1500.0 * k) - OrbitalPhysics.kepler_omega(gdd.gravity, 1500.0) * orbit_scale) < 1e-6, "케플러 각속도 px = GDD × orbit_speed_scale")
	check(absf(OrbitalPhysics.orbit_speed(data.gravity, 1500.0 * k) - OrbitalPhysics.orbit_speed(gdd.gravity, 1500.0) * k * orbit_scale) < 1e-3, "공전 속도 ×k ×orbit_speed_scale")
	var ratio_in := OrbitalPhysics.kepler_omega(data.gravity, 700.0 * k) / OrbitalPhysics.kepler_omega(data.gravity, 5000.0 * k)
	var ratio_gdd := OrbitalPhysics.kepler_omega(gdd.gravity, 700.0) / OrbitalPhysics.kepler_omega(gdd.gravity, 5000.0)
	check(absf(ratio_in - ratio_gdd) < 1e-4 and ratio_in > 1.0, "케플러 차등(안쪽이 빠름) 비율 유지")
	check_eq(gdd.gravity.r_target, 10000.0, "R_TARGET 10000 (GDD §9-1, 오너 수정 지시)")
	check(gdd.gravity.r_max > gdd.gravity.r_target and gdd.gravity.validate().is_empty(), "R_MAX > R_TARGET, gravity_config 검사 통과")
	check(PhysicsTuning.current().validate().is_empty(), "physics_tuning 검사 통과")
	check(absf(OrbitalPhysics.gravity_accel(data.gravity, 900.0 * k) - OrbitalPhysics.gravity_accel(gdd.gravity, 900.0) * k) < 1e-3, "중력 ×k")
	var g := data.gravity
	var j := data.jump

	# 거리별 중력: 안쪽일수록 강하다(단조 감소), 클램프 범위 안
	var radii := [g.r_event_horizon, g.r_event_horizon + WorldScale.to_px(160.0), g.r_ergo, g.r_start, g.r_lower_band_end + WorldScale.to_px(450.0), g.r_middle_band_end, g.r_target, g.r_max]
	for i in range(1, radii.size()):
		check(OrbitalPhysics.gravity_accel(g, radii[i - 1]) >= OrbitalPhysics.gravity_accel(g, radii[i]), "중력 단조 감소 r=%s→%s" % [radii[i - 1], radii[i]])
	check(OrbitalPhysics.gravity_accel(g, WorldScale.to_px(600.0)) > OrbitalPhysics.gravity_accel(g, WorldScale.to_px(2900.0)) * 1.5, "중력 감쇠 폭: 하층 > 상층 x1.5")
	check_eq(OrbitalPhysics.gravity_accel(g, g.gravity_reference_r), g.base_gravity, "데이터 기준 반경에서 BASE_G")
	check(OrbitalPhysics.gravity_factor(g, WorldScale.to_px(100.0)) <= g.gravity_factor_max, "중력 계수 상한")

	# 케플러 차등 공전: 안쪽일수록 각속도 큼, 전부 순행(+)
	for i in range(1, radii.size()):
		check(OrbitalPhysics.kepler_omega(g, radii[i - 1]) > OrbitalPhysics.kepler_omega(g, radii[i]), "케플러 각속도 순서 r=%s > r=%s" % [radii[i - 1], radii[i]])
	check(OrbitalPhysics.kepler_omega(g, g.r_max) > 0.0, "단일 순행 방향(+)")

	# 보정 1: 최소 도약 효율 68%
	var light: float = data.platform_types[&"standard_light"].mass
	var heavy: float = data.platform_types[&"anchor"].mass
	check_eq(OrbitalPhysics.jump_efficiency(light, j.player_mass, j.min_jump_efficiency), 0.68, "경량 발판 효율 = 68% 하한")
	check(OrbitalPhysics.jump_efficiency(0.01, 5.0, j.min_jump_efficiency) >= 0.68, "극단적으로 가벼워도 68% 이상")
	check(OrbitalPhysics.jump_efficiency(heavy, j.player_mass, j.min_jump_efficiency) > 0.9, "고중량 앵커 효율 > 90%")
	# 반동은 하한과 무관하게 경량이 크게 밀림
	check(OrbitalPhysics.jump_platform_recoil(1.0, light, 530.0) > OrbitalPhysics.jump_platform_recoil(1.0, heavy, 530.0) * 5.0, "경량 발판 반동이 고중량보다 훨씬 큼")

	# 보정 2: 0.25s 원터치 탄성 90~100%
	check_eq(OrbitalPhysics.elastic_efficiency(j, 0.0), 1.0, "착지 즉시 재도약 = 100%")
	check_eq(OrbitalPhysics.elastic_efficiency(j, 0.25), 0.90, "0.25s 경계 = 90%")
	var mid := OrbitalPhysics.elastic_efficiency(j, 0.12)
	check(mid >= 0.90 and mid <= 1.0, "창 안 탄성 90~100%%: %s" % mid)
	check_eq(OrbitalPhysics.elastic_efficiency(j, 0.26), -1.0, "0.25s 넘으면 탄성 없음")

	# 차징
	check_eq(OrbitalPhysics.charge_ratio(j, 0.0), j.charge_ratio_min, "탭 점프 비율")
	check_eq(OrbitalPhysics.charge_ratio(j, 10.0), 1.0, "풀 차징 1.0")

	# speed_to_reach: 반경 방향으로 쏘아 적분한 정점이 목표와 2% 안
	for pair in [[600.0, 1104.0], [800.0, 2592.0], [1150.0, 1400.0]]:
		var from_r: float = pair[0] * k
		var to_r: float = pair[1] * k
		var v := OrbitalPhysics.speed_to_reach(g, from_r, to_r)
		var pos := Vector2(0.0, -from_r)
		var vel := Vector2(0.0, -v)
		var apex := from_r
		for i in 20000:
			var res := OrbitalPhysics.integrate_air(g, pos, vel, 0.0, 1.0 / 240.0)
			pos = res[0]
			vel = res[1]
			apex = maxf(apex, pos.length())
			if vel.dot(PolarMath.radial_unit(pos)) < 0.0:
				break
		check(absf(apex - to_r) / (to_r - from_r) < 0.02, "speed_to_reach %s→%s 정점 %.1f" % [from_r, to_r, apex])
