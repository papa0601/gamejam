class_name TinaLagrange
extends RefCounted

## [singularity2 연결 코드] 2A: papa 출구 목표에 tina 라그랑주 반경을 쓴다.
## 반경 = data/gravity_config.tres의 r_target(GDD 고도 단위, papa 단위로 그대로 사용). 각도는 papa turn(비행 시작 발판 기준).
const GRAVITY := preload("res://data/gravity_config.tres")

static func target_radius() -> float:
	return GRAVITY.r_target

static func exits(entries: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in entries:
		var d: Dictionary = (e as Dictionary).duplicate()
		d["radius"] = target_radius()
		out.append(d)
	return out
