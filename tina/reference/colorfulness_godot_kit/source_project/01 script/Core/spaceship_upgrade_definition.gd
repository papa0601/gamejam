class_name SpaceshipUpgradeDefinition
extends Resource

const ETHER := &"ether"
const STAR_ESSENCE := &"star_essence"
const EFFECT_TARGETS := [&"ether_per_click", &"ether_per_second", &"cohesion_per_second", &"cohesion_capacity"]

## spaceship_upgrades.csv의 한 행을 읽어 만든 정적 모듈 정의입니다.
var upgrade_id: StringName
var display_name := "모듈"
var description := ""
var currency: StringName = ETHER
var base_cost := 1.0
var cost_growth := 1.0
var base_effect := 1.0
var effect_growth := 1.0
var production_base := 0.0
var production_bonus_interval := 0
var production_bonus_amount := 0.0
var production_bonus_cap := 0.0
var production_early_growth := 0.0
var production_early_growth_levels := 0
var max_level := 1
var effect_target: StringName
var prerequisite_id: StringName

func is_valid_definition() -> bool:
	var no_bonus := production_bonus_interval == 0 and production_bonus_amount == 0.0 and production_bonus_cap == 0.0
	var periodic_bonus := production_bonus_interval > 0 and production_bonus_amount > 0.0 and production_bonus_cap >= production_bonus_amount and production_base > 0.0 and (effect_target == &"ether_per_second" or effect_target == &"cohesion_per_second")
	var no_early_growth := production_early_growth_levels == 0 and production_early_growth == 0.0
	var valid_early_growth := production_early_growth_levels > 0 and production_early_growth > 1.0 and production_early_growth <= effect_growth and production_base > 0.0 and (effect_target == &"ether_per_second" or effect_target == &"cohesion_per_second")
	return not upgrade_id.is_empty() and (currency == ETHER or currency == STAR_ESSENCE) and base_cost > 0.0 and cost_growth > 0.0 and base_effect > 0.0 and effect_growth > 0.0 and production_base >= 0.0 and max_level > 0 and EFFECT_TARGETS.has(effect_target) and prerequisite_id != upgrade_id and (no_bonus or periodic_bonus) and (no_early_growth or valid_early_growth)

func get_next_cost(current_level: int):
	return EconomyNumber.power(base_cost, cost_growth, current_level, true)

func get_effect(level: int):
	if production_early_growth_levels > 0:
		var early_level := mini(maxi(0, level), production_early_growth_levels)
		var later_level := maxi(0, level - early_level)
		return EconomyNumber.multiply(EconomyNumber.power(base_effect, production_early_growth, early_level), EconomyNumber.power(1.0, effect_growth, later_level), false)
	return EconomyNumber.power(base_effect, effect_growth, level)

func get_production_bonus(level: int) -> float:
	return minf(floori(maxi(0, level) / production_bonus_interval) * production_bonus_amount, production_bonus_cap) if production_bonus_interval > 0 else 0.0
