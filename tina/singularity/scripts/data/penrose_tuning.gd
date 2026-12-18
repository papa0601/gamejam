class_name PenroseTuning
extends Resource

## 펜로즈 도약(papa 방식: 잔해 줍기 + 공중 Space) 조절값. 담당 봇 = hl-physics-engineer.
## 원본: papa0601/src/penrose/tuning.js (2026-12-19 값 그대로 복사).
## 주의: 원본 거리 단위는 papa 게임의 px다(papa ERGO_RADIUS 450 ≠ GDD R_ERGO 1080).
## 이 프로젝트 월드 단위로 옮기는 환산은 physics-engineer가 정한다. source_units로 표시한다.

@export var source_units := "papa_px"

@export_group("에르고스피어와 세기")
@export var ergo_radius := 450.0 ## ERGO_RADIUS: 몸 중심이 이 안이면 펜로즈, 밖이면 밀기
@export var full_drop := 520.0 ## FULL_DROP: 이만큼 떨어지면 높이 쪽 최대
@export var closeness_curve := 1.5 ## CLOSENESS_CURVE
@export var weak_reach := 460.0 ## WEAK_REACH: 약할 때 정점 목표 거리
@export var full_reach := 1080.0 ## FULL_REACH: 셀 때 정점 목표 거리

@export_group("밀기 (에르고스피어 밖)")
@export var push_speed := 250.0 ## PUSH_SPEED: 무게 1 잔해를 밀었을 때 반동(px/s)
@export var light_weight := 1.0 ## LIGHT_WEIGHT
@export var heavy_weight := 1.6 ## HEAVY_WEIGHT

@export_group("다이빙 슬로우")
@export var slow_gap := 70.0 ## SLOW_GAP
@export var slowest_gap := 4.0 ## SLOWEST_GAP
@export var crawl_speed := 35.0 ## CRAWL_SPEED
@export var release_steps := 10 ## RELEASE_STEPS (물리 스텝, 60 = 1초)

@export_group("궤적 미리보기")
@export var preview_steps := 200 ## PREVIEW_STEPS
@export var dot_gap := 17.0 ## DOT_GAP

@export_group("신호와 반동")
@export var danger_gap := 45.0 ## DANGER_GAP
@export var hit_stop_weak := 0.08 ## HIT_STOP[0]
@export var hit_stop_strong := 0.12 ## HIT_STOP[1]
@export var hit_stop_power := 0.35 ## HIT_STOP_POWER
@export var effect_scale := 1.0 ## EFFECT_SCALE. 원칙 3 때문에 Godot에서는 정수(1)만 허용

@export_group("잔해")
@export var hover := 28.0 ## HOVER
@export var pickup_distance := 32.0 ## PICKUP_DISTANCE
@export var return_time := 4.0 ## RETURN_TIME. 슬라이스 결정으로 쓰지 않음(외곽 파편 유입으로 공급, 원칙 4). 기록용

@export_group("papa 상수 (tuning.js 밖, physics_defaults.gd에서 옮길 자리, papa_px)")
@export var min_reach_margin := 40.0 ## rules.js boostReach: distance + 40
@export var debris_fall_accel := 5000.0 ## Booster.stepDebris
@export var debris_fall_start := 300.0
@export var shake_intensity_min := 0.003 ## Impact.js camera.shake 세기(화면 폭 비율)
@export var shake_intensity_per_power := 0.011
@export var shake_ms_min := 120.0
@export var shake_ms_per_power := 180.0
## 캐릭터 척도 값(hover, pickup_distance)은 반경 배율(2.4) 대신 이 배율로 환산한다(physics 보고 "주의"). 기본 1.0.
@export var character_scale := 1.0

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if ergo_radius <= 0.0 or full_drop <= 0.0 or closeness_curve <= 0.0:
		errors.append("penrose_tuning: 세기 값은 양수여야 합니다")
	if weak_reach >= full_reach:
		errors.append("penrose_tuning: weak_reach < full_reach 여야 합니다")
	if not (slowest_gap < slow_gap):
		errors.append("penrose_tuning: slowest_gap < slow_gap 여야 합니다")
	if hit_stop_weak < 0.0 or hit_stop_weak > hit_stop_strong:
		errors.append("penrose_tuning: hit_stop 순서 오류")
	if release_steps <= 0 or preview_steps <= 0:
		errors.append("penrose_tuning: 스텝 수는 양수여야 합니다")
	if character_scale <= 0.0 or debris_fall_accel < 0.0 or shake_ms_min < 0.0:
		errors.append("penrose_tuning: character_scale > 0, 잔해·흔들림 값은 음수 불가")
	if not is_equal_approx(effect_scale, roundf(effect_scale)) or effect_scale < 1.0:
		errors.append("penrose_tuning: effect_scale은 1 이상 정수여야 합니다(원칙 3 믹셀 금지)")
	return errors
