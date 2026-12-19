class_name PenroseRules
extends RefCounted

static func clamp01(value: float) -> float:
	return clampf(value, 0.0, 1.0)

static func smooth_step(value: float, from_v: float, to_v: float) -> float:
	var t: float = clamp01((value - from_v) / (to_v - from_v))
	return t * t * (3.0 - 2.0 * t)

static func closeness(distance: float, hole_size: float) -> float:
	return clamp01(1.0 - (distance - hole_size) / PenroseTuning.ERGO_WIDTH)

static func boost_power(drop: float, near: float) -> float:
	return clamp01(drop / PenroseTuning.FULL_DROP) * pow(near, PenroseTuning.CLOSENESS_CURVE)

static func boost_reach(drop: float, near: float, distance: float, hole_size: float) -> float:
	var lift: float = clampf(drop / PenroseTuning.FULL_DROP, 0.0, PenroseTuning.MAX_LIFT) * pow(near, PenroseTuning.CLOSENESS_CURVE)
	return maxf(hole_size + lerpf(PenroseTuning.WEAK_REACH, PenroseTuning.FULL_REACH, lift), distance + 40.0)

static func boost_heat(drop: float, near: float) -> float:
	return near * (0.55 + 0.45 * clamp01(drop / PenroseTuning.FULL_DROP))

static func danger_level(gap: float) -> float:
	return clamp01(1.0 - gap / PenroseTuning.DANGER_GAP)


class DiveTime extends RefCounted:
	var scale: float = 1.0
	var slowed_to: float = 1.0
	var released: int = 0

	func _init() -> void:
		reset()

	func reset() -> void:
		scale = 1.0
		slowed_to = 1.0
		released = 0

	func dive(gap: float, fall_speed: float) -> void:
		var slowest: float = minf(1.0, PenroseTuning.CRAWL_SPEED / maxf(0.001, fall_speed))
		scale = lerpf(1.0, slowest, 1.0 - PenroseRules.smooth_step(gap, PenroseTuning.SLOWEST_GAP, PenroseTuning.SLOW_GAP))
		slowed_to = scale
		released = 0

	func release() -> void:
		released += 1
		scale = scale_after(0)

	func scale_after(steps: int) -> float:
		return lerpf(slowed_to, 1.0, PenroseRules.smooth_step(float(released + steps), 0.0, float(PenroseTuning.RELEASE_STEPS)))
