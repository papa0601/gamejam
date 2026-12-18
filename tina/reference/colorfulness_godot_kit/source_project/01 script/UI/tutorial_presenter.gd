class_name TutorialPresenter
extends Control

## 현재 목표를 기존 화면 위에 표시하고 최초 조작 유도의 버튼 제한을 관리합니다.
signal guidance_skipped

var quest_system: QuestSystem
var main
var label: Label
var skip_button: Button
var _last_key := ""
var _restricted: Array[Button] = []
var _highlighted: Button
var _original_modulate := Color.WHITE
var _shield: Control
var config: TutorialPresentationConfig = preload("res://03 data/config/tutorial_presentation.tres")

func setup(quests: QuestSystem, root: Node2D) -> void:
	quest_system = quests
	main = root
	if config == null or not config.is_valid_definition():
		push_error("튜토리얼 표시 설정 오류")
		return
	theme = preload("res://04 font/ui_theme.tres")
	z_index = 60
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shield = Control.new()
	_shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shield.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_shield)
	var box := HBoxContainer.new()
	box.z_index = 1
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101827")
	style.border_color = Color("7ee7ff")
	style.set_border_width_all(1)
	box.draw.connect(func() -> void: box.draw_style_box(style, Rect2(Vector2.ZERO, box.size)))
	box.position = Vector2(config.position)
	box.custom_minimum_size = Vector2(config.size)
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size = Vector2(config.text_width, config.size.y)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", config.font_size)
	box.add_child(label)
	skip_button = Button.new()
	skip_button.text = "안내 건너뛰기"
	skip_button.custom_minimum_size = Vector2(config.button_width, config.size.y)
	skip_button.add_theme_font_size_override("font_size", config.button_font_size)
	box.add_child(skip_button)
	skip_button.pressed.connect(func() -> void:
		quest_system.skip_guidance()
		guidance_skipped.emit())
	quest_system.guidance_changed.connect(refresh)
	main.get_node("PlayerState").ether_changed.connect(func(_current, _capacity) -> void: refresh())
	main.get_node("MemorySystem").memory_piece_dropped.connect(func(_piece: MemoryPiece, _planet: CsvPlanetData) -> void: refresh())
	main.memory_restore_panel.view_changed.connect(refresh)
	main.map.visibility_changed.connect(refresh)
	main.spaceship_upgrade_panel.visibility_changed.connect(refresh)
	main.lumi_upgrade_panel.visibility_changed.connect(refresh)
	get_viewport().size_changed.connect(refresh)
	if main.dialogue_director != null:
		main.dialogue_director.line_started.connect(func(_line: DialogueLine, _context: Dictionary, _token: int) -> void: call_deferred("refresh"))
		main.dialogue_director.suspension_changed.connect(func(_suspended: bool) -> void: call_deferred("refresh"))
	refresh()

func refresh() -> void:
	if is_instance_valid(_highlighted):
		_highlighted.modulate = _original_modulate
	_highlighted = null
	for button in _restricted:
		if is_instance_valid(button):
			button.disabled = false
	_restricted.clear()
	_clear_shield()
	var objective := quest_system.get_active_objective()
	visible = not objective.is_empty()
	if not visible:
		if main.dialogue_director != null:
			main.dialogue_director.cancel_context(&"tutorial")
		return
	label.text = String(objective.objective_text)
	var key := "%s:%s" % [objective.quest_id, objective.step]
	if key != _last_key:
		_last_key = key
		if not String(objective.dialogue_id).is_empty() and main.dialogue_director != null:
			main.dialogue_director.cancel_context(&"tutorial")
			main.dialogue_director.request_dialogue(StringName(objective.dialogue_id), {"context_id": &"tutorial", "event_key": key})
	_apply_initial_focus(objective)

func _apply_initial_focus(objective: Dictionary) -> void:
	if String(objective.quest_id) != "intro":
		return
	var kind := String(objective.objective_kind)
	var ether = main.player_state.ether
	var has_faded := false
	for piece in main.memory_system.inventory:
		if piece.is_faded:
			has_faded = true
			break
	var destination: CsvPlanetData = main.memory_system.planet_order[1]
	var route_fuel: int = main.navigation_system.get_fuel_cost(main.spaceship.galactic_position, destination.galactic_position)
	var lens: SpaceshipUpgradeDefinition = main.spaceship_upgrade_system.get_definitions()[0]
	var lens_cost = main.spaceship_upgrade_system.get_next_cost(lens)
	var restrict: bool = kind == "manual_ether" or kind == "module_level" and EconomyNumber.compare(ether, lens_cost) >= 0 or kind == "faded_restored" and has_faded or kind == "planet_arrived" and main.memory_system.is_planet_navigation_unlocked(destination) and EconomyNumber.compare(ether, route_fuel) >= 0
	if not restrict:
		return
	if main.spaceship_upgrade_panel.visible or main.lumi_upgrade_panel.visible or main.map.visible:
		return
	var allow := "" if kind == "manual_ether" else "" if kind == "module_level" else "MemoryRestoreButton" if kind == "faded_restored" else "MapButton"
	var focus_path := "CanvasLayer/Canvas/SpaceshipModuleDock/collector_lens" if kind == "module_level" else "CanvasLayer/Canvas/%s" % allow
	var focus := main.get_node_or_null(focus_path) as Button
	if kind == "faded_restored" and main.memory_restore_panel.visible:
		focus = _get_memory_focus()
	if kind != "manual_ether" and (focus == null or not focus.is_visible_in_tree()):
		return
	if focus != null:
		_highlighted = focus
		_original_modulate = focus.modulate
		focus.modulate = Color(1.0, 0.9, 0.55)
	for name in ["MapButton", "MemoryRestoreButton", "SpaceshipUpgradeButton", "LumiButton"]:
		if name == allow:
			continue
		var button := main.get_node_or_null("CanvasLayer/Canvas/%s" % name) as Button
		if button != null and not button.disabled:
			button.disabled = true
			_restricted.append(button)
	if kind == "manual_ether":
		_block_other_buttons(main.get_node("CanvasLayer/Canvas"))
	else:
		var holes: Array[Rect2] = [_local_rect(focus), _local_rect(skip_button)]
		var bubble: Control = main.dialogue_presentation.bubble
		if bubble.visible:
			holes.append(_local_rect(bubble))
		if main.memory_restore_panel.visible:
			holes.append(_local_rect(main.memory_restore_panel.back_button))
			for tab in main.memory_restore_panel.category_view.get_node("CategoryButtons").get_children():
				holes.append(_local_rect(tab))
			if main.memory_restore_panel.current_view == MemoryCollectionPanel.View.LIST:
				holes.append(_local_rect(main.memory_restore_panel.get_node("Margin/VBox/ListView/Footer/CategoryButton")))
			elif main.memory_restore_panel.current_view == MemoryCollectionPanel.View.DETAIL:
				holes.append(_local_rect(main.memory_restore_panel.get_node("Margin/VBox/DetailView/Footer/ListButton")))
		_build_shield(holes)

func _clear_shield() -> void:
	for child in _shield.get_children():
		_shield.remove_child(child)
		child.queue_free()

func _local_rect(control: Control) -> Rect2:
	var rect := control.get_global_rect()
	return Rect2(rect.position - get_global_rect().position, rect.size)

func _add_blocker(rect: Rect2) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var blocker := Control.new()
	blocker.position = rect.position
	blocker.size = rect.size
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.set_meta("blocks_ether_click", true)
	_shield.add_child(blocker)

func _build_shield(holes: Array[Rect2]) -> void:
	var xs: Array[float] = [0.0, size.x]
	var ys: Array[float] = [0.0, size.y]
	for hole in holes:
		xs.append(clampf(hole.position.x, 0.0, size.x))
		xs.append(clampf(hole.end.x, 0.0, size.x))
		ys.append(clampf(hole.position.y, 0.0, size.y))
		ys.append(clampf(hole.end.y, 0.0, size.y))
	xs.sort()
	ys.sort()
	for xi in xs.size() - 1:
		for yi in ys.size() - 1:
			var rect := Rect2(xs[xi], ys[yi], xs[xi + 1] - xs[xi], ys[yi + 1] - ys[yi])
			if rect.size.x <= 0.0 or rect.size.y <= 0.0:
				continue
			var center := rect.get_center()
			if holes.any(func(hole: Rect2) -> bool: return hole.has_point(center)):
				continue
			_add_blocker(rect)

func _block_other_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is BaseButton and child != skip_button and child.is_visible_in_tree() and child.name != "CloseButton" and child.name != "BackButton" and not main.dialogue_presentation.bubble.is_ancestor_of(child):
			_add_blocker(_local_rect(child))
		_block_other_buttons(child)

func _get_memory_focus() -> Button:
	var panel: MemoryCollectionPanel = main.memory_restore_panel
	match panel.current_view:
		MemoryCollectionPanel.View.CATEGORY:
			return panel.get_node_or_null("Margin/VBox/CategoryView/CategoryButtons/FadedButton") as Button
		MemoryCollectionPanel.View.LIST:
			if not panel.shows_faded_pieces:
				return null
			var index := 0
			for piece in main.memory_system.inventory:
				if piece.is_faded and not piece.restored:
					if String(piece.source.fragment_id) == "terra_origin":
						return panel.item_list.get_child(index) as Button
					index += 1
		MemoryCollectionPanel.View.DETAIL:
			if panel.selected_piece != null and panel.selected_piece.source != null and String(panel.selected_piece.source.fragment_id) == "terra_origin" and not panel.restore_button.disabled:
				return panel.restore_button
	return null
