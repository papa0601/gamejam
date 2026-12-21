class_name TinaPenroseTuning
extends Resource

## 펜로즈 부스터(papa 방식: 잔해 줍기 + 공중 Space) 조절값. 담당 봇 = hl-physics-engineer.
## 원본: papa0601/godot/scripts/penrose/tuning.gd (Godot 4.8판, 커밋 653b0e5, GDD §9-3).
## 주의: 원본 거리 단위는 papa 게임의 px다. 4.8판은 블랙홀 표면 기준(ERGO_WIDTH 140 = 표면~에르고 경계)이라
## 반경 척도 s = (R_ERGO - R_EH) / ergo_width (GDD 540/140 ≈ 3.857, 런타임 px ×k). source_units로 표시한다.
## Horizon Skim Grace(skim_*)와 dive_min_scale은 papa 코드에 없고 연출 참고 자료(docs/reference) 값을 데이터로 둔 것.

@export var source_units := "papa_px"

@export_group("에르고스피어와 세기")
@export var ergo_radius := 450.0 ## (기록용) JS판 ERGO_RADIUS. 4.8판부터 ergo_width를 쓴다. 에르고 판정 반경은 GDD R_ERGO
@export var ergo_width := 140.0 ## ERGO_WIDTH: 블랙홀 표면 ~ 에르고 경계 폭 → 반경 척도 기준
@export var full_drop := 520.0 ## FULL_DROP: 이만큼 떨어지면 높이 쪽 최대
@export var closeness_curve := 1.5 ## CLOSENESS_CURVE
@export var weak_reach := 150.0 ## WEAK_REACH: 약할 때 정점 목표(블랙홀 표면에서의 높이)
@export var full_reach := 770.0 ## FULL_REACH: 셀 때 정점 목표(블랙홀 표면에서의 높이)
@export var max_lift := 2.0 ## MAX_LIFT: 정점 목표 쪽 낙하 비율 상한(세기 표시는 1에서 자른다)

@export_group("밀기 (에르고스피어 밖)")
@export var push_speed := 250.0 ## PUSH_SPEED: 무게 1 잔해를 밀었을 때 반동(px/s)
@export var light_weight := 1.0 ## LIGHT_WEIGHT
@export var heavy_weight := 1.6 ## HEAVY_WEIGHT

@export_group("다이빙 슬로우")
@export var slow_gap := 70.0 ## SLOW_GAP
@export var slowest_gap := 4.0 ## SLOWEST_GAP
@export var crawl_speed := 35.0 ## CRAWL_SPEED
@export var release_steps := 10 ## RELEASE_STEPS (물리 스텝, 60 = 1초)
@export var dive_min_scale := 0.042 ## 슬로우 최저 배속(참고 자료 0.042x). papa CRAWL/낙하속도가 이보다 작아지지 않게

@export_group("Horizon Skim Grace (지평선 임계 접촉 유예)")
@export var skim_gap := 5.2 ## 발끝-지평선 거리가 이 안(papa px, ≈20 GDD)이면 잔해를 든 채 유예 진입
@export var skim_floor := 0.65 ## 유예 중 발끝 반경 하한 = R_EH + 이 값(papa px, ≈2.5 GDD)
@export var skim_time := 0.46 ## 유예 시간(초, 실시간 raw). 넘기면 지평선 낙하
@export var skim_fall_keep := 0.02 ## 유예 중 낙하 속도가 초당 남는 비율(raw 시간 기준 감쇠)
@export var skim_power_min := 0.86 ## 유예 중 발동 세기(유예 시작 직후)
@export var skim_power_max := 1.0 ## 유예 중 발동 세기(유예 끝 직전)
@export var skim_speed_mult := 1.08 ## 유예 중 발동 속도 배율

@export_group("궤적 미리보기")
@export var preview_steps := 280 ## PREVIEW_STEPS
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
@export var carry_side := 30.0 ## papa 캐릭터 기준 접선 오프셋(px)
@export var character_scale := 1.0

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if ergo_width <= 0.0 or full_drop <= 0.0 or closeness_curve <= 0.0 or max_lift < 1.0:
		errors.append("penrose_tuning: 세기 값은 양수여야 합니다")
	if weak_reach >= full_reach:
		errors.append("penrose_tuning: weak_reach < full_reach 여야 합니다")
	if not (slowest_gap < slow_gap):
		errors.append("penrose_tuning: slowest_gap < slow_gap 여야 합니다")
	if hit_stop_weak < 0.0 or hit_stop_weak > hit_stop_strong:
		errors.append("penrose_tuning: hit_stop 순서 오류")
	if skim_time <= 0.0 or skim_floor >= skim_gap or skim_power_min > skim_power_max or dive_min_scale <= 0.0 or dive_min_scale > 1.0:
		errors.append("penrose_tuning: skim_time > 0, skim_floor < skim_gap, skim_power_min <= max, 0 < dive_min_scale <= 1")
	if release_steps <= 0 or preview_steps <= 0:
		errors.append("penrose_tuning: 스텝 수는 양수여야 합니다")
	if character_scale <= 0.0 or debris_fall_accel < 0.0 or shake_ms_min < 0.0:
		errors.append("penrose_tuning: character_scale > 0, 잔해·흔들림 값은 음수 불가")
	if not is_equal_approx(effect_scale, roundf(effect_scale)) or effect_scale < 1.0:
		errors.append("penrose_tuning: effect_scale은 1 이상 정수여야 합니다(원칙 3 믹셀 금지)")
	return errors
