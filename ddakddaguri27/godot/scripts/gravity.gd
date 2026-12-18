class_name Gravity
extends RefCounted

const PULL_SCALE: float = 1700000.0

static func black_hole_pull(hole_size: float, distance: float) -> float:
	return (PULL_SCALE * hole_size) / (distance * distance)

static func speed_to_reach(hole_size: float, from_r: float, to_r: float) -> float:
	return sqrt(maxf(0.0, 2.0 * PULL_SCALE * hole_size * (1.0 / from_r - 1.0 / to_r)))
