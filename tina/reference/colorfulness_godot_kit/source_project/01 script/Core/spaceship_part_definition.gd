class_name SpaceshipPartDefinition
extends Resource

const ETHER := &"ether"
const STAR_ESSENCE := &"star_essence"
const EFFECT_TARGETS := [&"ether_capacity", &"travel_speed", &"fuel_efficiency", &"global_level_cap_bonus"]

## spaceship_parts.csv의 한 행을 읽어 만든 정적 파츠 정의입니다.
var part_id: StringName
var display_name := "파츠"
var description := ""
var currency: StringName = ETHER
var base_cost := 1.0
var cost_growth := 1.0
var base_effect := 1.0
var effect_growth := 1.0
var max_level := 1
var effect_target: StringName
var prerequisite_id: StringName

func is_valid_definition() -> bool:
	return not part_id.is_empty() and (currency == ETHER or currency == STAR_ESSENCE) and base_cost > 0.0 and cost_growth > 0.0 and base_effect > 0.0 and effect_growth > 0.0 and max_level > 0 and EFFECT_TARGETS.has(effect_target) and prerequisite_id != part_id

func get_next_cost(current_level: int):
	return EconomyNumber.power(base_cost, cost_growth, current_level, true)

func get_effect(level: int):
	if effect_target == &"travel_speed" or effect_target == &"fuel_efficiency":
		return base_effect * (1.0 + (effect_growth - 1.0) * maxi(0, level))
	return EconomyNumber.power(base_effect, effect_growth, level)
