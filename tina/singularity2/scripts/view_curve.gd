class_name ViewCurve
extends RefCounted

const VIEWS: Array[Dictionary] = [
	{"radius": 400.0, "zoom": 1.0, "hole_y": 690.0},
	{"radius": 720.0, "zoom": 0.76, "hole_y": 715.0},
	{"radius": 920.0, "zoom": 0.68, "hole_y": 725.0},
	{"radius": 1150.0, "zoom": 0.6, "hole_y": 860.0},
	{"radius": 1500.0, "zoom": 0.52, "hole_y": 990.0},
	{"radius": 2300.0, "zoom": 0.52, "hole_y": 1406.0},
	{"radius": 2750.0, "zoom": 0.45, "hole_y": 1517.5},
	{"radius": 17000.0, "zoom": 0.45, "hole_y": 7930.0},
]

static func view_at(radius: float) -> Dictionary:
	var above: int = -1
	for i in range(VIEWS.size()):
		if VIEWS[i]["radius"] >= radius:
			above = i
			break
	if above == 0:
		return VIEWS[0].duplicate()
	if above == -1:
		return VIEWS[VIEWS.size() - 1].duplicate()
	var from_v: Dictionary = VIEWS[above - 1]
	var to_v: Dictionary = VIEWS[above]
	var t: float = (radius - from_v["radius"]) / (to_v["radius"] - from_v["radius"])
	return {
		"zoom": lerpf(from_v["zoom"], to_v["zoom"], t),
		"hole_y": lerpf(from_v["hole_y"], to_v["hole_y"], t),
	}
