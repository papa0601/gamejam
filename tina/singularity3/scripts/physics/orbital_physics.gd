class_name OrbitalPhysics
extends RefCounted

## 극좌표 물리 순수 계산(상태 없음). 기준: 프로토타입 HTML gravityFactor / keplerOmega / executeJump.
## 거리 = 월드 단위, 속도 = 월드 단위/초, 각속도 = rad/s. 수치는 GravityConfig·JumpConfig에서 읽는다.

## 거리별 중력 계수: clamp((ref / max(r, R_EH))^exp, min, max). 안쪽일수록 크다.
static func gravity_factor(g: GravityConfig, r: float) -> float:
	return clampf(pow(g.gravity_reference_r / maxf(r, g.r_event_horizon), g.gravity_exponent), g.gravity_factor_min, g.gravity_factor_max)

## 블랙홀 쪽(-r) 중력 가속도 크기
static func gravity_accel(g: GravityConfig, r: float) -> float:
	return g.base_gravity * gravity_factor(g, r)

## 케플러 차등 공전 각속도(순행 +θ). 안쪽일수록 빠르다.
static func kepler_omega(g: GravityConfig, r: float) -> float:
	return g.kepler_omega_k / pow(maxf(r, g.r_event_horizon), g.kepler_omega_exponent)

## 공전 접선 속도
static func orbit_speed(g: GravityConfig, r: float) -> float:
	return kepler_omega(g, r) * r

## 작용·반작용 도약 효율: max(하한, sqrt(M / (M + m))). 보정 1(68% 하한)
static func jump_efficiency(platform_mass: float, player_mass: float, min_efficiency: float) -> float:
	return maxf(min_efficiency, sqrt(platform_mass / (platform_mass + player_mass)))

## 보정 2(원터치 탄성): 착지 후 since_landing초 안에 재도약하면 반환 효율(빠를수록 100%에 가깝다).
## 창 밖이면 -1.
static func elastic_efficiency(j: JumpConfig, since_landing: float) -> float:
	if since_landing < 0.0 or since_landing > j.elastic_window:
		return -1.0
	return lerpf(j.elastic_efficiency_max, j.elastic_efficiency_min, since_landing / j.elastic_window)

## 차징 비율(HTML chargeRatio): 탭 0.36 ~ 0.5초 홀드 1.0
static func charge_ratio(j: JumpConfig, charge_time: float) -> float:
	return clampf(j.charge_ratio_min + (charge_time / j.charge_full_time) * (1.0 - j.charge_ratio_min), j.charge_ratio_min, 1.0)

## 도약 시 발판이 -r로 밀리는 속도 (HTML: m/(M+m) * vBase * 0.6). 시각적 반동은 68% 하한과 무관하게 그대로.
static func jump_platform_recoil(player_mass: float, platform_mass: float, v_base: float) -> float:
	return (player_mass / (platform_mass + player_mass)) * v_base * PhysicsDefaults.JUMP_RECOIL_SHARE

## from → to 사이 중력 퍼텐셜 차(∫ g dr). Simpson 64구간.
static func potential_between(g: GravityConfig, from_r: float, to_r: float) -> float:
	if to_r <= from_r:
		return 0.0
	var n := 64
	var h := (to_r - from_r) / n
	var total := gravity_accel(g, from_r) + gravity_accel(g, to_r)
	for i in range(1, n):
		total += gravity_accel(g, from_r + h * i) * (4.0 if i % 2 == 1 else 2.0)
	return total * h / 3.0

## from에서 바깥(+r)으로 쏘아 정점이 to가 되는 반경 속도 (papa gravity.speedToReach의 이 프로젝트 중력판)
static func speed_to_reach(g: GravityConfig, from_r: float, to_r: float) -> float:
	return sqrt(2.0 * potential_between(g, from_r, to_r))

## 공중 적분 한 스텝 (HTML step 공중 분기와 같은 반암시적 오일러). 반환: [위치, 속도]
static func integrate_air(g: GravityConfig, position: Vector2, velocity: Vector2, move_input: float, dt: float, air_control := PhysicsDefaults.AIR_CONTROL) -> Array:
	var er := PolarMath.radial_unit(position)
	var et := Vector2(-er.y, er.x)
	var accel := -er * gravity_accel(g, position.length()) + et * move_input * air_control
	var v := velocity + accel * dt
	return [position + v * dt, v]

## 강착 합성 조건(보정 4): 둘 다 경량 + 겹침 + 상대 속도 > fusion_min_relative_speed
static func can_fuse(a_light: bool, b_light: bool, distance: float, overlap_distance: float, relative_speed: float, j: JumpConfig) -> bool:
	return a_light and b_light and distance < overlap_distance and relative_speed > j.fusion_min_relative_speed
