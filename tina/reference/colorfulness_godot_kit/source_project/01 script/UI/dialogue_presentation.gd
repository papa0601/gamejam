class_name DialoguePresentation
extends Control

## 사용자 의도만 발행합니다. NPC 유효성·대화 우선순위는 조립자와 Director가 확인합니다.
signal talk_requested
signal interaction_requested(npc_id: StringName)

var bubble: DialogueBubble
var lumi_button: Button
var catalog: DialogueCatalog
var npcs: Dictionary = {}
var npc_buttons: Dictionary = {}
var current_context: Dictionary = {}
var current_speaker: StringName
var suspended := false
var interaction_available := false

func setup(data: DialogueCatalog) -> void:
	catalog = data
	z_index = 20
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = preload("res://04 font/ui_theme.tres")
	lumi_button = _make_speaker_button(catalog.speakers[&"lumi"])
	lumi_button.name = "Lumi"
	lumi_button.pressed.connect(func() -> void: talk_requested.emit())
	bubble = DialogueBubble.new()
	bubble.name = "DialogueBubble"
	bubble.z_index = 1
	add_child(bubble)
	bubble.setup(catalog.config)
	_update_positions()

func _make_speaker_button(speaker: DialogueSpeaker) -> Button:
	var button := Button.new()
	button.text = speaker.display_name
	button.icon = speaker.portrait
	button.expand_icon = true
	button.add_theme_font_size_override("font_size", catalog.config.font_size)
	button.custom_minimum_size = Vector2(160, 48)
	button.size = button.custom_minimum_size
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.set_meta("blocks_ether_click", true)
	add_child(button)
	return button

## 월드 씬 교체 시 UI 버튼도 해제하여 이전 NPC 참조를 남기지 않습니다.
func set_planet(view: PlanetView) -> void:
	for button in npc_buttons.values():
		remove_child(button)
		button.queue_free()
	npcs.clear()
	npc_buttons.clear()
	interaction_available = false
	if view == null:
		return
	for npc in view.get_npcs():
		var id: StringName = npc.definition.npc_id
		if id.is_empty() or npcs.has(id) or not catalog.speakers.has(npc.definition.speaker_id):
			push_warning("NPC 정의 또는 중복 ID 오류: %s" % id)
			continue
		npcs[id] = npc
		var button := _make_speaker_button(npc.definition)
		button.name = String(id)
		button.pressed.connect(func() -> void: interaction_requested.emit(id))
		npc_buttons[id] = button
	move_child(bubble, -1)
	var tutorial := get_node_or_null("TutorialPresenter")
	if tutorial != null:
		move_child(tutorial, -1)
	_update_positions()

func show_line(line: DialogueLine, context: Dictionary, token: int) -> void:
	current_context = context
	current_speaker = line.speaker_id
	var speaker: DialogueSpeaker = catalog.speakers[line.speaker_id]
	bubble.show_line(line, speaker, token)
	bubble.suspended = suspended
	bubble.visible = not suspended
	_update_positions()

func clear_dialogue(_dialogue_id: StringName, _context: Dictionary) -> void:
	current_context = {}
	bubble.clear()

func set_suspended(value: bool) -> void:
	suspended = value
	bubble.suspended = value
	bubble.visible = not value and bubble.token >= 0
	_update_positions()

func set_interaction_available(_planet_id: StringName, available: bool) -> void:
	interaction_available = available
	_update_positions()

func _process(_delta: float) -> void:
	_update_positions()

func _world_to_ui(point: Vector2) -> Vector2:
	return get_global_transform_with_canvas().affine_inverse() * (get_viewport().get_canvas_transform() * point)

func _update_positions() -> void:
	if lumi_button == null:
		return
	var area := get_viewport_rect().size
	lumi_button.position = Vector2(area.x - lumi_button.size.x - 32, (area.y - lumi_button.size.y) * 0.5).snapped(Vector2(4, 4))
	lumi_button.visible = not suspended
	for id in npcs:
		var npc: PlanetNPC = npcs[id]
		var button: Button = npc_buttons[id]
		button.visible = is_instance_valid(npc) and npc.is_visible_in_tree() and not suspended
		button.disabled = not interaction_available
		if is_instance_valid(npc):
			button.position = (_world_to_ui(npc.global_position) - Vector2(button.size.x * 0.5, button.size.y)).snapped(Vector2(4, 4))
	if bubble == null or not bubble.visible:
		return
	bubble.size = bubble.preferred_size
	var anchor := lumi_button.position + Vector2(-16, 0)
	var desired := anchor - Vector2(bubble.preferred_size.x, 0)
	if current_speaker != &"lumi":
		var id: StringName = current_context.get("npc_id", &"")
		if npcs.has(id) and is_instance_valid(npcs[id]):
			anchor = _world_to_ui(npcs[id].get_bubble_position())
			desired = anchor - Vector2(bubble.preferred_size.x * 0.5, bubble.preferred_size.y + 16)
	var margins := catalog.config.screen_margins
	var minimum := Vector2(margins.x, margins.y)
	var maximum := (area - bubble.preferred_size - Vector2(margins.z, margins.w)).max(minimum)
	bubble.position = desired.clamp(minimum, maximum).snapped(Vector2(4, 4))
