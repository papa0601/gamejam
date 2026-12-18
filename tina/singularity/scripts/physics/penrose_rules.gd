class_name PenroseRules
extends RefCounted

## 펜로즈 도약(papa 방식) 순수 규칙. 원본: papa0601/src/penrose/rules.js, Booster.js.
## papa px → 런타임 px 환산 (보고서 표 참고). g는 WorldScale.px_data의 px 중력이어야 한다.
##   반경 척도 s = GravityConfig.r_ergo / PenroseTuning.ergo_radius
##     GDD 데이터면 1080/450 = 2.4, px 런타임(k=0.625)이면 675/450 = 1.5 = 2.4k
##   길이·반경·속도 값 x = x_papa * s  (속도도 같은 배율: 같은 "화면 길이/초" 체감)
##   블랙홀 표면(hole)만 예외: papa HOLE_SIZE 310 * s가 아니라 R_EH를 그대로 쓴다.
##   캐릭터 척도(dot_gap): x = x_papa * (플레이어 키 25 / papa 몸 키 33) = ×0.76
##   잔해 hover 21 / pickup 24 / 반경 8 px: 경량 잔해 그림(20×20) 기준 WorldScale.DEBRIS_* (papa 28/32 × 25/33 반올림과 같음)
##   비율·지수·시간·스텝 수(closeness_curve, release_steps, hit_stop 등)는 단위 없음 → 그대로.

var scale := 2.4
var hole := 540.0
var ergo_radius := 1080.0
var full_drop := 1248.0
var closeness_curve := 1.5
var weak_reach := 1104.0
var full_reach := 2592.0
var min_reach_margin := 96.0
var push_speed := 600.0
var light_weight := 1.0
var heavy_weight := 1.6
var slow_gap := 168.0
var slowest_gap := 9.6
var crawl_speed := 84.0
var release_steps := 10
var preview_steps := 200
var dot_gap := 40.8
var danger_gap := 108.0
var hit_stop_weak := 0.08
var hit_stop_strong := 0.12
var hit_stop_power := 0.35
var hover := 67.2
var pickup_distance := 76.8
var debris_radius := 8.0
var debris_fall_accel := 12000.0
var debris_fall_start := 720.0

static func from_data(t: PenroseTuning, g: GravityConfig) -> PenroseRules:
	var rules := PenroseRules.new()
	var s := g.r_ergo / t.ergo_radius if t.source_units == "papa_px" else 1.0
	rules.scale = s
	rules.hole = g.r_event_horizon
	rules.ergo_radius = t.ergo_radius * s
	rules.full_drop = t.full_drop * s
	rules.closeness_curve = t.closeness_curve
	rules.weak_reach = t.weak_reach * s
	rules.full_reach = t.full_reach * s
	rules.min_reach_margin = PhysicsDefaults.PENROSE_MIN_REACH_MARGIN_PAPA * s
	rules.push_speed = t.push_speed * s
	rules.light_weight = t.light_weight
	rules.heavy_weight = t.heavy_weight
	rules.slow_gap = t.slow_gap * s
	rules.slowest_gap = t.slowest_gap * s
	rules.crawl_speed = t.crawl_speed * s
	rules.release_steps = t.release_steps
	rules.preview_steps = t.preview_steps
	var c := t.character_scale
	rules.dot_gap = t.dot_gap * c
	rules.danger_gap = t.danger_gap * s
	rules.hit_stop_weak = t.hit_stop_weak
	rules.hit_stop_strong = t.hit_stop_strong
	rules.hit_stop_power = t.hit_stop_power
	rules.hover = roundf(t.hover * c)
	rules.pickup_distance = roundf(t.pickup_distance * c)
	rules.debris_radius = WorldScale.DEBRIS_RADIUS_PX
	rules.debris_fall_accel = PhysicsDefaults.DEBRIS_FALL_ACCEL_PAPA * s
	rules.debris_fall_start = PhysicsDefaults.DEBRIS_FALL_START_PAPA * s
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

## 그 세기로 튀어 오를 정점 목표 반경
func boost_reach(power: float, distance: float) -> float:
	return maxf(lerpf(weak_reach, full_reach, power), distance + min_reach_margin)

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
	var rules: PenroseRules
	var scale := 1.0
	var slowed_to := 1.0
	var released := 0

	func _init(r: PenroseRules) -> void:
		rules = r

	func reset() -> void:
		scale = 1.0
		slowed_to = 1.0
		released = 0

	func dive(gap: float, fall_speed: float) -> void:
		var slowest := minf(1.0, rules.crawl_speed / maxf(fall_speed, 0.001))
		scale = lerpf(1.0, slowest, 1.0 - PenroseRules.smooth_step(gap, rules.slowest_gap, rules.slow_gap))
		slowed_to = scale
		released = 0

	func release() -> void:
		released += 1
		scale = scale_after(0)

	func scale_after(steps: int) -> float:
		return lerpf(slowed_to, 1.0, PenroseRules.smooth_step(float(released + steps), 0.0, float(rules.release_steps)))
