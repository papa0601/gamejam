class_name LumiUpgradeDock
extends VBoxContainer

## 루미 두 알고리즘의 레벨·효과·색채 에너지 비용을 표시하고 구매 명령을 전달합니다.
var lumi_system: LumiSystem
var buttons := {}

func setup(system: LumiSystem) -> void:
	lumi_system = system
	lumi_system.lumi_changed.connect(_refresh)
	lumi_system.player_state.color_energy_changed.connect(func(_energies: Dictionary) -> void: _refresh())
	_create_buttons()
	_refresh()

func _create_buttons() -> void:
	for algorithm_id in [LumiSystem.OBSERVATION, LumiSystem.ANALYSIS]:
		var button := Button.new()
		button.name = String(algorithm_id)
		button.custom_minimum_size = Vector2(0, 96)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_OFF
		button.clip_text = true
		button.pressed.connect(func() -> void: lumi_system.try_purchase(algorithm_id))
		add_child(button)
		buttons[algorithm_id] = button

func _refresh() -> void:
	if lumi_system == null:
		return
	for algorithm_id in buttons:
		var button: Button = buttons[algorithm_id]
		if lumi_system.progression_system != null and not lumi_system.progression_system.is_feature_unlocked(&"lumi", algorithm_id):
			var near := lumi_system.progression_system.is_next_feature(&"lumi", algorithm_id)
			button.text = "%s\n%s" % [lumi_system.get_algorithm_display_name(algorithm_id) if near else "미개방 알고리즘", lumi_system.get_purchase_block_reason(algorithm_id) if near else "잠금"]
			button.tooltip_text = lumi_system.get_purchase_block_reason(algorithm_id) if near else "진행 후 개방"
			button.disabled = true
			continue
		var level := lumi_system.get_level(algorithm_id)
		var max_level := lumi_system.get_purchase_max_level(algorithm_id)
		var effect := lumi_system.get_effect_text(algorithm_id, level)
		if level >= max_level:
			button.text = "%s\nLv.%d / %d · %s\n최대" % [lumi_system.get_algorithm_display_name(algorithm_id), level, max_level, effect]
			button.disabled = true
			button.tooltip_text = lumi_system.get_purchase_block_reason(algorithm_id)
			continue
		var cost := _format_cost(lumi_system.get_next_cost(algorithm_id))
		button.text = "%s\nLv.%d / %d · %s\n%s" % [lumi_system.get_algorithm_display_name(algorithm_id), level, max_level, effect, cost]
		button.disabled = not lumi_system.can_purchase(algorithm_id)
		button.tooltip_text = lumi_system.get_purchase_block_reason(algorithm_id) if button.disabled else ""

func _format_cost(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for color_id in PlayerState.COLOR_ENERGY_ORDER:
		var amount := int(cost.get(color_id, 0))
		if amount > 0:
			parts.append("%s %s" % [PlayerState.COLOR_ENERGY_INFO[color_id].name, EconomyFormat.number(amount)])
	return ", ".join(parts) if not parts.is_empty() else "무료"
