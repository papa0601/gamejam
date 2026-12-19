class_name Tidal
extends RefCounted

static func tidal_stretch(gap: float) -> float:
	var near: float = clampf(1.0 - gap / GimmickTuning.STRETCH_START, 0.0, 1.0)
	return 1.0 + GimmickTuning.STRETCH_EXTRA * pow(near, GimmickTuning.STRETCH_CURVE)

static func tidal_width(stretch: float) -> float:
	return pow(stretch, -0.42)
