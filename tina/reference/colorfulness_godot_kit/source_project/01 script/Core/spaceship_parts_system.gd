class_name SpaceshipPartsSystem
extends Node

## 파츠 정의·진행 상태·효과 적용을 소유하며, 재화는 PlayerState 명령으로만 변경합니다.
signal parts_changed
signal part_purchased(part_id: StringName, new_level: int)

@export_file("*.csv") var parts_csv_path := "res://03 data/tables/spaceship_parts.csv"

var definitions: Array[SpaceshipPartDefinition] = []
var levels := {}
var player_state: PlayerState
var spaceship: Spaceship
var upgrade_system: SpaceshipUpgradeSystem
var base_ether_capacity := 0
var base_travel_speed := 0.0
var progression_system: ProgressionSystem

func initialize(state: PlayerState, travelling_spaceship: Spaceship, modules: SpaceshipUpgradeSystem) -> void:
	player_state = state
	spaceship = travelling_spaceship
	upgrade_system = modules
	base_ether_capacity = state.ether_capacity
	base_travel_speed = travelling_spaceship.travel_speed
	definitions = CsvGameDataLoader.load_spaceship_parts(parts_csv_path)
	for definition in definitions:
		levels[definition.part_id] = 0
	_apply_effects()

func get_definitions() -> Array[SpaceshipPartDefinition]:
	return definitions.duplicate()

func bind_progression(system: ProgressionSystem) -> void:
	progression_system = system
	system.progression_changed.connect(func() -> void: parts_changed.emit())

func export_state() -> Dictionary:
	return {"levels": levels.duplicate()}

func import_state(state: Dictionary) -> void:
	var saved_levels: Dictionary = state.get("levels", {})
	var synthesizer := _find_definition(&"mass_synthesizer")
	if synthesizer != null:
		levels[synthesizer.part_id] = clampi(int(saved_levels.get(synthesizer.part_id, 0)), 0, synthesizer.max_level)
	for definition in definitions:
		if definition == synthesizer:
			continue
		levels[definition.part_id] = clampi(int(saved_levels.get(definition.part_id, 0)), 0, get_effective_max_level(definition))
	_apply_effects()
	parts_changed.emit()

func get_level(part_id: StringName) -> int:
	return int(levels.get(part_id, 0))

## 합성장치의 상한 증가는 자신을 제외한 모든 파츠에만 적용합니다.
func get_effective_max_level(definition: SpaceshipPartDefinition) -> int:
	if definition.effect_target == &"global_level_cap_bonus":
		return definition.max_level
	return definition.max_level + get_global_level_cap_bonus()

func get_global_level_cap_bonus() -> int:
	var synthesizer := _find_definition(&"mass_synthesizer")
	return _cap_bonus_at(synthesizer, get_level(synthesizer.part_id)) if synthesizer != null else 0

func get_next_cost(definition: SpaceshipPartDefinition):
	return definition.get_next_cost(get_level(definition.part_id))

func get_fuel_efficiency() -> float:
	var computer := _find_definition(&"spacetime_computer")
	return float(computer.get_effect(get_level(computer.part_id))) if computer != null else 1.0

func can_purchase(definition: SpaceshipPartDefinition) -> bool:
	if progression_system != null and not progression_system.is_feature_unlocked(&"part", definition.part_id):
		return false
	if get_level(definition.part_id) >= get_effective_max_level(definition):
		return false
	if not definition.prerequisite_id.is_empty() and get_level(definition.prerequisite_id) == 0:
		return false
	var cost = get_next_cost(definition)
	return player_state.has_ether(cost) if definition.currency == SpaceshipPartDefinition.ETHER else player_state.has_star_essence(cost)

func get_purchase_block_reason(definition: SpaceshipPartDefinition) -> String:
	if progression_system != null and not progression_system.is_feature_unlocked(&"part", definition.part_id):
		return progression_system.get_lock_reason(&"part", definition.part_id)
	if get_level(definition.part_id) >= get_effective_max_level(definition):
		return "최대 레벨"
	if not definition.prerequisite_id.is_empty() and get_level(definition.prerequisite_id) == 0:
		return "선행 파츠 구매 필요"
	return "재화 부족" if not can_purchase(definition) else ""

func try_purchase(part_id: StringName) -> bool:
	var definition := _find_definition(part_id)
	if definition == null or not can_purchase(definition):
		return false
	var spent := player_state.try_spend_ether(get_next_cost(definition)) if definition.currency == SpaceshipPartDefinition.ETHER else player_state.try_spend_star_essence(get_next_cost(definition))
	if not spent:
		return false
	levels[part_id] = get_level(part_id) + 1
	_apply_effects()
	part_purchased.emit(part_id, get_level(part_id))
	parts_changed.emit()
	return true

## 구매를 거치지 않고 레벨을 설정합니다. 변경할 수 없으면 사유를 반환합니다.
func debug_set_level(part_id: StringName, new_level: int) -> String:
	var definition := _find_definition(part_id)
	if not OS.is_debug_build() or definition == null:
		return "설정할 수 없는 우주선 파츠입니다."
	if spaceship.is_travelling:
		return "항해가 끝난 뒤 우주선 파츠 레벨을 설정하세요."
	if new_level < 0 or new_level > get_effective_max_level(definition):
		return "현재 상한 이내의 레벨을 입력하세요."
	var current_level := get_level(part_id)
	if new_level == current_level:
		return ""
	if new_level > current_level and progression_system != null and not progression_system.is_feature_unlocked(&"part", part_id):
		return progression_system.get_lock_reason(&"part", part_id)
	if new_level > 0 and not definition.prerequisite_id.is_empty() and get_level(definition.prerequisite_id) == 0:
		return "선행 파츠를 1레벨 이상으로 설정하세요."
	for other in definitions:
		if new_level == 0 and other.prerequisite_id == part_id and get_level(other.part_id) > 0:
			return "%s의 레벨을 먼저 0으로 설정하세요." % other.display_name
	if definition.effect_target == &"ether_capacity" and EconomyNumber.compare(player_state.ether, _ether_capacity_at(definition, new_level)) > 0:
		return "에테르를 새 저장 한도 이하로 줄이세요."
	if definition.effect_target == &"global_level_cap_bonus" and new_level < current_level:
		var bonus := _cap_bonus_at(definition, new_level)
		var conflict := _find_level_cap_conflict(definition, bonus)
		if not conflict.is_empty():
			return "%s의 레벨을 새 상한 이하로 줄이세요." % conflict
	levels[part_id] = new_level
	_apply_effects()
	parts_changed.emit()
	return ""

func get_effect_text(definition: SpaceshipPartDefinition, level: int) -> String:
	match definition.effect_target:
		&"ether_capacity":
			return "한도 ×%s" % EconomyFormat.number(definition.get_effect(level))
		&"travel_speed":
			return "속도 ×%s" % EconomyFormat.number(definition.get_effect(level))
		&"fuel_efficiency":
			return "연료 ×%s" % EconomyFormat.number(definition.get_effect(level))
		&"global_level_cap_bonus":
			return "상한 +%d" % roundi(definition.get_effect(level) * level)
	return ""

func _apply_effects() -> void:
	var battery := _find_definition(&"storage_battery")
	var engine := _find_definition(&"gravity_engine")
	player_state.ether_capacity = _ether_capacity_at(battery, get_level(battery.part_id)) if battery != null else base_ether_capacity
	spaceship.travel_speed = base_travel_speed * float(engine.get_effect(get_level(engine.part_id))) if engine != null else base_travel_speed
	if upgrade_system != null:
		upgrade_system.set_level_cap_bonus(get_global_level_cap_bonus())
	player_state.publish_snapshot()

func _ether_capacity_at(battery: SpaceshipPartDefinition, level: int):
	return EconomyNumber.multiply(base_ether_capacity, battery.get_effect(level))

func _cap_bonus_at(synthesizer: SpaceshipPartDefinition, level: int) -> int:
	return roundi(synthesizer.get_effect(level) * level)

func _find_level_cap_conflict(synthesizer: SpaceshipPartDefinition, bonus: int) -> String:
	for definition in definitions:
		if definition != synthesizer and get_level(definition.part_id) > definition.max_level + bonus:
			return definition.display_name
	if upgrade_system != null:
		for definition in upgrade_system.get_definitions():
			if upgrade_system.get_level(definition.upgrade_id) > definition.max_level + bonus:
				return definition.display_name
	return ""

func _find_definition(part_id: StringName) -> SpaceshipPartDefinition:
	for definition in definitions:
		if definition.part_id == part_id:
			return definition
	return null
