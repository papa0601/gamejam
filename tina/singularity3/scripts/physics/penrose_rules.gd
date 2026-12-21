class_name TinaPenroseRules
extends RefCounted

## 펜로즈 부스터 순수 규칙(GDD §9-3). 원본: papa0601/godot/scripts/penrose/rules.gd, booster.gd, tuning.gd (Godot 4.8판).
## papa px → 런타임 px 환산. g는 WorldScale.px_data의 px 중력이어야 한다.
##   반경 척도 s = (R_ERGO - R_EH) / TinaPenroseTuning.ergo_width   (4.8판은 블랙홀 표면 기준 ERGO_WIDTH 140)
##     GDD 데이터면 540/140 ≈ 3.857, px 런타임(k=0.3125)이면 168.75/140 ≈ 1.205 = 3.857k
##   길이·반경·속도 값 x = x_papa * s. 블랙홀 표면(hole) = R_EH, 에르고 판정 반경 = R_ERGO(GDD 값 그대로).
##   정점 목표 weak/full_reach는 4.8판처럼 "표면에서의 높이"다: reach = hole + lerp(weak, full, lift).
##   캐릭터 척도(dot_gap, hover, pickup): x = x_papa * character_scale(25/33).
##   비율·지수·시간·스텝 수(closeness_curve, max_lift, release_steps, hit_stop, skim_time 등)는 단위 없음 → 그대로.

var scale := 3.857
var hole := 540.0
var ergo_radius := 1080.0
var full_drop := 2005.7
var closeness_curve := 1.5
var weak_reach := 578.6
var full_reach := 2970.0
var max_lift := 2.0
var min_reach_margin := 154.3
var push_speed := 964.3
var light_weight := 1.0
var heavy_weight := 1.6
var slow_gap := 270.0
var slowest_gap := 15.4
var crawl_speed := 135.0
var dive_min_scale := 0.042
var release_steps := 10
var preview_steps := 280
var dot_gap := 12.9
var danger_gap := 173.6
var hit_stop_weak := 0.08
var hit_stop_strong := 0.12
var hit_stop_power := 0.35
var hover := 21.0
var pickup_distance := 24.0
var carry_side := 30.0 * 25.0 / 33.0
var debris_radius := 8.0
var debris_fall_accel := 19285.0
var debris_fall_start := 1157.0
var skim_gap := 20.0
var skim_floor := 2.5
var skim_time := 0.46
var skim_fall_keep := 0.02
var skim_power_min := 0.86
var skim_power_max := 1.0
var skim_speed_mult := 1.08

static func from_data(t: TinaPenroseTuning, g: GravityConfig) -> TinaPenroseRules:
	var rules := TinaPenroseRules.new()
	var s := (g.r_ergo - g.r_event_horizon) / t.ergo_width if t.source_units == "papa_px" else 1.0
	rules.scale = s
	rules.hole = g.r_event_horizon
	rules.ergo_radius = g.r_ergo
	rules.full_drop = t.full_drop * s
	rules.closeness_curve = t.closeness_curve
	rules.weak_reach = t.weak_reach * s
	rules.full_reach = t.full_reach * s
	rules.max_lift = t.max_lift
	rules.min_reach_margin = t.min_reach_margin * s
	rules.push_speed = t.push_speed * s
	rules.light_weight = t.light_weight
	rules.heavy_weight = t.heavy_weight
	rules.slow_gap = t.slow_gap * s
	rules.slowest_gap = t.slowest_gap * s
	rules.crawl_speed = t.crawl_speed * s
	rules.dive_min_scale = t.dive_min_scale
	rules.release_steps = t.release_steps
	rules.preview_steps = t.preview_steps
	var c := t.character_scale
	rules.dot_gap = t.dot_gap * c
	rules.danger_gap = t.danger_gap * s
	rules.hit_stop_weak = t.hit_stop_weak
	rules.hit_stop_strong = t.hit_stop_strong
	rules.hit_stop_power = t.hit_stop_power
	rules.hover = t.hover * c
	rules.pickup_distance = t.pickup_distance * c
	rules.carry_side = t.carry_side * c
	rules.debris_radius = WorldScale.DEBRIS_RADIUS_PX
	rules.debris_fall_accel = t.debris_fall_accel * s
	rules.debris_fall_start = t.debris_fall_start * s
	rules.skim_gap = t.skim_gap * s
	rules.skim_floor = t.skim_floor * s
	rules.skim_time = t.skim_time
	rules.skim_fall_keep = t.skim_fall_keep
	rules.skim_power_min = t.skim_power_min
	rules.skim_power_max = t.skim_power_max
	rules.skim_speed_mult = t.skim_speed_mult
	return rules

static func smooth_step(value: float, from: float, to: float) -> float:
	var t := clampf((value - from) / (to - from), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

## 블랙홀과의 가까움 0(에르고스피어 가장자리) ~ 1(블랙홀 표면)
func closeness(distance: float) -> float:
	return clampf((ergo_radius - distance) / (ergo_radius - hole), 0.0, 1.0)

func in_ergosphere(distance: float) -> bool:
	return distance <= ergo_radius

## 세기 0~1 = 낙하 높이 비율 × 가까움^CLOSENESS_CURVE
func boost_power(drop: float, near: float) -> float:
	return clampf(drop / full_drop, 0.0, 1.0) * pow(near, closeness_curve)

## 정점 목표 반경(papa 4.8 boost_reach): lift = clamp(낙하/FULL_DROP, 0, MAX_LIFT) × 가까움^curve
## reach = max(표면 + lerp(WEAK, FULL, lift), 지금 반경 + 여유). lift > 1이면 FULL 너머로 외삽된다.
func boost_lift(drop: float, near: float) -> float:
	return clampf(drop / full_drop, 0.0, max_lift) * pow(near, closeness_curve)

func boost_reach(drop: float, near: float, distance: float) -> float:
	return maxf(hole + lerpf(weak_reach, full_reach, boost_lift(drop, near)), distance + min_reach_margin)

## 유예(skim) 중 발동 세기: 유예가 끝날수록(위험할수록) 강하다. elapsed_ratio 0~1
func skim_power(elapsed_ratio: float) -> float:
	return lerpf(skim_power_min, skim_power_max, clampf(elapsed_ratio, 0.0, 1.0))

func boost_heat(drop: float, near: float) -> float:
	return near * (0.55 + 0.45 * clampf(drop / full_drop, 0.0, 1.0))

func danger_level(gap: float) -> float:
	return clampf(1.0 - gap / danger_gap, 0.0, 1.0)

## 밀기(에르고스피어 밖): 운동량 보존 반동 속도
func push_launch_speed(rising_speed: float, weight: float) -> float:
	return Vector2(maxf(rising_speed, 0.0), push_speed * weight).length()

func hit_stop_for(kind: StringName, power: float) -> float:
	if kind != &"penrose" or power < hit_stop_power:
		return 0.0
	return lerpf(hit_stop_weak, hit_stop_strong, power)

## 다이빙 슬로우(papa DiveTime). 물리 스텝마다 dive 또는 release 하나를 부른다.
class DiveTime:
	extends RefCounted
	var rules: TinaPenroseRules
	var scale := 1.0
	var slowed_to := 1.0
	var released := 0

	func _init(r: TinaPenroseRules) -> void:
		rules = r

	## 다이빙 응축도 0~1(연출용 dive_charge): 슬로우 구간 안에서 지평선에 가까울수록 1
	func charge_for(gap: float) -> float:
		return 1.0 - TinaPenroseRules.smooth_step(gap, rules.slowest_gap, rules.slow_gap)

	func reset() -> void:
		scale = 1.0
		slowed_to = 1.0
		released = 0

	func dive(gap: float, fall_speed: float) -> void:
		var slowest := clampf(rules.crawl_speed / maxf(fall_speed, 0.001), rules.dive_min_scale, 1.0)
		scale = lerpf(1.0, slowest, 1.0 - TinaPenroseRules.smooth_step(gap, rules.slowest_gap, rules.slow_gap))
		slowed_to = scale
		released = 0

	func release() -> void:
		released += 1
		scale = scale_after(0)

	func scale_after(steps: int) -> float:
		return lerpf(slowed_to, 1.0, TinaPenroseRules.smooth_step(float(released + steps), 0.0, float(rules.release_steps)))
