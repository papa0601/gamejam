class_name SpaceshipPartsDock
extends VBoxContainer

## 기존 업그레이드 패널의 파츠 행을 재사용해 구매 상태와 문구만 갱신합니다.
var parts_system: SpaceshipPartsSystem
var part_buttons := {}
var refresh_scheduled := false

func setup(system: SpaceshipPartsSystem) -> void:
	parts_system = system
	parts_system.parts_changed.connect(_request_refresh)
	parts_system.player_state.ether_changed.connect(func(_current, _capacity) -> void: _request_refresh())
	parts_system.player_state.star_essence_changed.connect(func(_current) -> void: _request_refresh())
	_connect_part_buttons()
	_refresh_buttons()

func _connect_part_buttons() -> void:
	for definition in parts_system.get_definitions():
		var button := get_node_or_null(NodePath(String(definition.part_id))) as Button
		if button == null:
			push_warning("업그레이드 패널에 파츠 카드가 없습니다: %s" % definition.part_id)
			continue
		var part_id: StringName = definition.part_id
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.clip_text = true
		button.pressed.connect(func() -> void: parts_system.try_purchase(part_id))
		part_buttons[part_id] = {"button": button, "definition": definition}

func _request_refresh() -> void:
	if refresh_scheduled:
		return
	refresh_scheduled = true
	call_deferred("_refresh_buttons")

func _refresh_buttons() -> void:
	refresh_scheduled = false
	for part_id in part_buttons:
		var entry: Dictionary = part_buttons[part_id]
		var definition: SpaceshipPartDefinition = entry.definition
		var button: Button = entry.button
		if parts_system.progression_system != null and not parts_system.progression_system.is_feature_unlocked(&"part", part_id):
			var near := parts_system.progression_system.is_next_feature(&"part", part_id)
			button.text = "%s\n%s" % [definition.display_name if near else "미개방 파츠", parts_system.get_purchase_block_reason(definition) if near else "잠금"]
			button.tooltip_text = parts_system.get_purchase_block_reason(definition) if near else "진행 후 개방"
			button.disabled = true
			continue
		var level: int = parts_system.get_level(part_id)
		var max_level: int = parts_system.get_effective_max_level(definition)
		var effect: String = parts_system.get_effect_text(definition, level)
		if level >= max_level:
			button.text = "%s · Lv.%d / %d\n%s\n최대" % [definition.display_name, level, max_level, effect]
			button.disabled = true
			button.tooltip_text = definition.description
			continue
		var currency := "에테르" if definition.currency == SpaceshipPartDefinition.ETHER else "별빛 정수"
		button.text = "%s · Lv.%d / %d\n%s\n%s %s" % [definition.display_name, level, max_level, effect, currency, EconomyFormat.number(parts_system.get_next_cost(definition))]
		button.disabled = not parts_system.can_purchase(definition)
		button.tooltip_text = definition.description if button.disabled == false else parts_system.get_purchase_block_reason(definition)
