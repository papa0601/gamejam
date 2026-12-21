class_name Easing
extends RefCounted

static func sine_in_out(t: float) -> float:
	return 0.5 * (1.0 - cos(PI * t))

static func cubic_in(t: float) -> float:
	return t * t * t

static func cubic_out(t: float) -> float:
	var u: float = t - 1.0
	return u * u * u + 1.0

static func cubic_in_out(t: float) -> float:
	if t < 0.5:
		return 4.0 * t * t * t
	return 1.0 - pow(-2.0 * t + 2.0, 3.0) * 0.5

static func quad_in(t: float) -> float:
	return t * t

static func quad_out(t: float) -> float:
	return t * (2.0 - t)

static func back_out(t: float, s: float = 1.70158) -> float:
	var u: float = t - 1.0
	return u * u * ((s + 1.0) * u + s) + 1.0

static func wrap_angle(angle: float) -> float:
	return wrapf(angle, -PI, PI)

static func hex_color(hex: int, alpha: float = 1.0) -> Color:
	var r: float = float((hex >> 16) & 0xFF) / 255.0
	var g: float = float((hex >> 8) & 0xFF) / 255.0
	var b: float = float(hex & 0xFF) / 255.0
	return Color(r, g, b, alpha)
