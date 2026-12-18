class_name BeamSettings
extends Resource

## 홀드 빔 중력총 방안 B 단일 설정 (GDD §5). 스키마 = godot-architect, 수치 = hl-gravgun-designer (data/settings.tres 빔 항목 소유).
## 공중 반동 비율(85:15/50:50/10:90)은 data/mass_balance.csv에 있다. 접지 반동은 항상 0%(원칙 2).

@export var base_range := 520.0 ## HTML GUN_BASE_RANGE (월드 단위)
@export var light_range_multiplier := 1.35 ## 경량 발판 사거리 배율 (GDD 1.35x)
@export var sticky_lock_time := 0.14 ## 스티키 락온 유예(초) (GDD 0.14s)
@export var tether_break_multiplier := 1.25 ## 테더 래치: 락온 후 사거리 1.25x 유지 (GDD)
@export var energy_max := 100.0
@export var energy_drain_ground := 20.0 ## 초당 (HTML)
@export var energy_regen_ground := 60.0 ## 초당 (HTML)
@export var energy_drain_air := 78.0 ## 초당 (HTML)
@export var overheat_recovery := 25.0 ## 과열 해제 잔량 (HTML)
@export var catch_brake_time := 0.12 ## 공중 발사 초기 반대 낙하 감쇠 시간 (HTML airHoldElapsed <= 0.12)
@export var air_total_accel := 1150.0 ## 공중 반동 총 가속 (HTML)
@export var ghost_arc_seconds := 0.4 ## 예상 궤적 고스트 호 길이 (GDD)
@export var ground_recoil_percent := 0.0 ## 접지 반동. 원칙 2에 따라 0 고정
@export_group("접지 빔")
@export var ground_light_accel := 840.0 ## GDD 단위/s²
@export var ground_medium_accel := 500.0
@export var ground_heavy_accel := 210.0
@export var ground_light_steer_gain := 3.2 ## 1/s²
@export var ground_steer_gain := 2.0
@export var ground_steer_clamp := 150.0 ## GDD 거리
@export var ground_fusion_pull := 260.0 ## GDD 단위/s²
@export var aim_min_projection := 40.0 ## GDD 거리
@export var orbit_brake_rate := 6.5 ## 1/s
@export_group("공중 빔")
@export var catch_brake_rate := 18.0 ## 1/s
@export_group("에너지")
@export var energy_min_to_fire := 1.0

func ground_accel_for(mass_class: StringName) -> float:
	match mass_class:
		&"light": return ground_light_accel
		&"heavy": return ground_heavy_accel
		_: return ground_medium_accel

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if ground_recoil_percent != 0.0:
		errors.append("settings: 접지 반동은 0%여야 합니다(원칙 2)")
	if base_range <= 0.0 or light_range_multiplier < 1.0 or tether_break_multiplier < 1.0:
		errors.append("settings: 사거리·배율 오류")
	if sticky_lock_time < 0.0 or sticky_lock_time > 1.0:
		errors.append("settings: sticky_lock_time 범위 오류")
	if energy_max <= 0.0 or overheat_recovery < 0.0 or overheat_recovery > energy_max:
		errors.append("settings: 에너지 값 오류")
	if energy_min_to_fire < 0.0 or energy_min_to_fire >= energy_max:
		errors.append("settings: 최소 발사 에너지 범위 오류")
	if energy_drain_ground < 0.0 or energy_drain_air < 0.0 or energy_regen_ground < 0.0:
		errors.append("settings: 에너지 소모·충전 값은 음수 불가")
	for amount in [ground_light_accel, ground_medium_accel, ground_heavy_accel, ground_light_steer_gain,
			ground_steer_gain, ground_steer_clamp, ground_fusion_pull, aim_min_projection, orbit_brake_rate,
			air_total_accel, catch_brake_time, catch_brake_rate, ghost_arc_seconds]:
		if amount < 0.0:
			errors.append("settings: 빔 가속·조향·감쇠·시간 값은 음수 불가")
			break
	return errors
