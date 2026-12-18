class_name GunLimits
extends RefCounted

static func limits_at(height: float) -> Dictionary:
	var above: int = -1
	for i in range(GunTuning.LIMITS.size()):
		if GunTuning.LIMITS[i]["height"] >= height:
			above = i
			break
	if above == 0:
		return GunTuning.LIMITS[0].duplicate()
	if above == -1:
		return GunTuning.LIMITS[GunTuning.LIMITS.size() - 1].duplicate()
	var from_row: Dictionary = GunTuning.LIMITS[above - 1]
	var to_row: Dictionary = GunTuning.LIMITS[above]
	var t: float = (height - from_row["height"]) / (to_row["height"] - from_row["height"])
	return {
		"up": lerpf(from_row["up"], to_row["up"], t),
		"side": lerpf(from_row["side"], to_row["side"], t),
		"down": lerpf(from_row["down"], to_row["down"], t),
	}

static func limit(vec: Dictionary, limits: Dictionary) -> Dictionary:
	var out_v: float = vec["out"]
	return {
		"around": vec["around"] * limits["side"],
		"out": out_v * (limits["up"] if out_v > 0.0 else limits["down"]),
	}

static func strength_toward(vec: Dictionary, limits: Dictionary) -> float:
	var size: float = sqrt(vec["around"] * vec["around"] + vec["out"] * vec["out"])
	if size == 0.0:
		return 1.0
	var lim: Dictionary = limit(vec, limits)
	return sqrt(lim["around"] * lim["around"] + lim["out"] * lim["out"]) / size

static func accelerate(now: Dictionary, goal: Dictionary, change: float, limits: Dictionary) -> Dictionary:
	var factor: Dictionary = {
		"around": limits["side"],
		"out": limits["up"] if goal["out"] > 0.0 else limits["down"],
	}
	var aim_around: float = _aim(now["around"], goal["around"], factor["around"])
	var aim_out: float = _aim(now["out"], goal["out"], factor["out"])
	var dx: float = aim_around - now["around"]
	var dy: float = aim_out - now["out"]
	var dist: float = sqrt(dx * dx + dy * dy)
	var t: float = minf(1.0, change / (dist if dist > 0.0 else 1.0))
	var step_v: Dictionary = limit({"around": dx * t, "out": dy * t}, limits)
	return {
		"around": now["around"] + step_v["around"],
		"out": now["out"] + step_v["out"],
	}

static func _aim(speed: float, wanted: float, f: float) -> float:
	var ahead: bool = signf(speed) == signf(wanted) and absf(speed) > absf(wanted)
	return speed + (wanted - speed) * f if ahead else wanted
