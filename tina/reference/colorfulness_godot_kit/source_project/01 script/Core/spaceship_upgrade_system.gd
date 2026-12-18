class_name SpaceshipUpgradeSystem
extends Node

## CSV 열: base_cost × cost_growth^현재 레벨이 다음 구매 비용입니다.
## 효과는 base_effect × effect_growth^획득 레벨으로 계산하고, 주기별 생산 보너스는 기반값에 더합니다.
signal upgrades_changed
signal upgrade_purchased(upgrade_id: StringName, new_level: int)

@export_file("*.csv") var upgrades_csv_path := "res://03 data/tables/spaceship_upgrades.csv"

var definitions: Array[SpaceshipUpgradeDefinition] = []
var levels := {}
var player_state: PlayerState
var ether_controller: EtherController
var essence_controller: EssenceController
var base_ether_per_click := 0.0
var base_cohesion_capacity := 0
var level_cap_bonus := 0
var progression_system: ProgressionSystem

## 의존 객체의 기본 수치를 보관한 뒤, CSV 정의를 읽고 레벨 0 효과를 적용합니다.
func initialize(state: PlayerState, controller: EtherController, essence: EssenceController) -> void:
	player_state = state
	ether_controller = controller
	essence_controller = essence
	base_ether_per_click = controller.ether_per_click
	base_cohesion_capacity = essence.cohesion_capacity
	definitions = CsvGameDataLoader.load_spaceship_upgrades(upgrades_csv_path)
	for definition in definitions:
		levels[definition.upgrade_id] = 0
	_apply_effects()

func get_definitions() -> Array[SpaceshipUpgradeDefinition]:
	return definitions.duplicate()

func bind_progression(system: ProgressionSystem) -> void:
	progression_system = system
	system.progression_changed.connect(func() -> void: upgrades_changed.emit())

func export_state() -> Dictionary:
	return {"levels": levels.duplicate()}

func import_state(state: Dictionary) -> void:
	var saved_levels: Dictionary = state.get("levels", {})
	for definition in definitions:
		levels[definition.upgrade_id] = clampi(int(saved_levels.get(definition.upgrade_id, 0)), 0, get_effective_max_level(definition))
	_apply_effects()
	upgrades_changed.emit()

func get_level(upgrade_id: StringName) -> int:
	return int(levels.get(upgrade_id, 0))

## 합성장치가 올린 추가 상한은 메인 모듈 전체에 공통으로 적용됩니다.
func set_level_cap_bonus(value: int) -> void:
	var next_bonus := maxi(0, value)
	if level_cap_bonus == next_bonus:
		return
	level_cap_bonus = next_bonus
	upgrades_changed.emit()

func get_effective_max_level(definition: SpaceshipUpgradeDefinition) -> int:
	return definition.max_level + level_cap_bonus

func get_next_cost(definition: SpaceshipUpgradeDefinition):
	return definition.get_next_cost(get_level(definition.upgrade_id))

func get_effect(definition: SpaceshipUpgradeDefinition, level: int):
	return definition.get_effect(level)

## 생산 모듈은 레벨 0에서는 생산하지 않고, 레벨 1부터 CSV의 기반 생산량에 배율을 적용합니다.
func get_production_base(definition: SpaceshipUpgradeDefinition, level: int) -> float:
	return definition.production_base if level >= 1 else 0.0

func get_production_bonus(definition: SpaceshipUpgradeDefinition, level: int) -> float:
	return definition.get_production_bonus(level)

func get_effect_text(definition: SpaceshipUpgradeDefinition, level: int) -> String:
	var multiplier_text := "×%s" % EconomyFormat.number(get_effect(definition, level))
	var production_base := get_production_base(definition, level)
	if definition.production_base > 0.0 and production_base <= 0.0:
		return "생산 없음"
	if production_base > 0.0:
		var rate = EconomyNumber.multiply(production_base + get_production_bonus(definition, level), get_effect(definition, level), false)
		return "%s/초" % EconomyFormat.number(rate)
	return multiplier_text

func can_purchase(definition: SpaceshipUpgradeDefinition) -> bool:
	if progression_system != null and not progression_system.is_feature_unlocked(&"module", definition.upgrade_id):
		return false
	if get_level(definition.upgrade_id) >= get_effective_max_level(definition):
		return false
	if not definition.prerequisite_id.is_empty() and get_level(definition.prerequisite_id) == 0:
		return false
	var cost = get_next_cost(definition)
	return player_state.has_ether(cost) if definition.currency == SpaceshipUpgradeDefinition.ETHER else player_state.has_star_essence(cost)

func get_purchase_block_reason(definition: SpaceshipUpgradeDefinition) -> String:
	if progression_system != null and not progression_system.is_feature_unlocked(&"module", definition.upgrade_id):
		return progression_system.get_lock_reason(&"module", definition.upgrade_id)
	if get_level(definition.upgrade_id) >= get_effective_max_level(definition):
		return "최대 레벨"
	if not definition.prerequisite_id.is_empty() and get_level(definition.prerequisite_id) == 0:
		return "선행 모듈 구매 필요"
	return "에테르 부족" if not can_purchase(definition) else ""

## 재화 차감 성공 뒤에만 레벨을 올리고, 네 모듈의 대상 수치를 기본값부터 다시 계산합니다.
func try_purchase(upgrade_id: StringName) -> bool:
	var definition := _find_definition(upgrade_id)
	if definition == null or not can_purchase(definition):
		return false
	var spent := player_state.try_spend_ether(get_next_cost(definition)) if definition.currency == SpaceshipUpgradeDefinition.ETHER else player_state.try_spend_star_essence(get_next_cost(definition))
	if not spent:
		return false
	levels[upgrade_id] = get_level(upgrade_id) + 1
	_apply_effects()
	upgrade_purchased.emit(upgrade_id, get_level(upgrade_id))
	upgrades_changed.emit()
	return true

func _apply_effects() -> void:
	var multipliers := {"ether_per_click": 1.0, "ether_per_second": 1.0, "cohesion_per_second": 1.0, "cohesion_capacity": 1.0}
	var production_bases := {"ether_per_second": 0.0, "cohesion_per_second": 0.0}
	for definition in definitions:
		var target := String(definition.effect_target)
		if multipliers.has(target):
			multipliers[target] = EconomyNumber.multiply(multipliers[target], get_effect(definition, get_level(definition.upgrade_id)), false)
			if production_bases.has(target):
				production_bases[target] += get_production_base(definition, get_level(definition.upgrade_id)) + get_production_bonus(definition, get_level(definition.upgrade_id))
	ether_controller.ether_per_click = EconomyNumber.multiply(base_ether_per_click, multipliers.ether_per_click, false)
	ether_controller.ether_per_second = EconomyNumber.multiply(production_bases.ether_per_second, multipliers.ether_per_second, false)
	essence_controller.cohesion_per_second = EconomyNumber.multiply(production_bases.cohesion_per_second, multipliers.cohesion_per_second, false)
	essence_controller.set_cohesion_capacity(EconomyNumber.multiply(base_cohesion_capacity, multipliers.cohesion_capacity))

func _find_definition(upgrade_id: StringName) -> SpaceshipUpgradeDefinition:
	for definition in definitions:
		if definition.upgrade_id == upgrade_id:
			return definition
	return null
