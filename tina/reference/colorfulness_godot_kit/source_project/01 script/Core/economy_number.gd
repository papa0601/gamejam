class_name EconomyNumber
extends RefCounted

## 작은 값은 기존 정수·실수로, 큰 값은 정규화한 십진 유효숫자와 지수 문자열로 다룹니다.
static func power(base: float, growth: float, level: int, integral := false):
	if base <= 0.0:
		return 0
	var magnitude := log(base) / log(10.0) + maxi(0, level) * log(growth) / log(10.0)
	var exponent := int(floor(magnitude))
	return _pack(pow(10.0, magnitude - exponent), exponent, integral)

static func multiply(left, right, integral := true):
	var a := parts(left)
	var b := parts(right)
	if a.m == 0.0 or b.m == 0.0:
		return 0
	return _pack(a.m * b.m, int(a.e + b.e), integral)

static func add(left, right, integral := true):
	var a := parts(left)
	var b := parts(right)
	if a.m == 0.0:
		return right
	if b.m == 0.0:
		return left
	if a.e < b.e:
		var swap := a
		a = b
		b = swap
	return _pack(a.m + b.m * pow(10.0, b.e - a.e), int(a.e), integral)

static func subtract(left, right):
	if compare(left, right) <= 0:
		return 0
	var a := parts(left)
	var b := parts(right)
	return _pack(a.m - b.m * pow(10.0, b.e - a.e), int(a.e), true)

static func divide_floor(value, divisor: int):
	if divisor <= 0:
		return 0
	if not value is String:
		return int(value) / divisor
	var a := parts(value)
	return _pack(a.m / float(divisor), int(a.e), true)

static func compare(left, right) -> int:
	var a := parts(left)
	var b := parts(right)
	if a.m == 0.0:
		return 0 if b.m == 0.0 else -1
	if b.m == 0.0:
		return 1
	if a.e != b.e:
		return 1 if a.e > b.e else -1
	if a.m == b.m:
		return 0
	return 1 if a.m > b.m else -1

static func minimum(left, right):
	return left if compare(left, right) <= 0 else right

static func ratio(numerator, denominator) -> float:
	if compare(denominator, 0) <= 0:
		return 0.0
	var a := parts(numerator)
	var b := parts(denominator)
	return clampf(a.m / b.m * pow(10.0, clampi(int(a.e - b.e), -300, 300)), 0.0, 1.0)

static func parts(value) -> Dictionary:
	if value is String:
		var fields := String(value).split("e")
		if fields.size() == 2:
			return {"m": float(fields[0]), "e": int(fields[1])}
	var numeric := float(value)
	if numeric <= 0.0:
		return {"m": 0.0, "e": 0}
	var exponent := int(floor(log(numeric) / log(10.0)))
	var mantissa := numeric / pow(10.0, exponent)
	while mantissa >= 10.0:
		mantissa /= 10.0
		exponent += 1
	while mantissa < 1.0:
		mantissa *= 10.0
		exponent -= 1
	return {"m": mantissa, "e": exponent}

static func from_save(value, integral := true):
	if value is String:
		var fields := String(value).split("e")
		if fields.size() == 2 and fields[0].is_valid_float() and fields[1].is_valid_int():
			var mantissa := float(fields[0])
			var exponent := int(fields[1])
			if mantissa >= 1.0 and mantissa < 10.0 and exponent >= 14 and exponent <= 1000000:
				return value
		return 0
	if value is int or value is float:
		return maxi(0, int(value)) if integral else maxf(0.0, float(value))
	return 0

static func _pack(mantissa: float, exponent: int, integral: bool):
	if mantissa <= 0.0:
		return 0
	while mantissa >= 10.0:
		mantissa /= 10.0
		exponent += 1
	while mantissa < 1.0:
		mantissa *= 10.0
		exponent -= 1
	if exponent < 14:
		var value := mantissa * pow(10.0, exponent)
		return roundi(value) if integral else value
	return "%.14fe%d" % [mantissa, exponent]
