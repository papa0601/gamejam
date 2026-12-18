class_name SpaceshipModuleDock
extends HBoxContainer

## 카드 노드는 메인 씬에서 편집하고, 이 스크립트는 구매 상태와 문구만 갱신합니다.
var upgrade_system: Node
var module_buttons := {}
var refresh_scheduled := false

func setup(system: Node) -> void:
	upgrade_system = system
	upgrade_system.upgrades_changed.connect(_request_refresh)
	upgrade_system.player_state.ether_changed.connect(func(_current, _capacity) -> void: _request_refresh())
	_connect_module_buttons()
	_refresh_buttons()

func _connect_module_buttons() -> void:
	for definition in upgrade_system.get_definitions():
		var button := get_node_or_null(NodePath(String(definition.upgrade_id))) as Button
		if button == null:
			push_warning("메인 씬에 모듈 카드가 없습니다: %s" % definition.upgrade_id)
			continue
		var upgrade_id: StringName = definition.upgrade_id
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.clip_text = true
		button.pressed.connect(func() -> void: upgrade_system.try_purchase(upgrade_id))
		module_buttons[upgrade_id] = {"button": button, "definition": definition}

func _request_refresh() -> void:
	if refresh_scheduled:
		return
	refresh_scheduled = true
	call_deferred("_refresh_buttons")

func _refresh_buttons() -> void:
	refresh_scheduled = false
	if upgrade_system == null:
		return
	for upgrade_id in module_buttons:
		var entry: Dictionary = module_buttons[upgrade_id]
		var definition: SpaceshipUpgradeDefinition = entry.definition
		var button: Button = entry.button
		if upgrade_system.progression_system != null and not upgrade_system.progression_system.is_feature_unlocked(&"module", upgrade_id):
			var near: bool = upgrade_system.progression_system.is_next_feature(&"module", upgrade_id)
			button.text = "%s\n%s" % [definition.display_name if near else "미개방 모듈", upgrade_system.get_purchase_block_reason(definition) if near else "잠금"]
			button.tooltip_text = upgrade_system.get_purchase_block_reason(definition) if near else "진행 후 개방"
			button.disabled = true
			continue
		var level: int = upgrade_system.get_level(upgrade_id)
		var max_level: int = upgrade_system.get_effective_max_level(definition)
		var is_max: bool = level >= max_level
		var multiplier := "×%.2f" % upgrade_system.get_effect(definition, level)
		if is_max:
			button.text = "%s\nLv.%d / %d · %s\n최대" % [definition.display_name, level, max_level, multiplier]
			button.disabled = true
			button.tooltip_text = definition.description
			continue
		button.text = "%s\nLv.%d / %d · %s\n에테르 %s" % [definition.display_name, level, max_level, multiplier, EconomyFormat.number(upgrade_system.get_next_cost(definition))]
		button.disabled = not upgrade_system.can_purchase(definition)
		button.tooltip_text = definition.description if button.disabled == false else upgrade_system.get_purchase_block_reason(definition)
