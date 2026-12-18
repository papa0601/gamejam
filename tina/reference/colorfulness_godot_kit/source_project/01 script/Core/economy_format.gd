class_name EconomyFormat
extends RefCounted

const SI_PREFIXES := ["", "k", "M", "G", "T", "P", "E", "Z", "Y", "R", "Q"]

## 표시만 축약하며 저장값과 계산값은 변경하지 않습니다.
static func number(value) -> String:
	var figure := EconomyNumber.parts(value)
	if figure.m == 0.0:
		return "0"
	if figure.e < 3:
		var small := float(value)
		return str(int(small)) if is_equal_approx(small, roundf(small)) else String.num(small, 2)
	var group := int(floor(float(figure.e) / 3.0))
	if group >= SI_PREFIXES.size():
		return "%.2fe%d" % [figure.m, figure.e]
	var scaled: float = float(figure.m) * pow(10.0, int(figure.e) - group * 3)
	var digits := 2 if absf(scaled) < 10.0 else 1 if absf(scaled) < 100.0 else 0
	return "%s%s" % [String.num(scaled, digits), SI_PREFIXES[group]]
