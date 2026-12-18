class_name LumiObservationDefinition
extends Resource

## lumi_observation.csv의 레벨별 탐사 등급 가중치 정의입니다.
var weights_by_level: Array[PackedFloat32Array] = []
var restoration_bonus_by_level: PackedInt32Array = PackedInt32Array()
var cost_by_level: Array[Dictionary] = []

func is_valid_definition() -> bool:
	if weights_by_level.is_empty():
		return false
	for weights in weights_by_level:
		if weights.size() != 4:
			return false
		var total := 0.0
		for weight in weights:
			if weight < 0.0:
				return false
			total += weight
		if total <= 0.0:
			return false
	if not restoration_bonus_by_level.is_empty() and restoration_bonus_by_level.size() != weights_by_level.size():
		return false
	if not cost_by_level.is_empty() and cost_by_level.size() != weights_by_level.size():
		return false
	for bonus in restoration_bonus_by_level:
		if bonus < 0:
			return false
	for cost in cost_by_level:
		for color_id in cost:
			if not FadedMemoryData.COLOR_ENERGY_IDS.has(str(color_id)) or int(cost[color_id]) < 0:
				return false
	return true

func get_weights(level: int) -> PackedFloat32Array:
	if weights_by_level.is_empty():
		return PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
	return weights_by_level[clampi(level, 0, weights_by_level.size() - 1)]

func get_restoration_bonus(level: int) -> int:
	if restoration_bonus_by_level.is_empty():
		return 0
	return restoration_bonus_by_level[clampi(level, 0, restoration_bonus_by_level.size() - 1)]

func get_cost(level: int) -> Dictionary:
	if cost_by_level.is_empty():
		return {}
	return cost_by_level[clampi(level, 0, cost_by_level.size() - 1)].duplicate()
