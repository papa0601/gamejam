class_name GravityConfig
extends Resource

## 월드 구역 스케일과 중력 기본값 (GDD §3). 스키마 = godot-architect, 수치 = hl-physics-engineer.
## 단위: 월드 단위(프로토타입 HTML의 px와 같은 값). 1 월드 단위 = 몇 논리 px인지는 미정(ROSTER 미해결 결정).

@export_group("반경 경계")
@export var r_event_horizon := 540.0 ## R_EH, 즉사 경계
@export var r_ergo := 1080.0 ## R_ERGO, 이 안이 작용권(펜로즈 효율 극대)
@export var r_start := 1150.0 ## 시작 반경 (HTML R_START)
@export var r_lower_band_end := 1350.0 ## 하층부 540~1350
@export var r_middle_band_end := 2250.0 ## 중층부 1350~2250
@export var r_target := 2920.0 ## R_TARGET, 라그랑주 목표 궤도
@export var r_max := 3380.0 ## 월드 바깥 경계 (HTML R_MAX)

@export_group("각도 구역 (도)")
@export var barren_theta_min_deg := 85.0 ## 외곽 파편 희박대 |θ| 하한 (r > r_middle_band_end)
@export var barren_theta_max_deg := 155.0 ## 외곽 파편 희박대 |θ| 상한
@export var eclipse_theta_deg := 100.0 ## 개기일식 암흑 지대 |θ| 초과
@export var l3_reveal_theta_deg := 130.0 ## 레이더 L3 글리치 해소 |θ| 초과

@export_group("중력·공전 (HTML 기준값)")
@export var base_gravity := 525.0 ## HTML BASE_G
@export var gravity_reference_r := 1180.0 ## gravityFactor = clamp((ref/r)^exp, min, max)
@export var gravity_exponent := 0.78
@export var gravity_factor_min := 0.48
@export var gravity_factor_max := 1.85
@export var kepler_omega_k := 78.0 ## keplerOmega = k / r^exp (rad/s)
@export var kepler_omega_exponent := 1.05

## 반경이 속한 층 이름. communication_logs.csv의 trigger_sector 검증에도 쓴다.
func band_for_radius(r: float) -> StringName:
	if r < r_event_horizon:
		return &"event_horizon"
	if r < r_lower_band_end:
		return &"lower"
	if r < r_middle_band_end:
		return &"middle"
	return &"upper"

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if not (r_event_horizon > 0.0 and r_event_horizon < r_ergo and r_ergo < r_lower_band_end and r_lower_band_end < r_middle_band_end and r_middle_band_end < r_target and r_target < r_max):
		errors.append("gravity_config: 반경 경계 순서가 R_EH < R_ERGO < 1350 < 2250 < R_TARGET < R_MAX 가 아닙니다")
	if not (r_start > r_event_horizon and r_start < r_target):
		errors.append("gravity_config: r_start가 R_EH와 R_TARGET 사이가 아닙니다")
	if not (0.0 <= barren_theta_min_deg and barren_theta_min_deg < barren_theta_max_deg and barren_theta_max_deg <= 180.0):
		errors.append("gravity_config: 희박대 각도 범위 오류")
	if not (0.0 < l3_reveal_theta_deg and l3_reveal_theta_deg < 180.0):
		errors.append("gravity_config: l3_reveal_theta_deg 범위 오류")
	if gravity_factor_min <= 0.0 or gravity_factor_min > gravity_factor_max:
		errors.append("gravity_config: 중력 계수 min/max 오류")
	return errors
