class_name MemoryCollectionPanel
extends PanelContainer

## 기억 목록과 선택한 기억의 상세 정보를 표시합니다.
signal view_changed
enum View { CATEGORY, LIST, DETAIL, CATALOG }

const MEMORY_CARD_SCENE := preload("res://05 components/UI/memory_card.tscn")

var memory_system: MemorySystem
var player_state: PlayerState
var current_view := View.LIST
var shows_faded_pieces := true
var selected_piece: MemoryPiece
var _catalog_entry: Dictionary = {}

@onready var title_label: Label = $Margin/VBox/Header/Title
@onready var back_button: Button = $Margin/VBox/Header/BackButton
@onready var category_view: VBoxContainer = $Margin/VBox/CategoryView
@onready var list_view: VBoxContainer = $Margin/VBox/ListView
@onready var detail_view: VBoxContainer = $Margin/VBox/DetailView
@onready var item_list: GridContainer = $Margin/VBox/ListView/Scroll/ItemList
@onready var list_description: Label = $Margin/VBox/ListView/Description
@onready var detail_content: VBoxContainer = $Margin/VBox/DetailView/Scroll/Content
@onready var restore_button: Button = $Margin/VBox/DetailView/Footer/RestoreButton

func _ready() -> void:
	visible = false
	back_button.pressed.connect(_go_back)
	$Margin/VBox/CategoryView/CategoryButtons/FadedButton.pressed.connect(func() -> void: _select_kind(true))
	$Margin/VBox/CategoryView/CategoryButtons/FragmentButton.pressed.connect(func() -> void: _select_kind(false))
	$Margin/VBox/ListView/Footer/CategoryButton.pressed.connect(_toggle_catalog)
	$Margin/VBox/DetailView/Footer/ListButton.pressed.connect(_go_back)
	# 기존 종류 버튼의 경로를 유지하고 목록·상세 아래의 상시 탭으로 사용합니다.
	$Margin/VBox.move_child(category_view, -1)
	category_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	category_view.alignment = BoxContainer.ALIGNMENT_END
	list_view.size_flags_vertical = Control.SIZE_FILL
	$Margin/VBox/ListView/Scroll.size_flags_vertical = Control.SIZE_FILL
	category_view.get_node("Description").hide()
	category_view.get_node("Fill").hide()
	for tab in category_view.get_node("CategoryButtons").get_children():
		tab.toggle_mode = true
		tab.custom_minimum_size.y = 40
		tab.add_theme_font_size_override("font_size", 20)
	$Margin/VBox/ListView/Footer/CategoryButton.text = "전체 도감"
	list_description.hide()
	restore_button.pressed.connect(_on_restore_pressed)
	_show_list(true)

## 게임 상태 신호를 연결해 모든 단계에서 표시와 행동 가능 여부를 최신으로 유지합니다.
func setup(system: MemorySystem, state: PlayerState) -> void:
	memory_system = system
	player_state = state
	memory_system.memory_piece_dropped.connect(_on_inventory_changed)
	memory_system.restoration_updated.connect(_on_restoration_updated)
	memory_system.memory_restored.connect(_on_restoration_updated)
	player_state.star_essence_changed.connect(_on_player_resource_changed)
	player_state.color_energy_changed.connect(_on_player_resource_changed)

## 패널을 열면 빛바랜 기억 조각 목록을 바로 표시합니다.
func open() -> void:
	visible = true
	_show_list(true)

## 열린 패널을 닫고 선택 상태를 초기화합니다.
func close() -> void:
	visible = false
	selected_piece = null
	_catalog_entry = {}
	view_changed.emit()

func _show_categories() -> void:
	_show_current_list()

func _select_kind(faded: bool) -> void:
	var in_catalog := current_view == View.CATALOG or not _catalog_entry.is_empty()
	shows_faded_pieces = faded
	if in_catalog:
		_show_catalog()
	else:
		_show_list(faded)

func _toggle_catalog() -> void:
	if current_view == View.CATALOG:
		_show_current_list()
	else:
		_show_catalog()

func _show_list(faded: bool) -> void:
	shows_faded_pieces = faded
	selected_piece = null
	_catalog_entry = {}
	current_view = View.LIST
	title_label.text = "빛바랜 기억 조각" if faded else "기억 파편"
	back_button.text = "닫기"
	category_view.visible = true
	list_view.visible = true
	detail_view.visible = false
	list_description.text = "복원할 항목을 선택하세요."
	item_list.columns = 2
	_update_tabs()
	_refresh_list()
	view_changed.emit()

func _show_catalog() -> void:
	_catalog_entry = {}
	current_view = View.CATALOG
	selected_piece = null
	title_label.text = "기억 조각 도감" if shows_faded_pieces else "기억 파편 도감"
	back_button.text = "← 이전"
	category_view.visible = true
	list_view.visible = true
	detail_view.visible = false
	list_description.text = "지금까지 획득한 종류와 레벨"
	item_list.columns = 2
	_update_tabs()
	_refresh_catalog()
	view_changed.emit()

func _show_current_list() -> void:
	_show_list(shows_faded_pieces)

func _show_detail(piece: MemoryPiece) -> void:
	_catalog_entry = {}
	restore_button.show()
	$Margin/VBox/DetailView/Footer/ListButton.text = "목록으로"
	selected_piece = piece
	current_view = View.DETAIL
	title_label.text = "기억 복원"
	back_button.text = "← 이전"
	category_view.visible = true
	list_view.visible = false
	detail_view.visible = true
	_refresh_detail()
	_update_tabs()
	view_changed.emit()

func _go_back() -> void:
	match current_view:
		View.CATEGORY:
			close()
		View.LIST:
			close()
		View.DETAIL:
			if _catalog_entry.is_empty():
				_show_current_list()
			else:
				_show_catalog()
		View.CATALOG:
			_show_current_list()

func _update_tabs() -> void:
	category_view.get_node("CategoryButtons/FadedButton").set_pressed_no_signal(shows_faded_pieces)
	category_view.get_node("CategoryButtons/FragmentButton").set_pressed_no_signal(not shows_faded_pieces)
	$Margin/VBox/ListView/Footer/CategoryButton.text = "복원 목록" if current_view == View.CATALOG else "전체 도감"

func _refresh_list() -> void:
	if not is_instance_valid(item_list) or memory_system == null:
		return
	for child in item_list.get_children():
		item_list.remove_child(child)
		child.queue_free()
	var matching_count := 0
	for piece in memory_system.inventory:
		if piece.is_faded == shows_faded_pieces and not piece.restored:
			item_list.add_child(_create_piece_button(piece))
			matching_count += 1
	for entry in memory_system.get_restored_entries(shows_faded_pieces):
		item_list.add_child(_create_archive_button(entry))
		matching_count += 1
	if matching_count == 0:
		item_list.columns = 1
		var empty_label := Label.new()
		empty_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		empty_label.text = "아직 획득한 %s 없습니다." % ("기억 조각이" if shows_faded_pieces else "기억 파편이")
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		item_list.add_child(empty_label)

func _create_piece_button(piece: MemoryPiece, opens_restoration := true) -> Button:
	var item_button = MEMORY_CARD_SCENE.instantiate()
	var status := "Lv.%d · %s" % [piece.level, "복원 완료" if piece.restored else "복원도\n%d / %d" % [min(piece.restoration, piece.restoration_requirement), piece.restoration_requirement]]
	item_button.configure(
		piece.source.texture if piece.source != null else null,
		piece.display_name(), status, "%s · Lv.%d" % [piece.display_name(), piece.level])
	if opens_restoration:
		item_button.pressed.connect(func() -> void: _show_detail(piece))
	return item_button

func _create_archive_button(entry: Dictionary) -> Button:
	var source: MemoryFragmentData = entry.source
	var piece := memory_system.make_restored_preview(source, int(entry.level), shows_faded_pieces)
	var item_button := _create_piece_button(piece)
	item_button.get_node("Content/Status").text = "Lv.%d\n복원 완료 ×%d" % [piece.level, int(entry.count)]
	return item_button

func _refresh_catalog() -> void:
	if not is_instance_valid(item_list) or memory_system == null:
		return
	for child in item_list.get_children():
		item_list.remove_child(child)
		child.queue_free()
	for index in memory_system.planet_order.size():
		var planet := memory_system.planet_order[index]
		var known := not memory_system.get_discovered_levels(planet.planet_memory_fragment.fragment_id, true).is_empty()
		for fragment in planet.memory_fragment_drops:
			known = known or not memory_system.get_discovered_levels(fragment.fragment_id, false).is_empty()
		var planet_text := "행성 %02d · %s" % [index + 1, planet.display_name if known else "???"]
		if shows_faded_pieces:
			_append_catalog_entry(planet.planet_memory_fragment, true, planet_text)
		else:
			for fragment in planet.memory_fragment_drops:
				_append_catalog_entry(fragment, false, planet_text)

func _append_catalog_entry(source: MemoryFragmentData, faded: bool, planet_text: String) -> void:
	if source == null:
		return
	var levels := memory_system.get_discovered_levels(source.fragment_id, faded)
	var preview := memory_system.make_restored_preview(source, levels[0] if not levels.is_empty() else 1, faded)
	var card := _create_piece_button(preview, false)
	card.pressed.connect(func() -> void: _show_catalog_detail(source, faded, planet_text))
	card.set_meta("catalog_source_id", source.fragment_id)
	card.set_meta("catalog_is_faded", faded)
	card.get_node("Content/Name").text = planet_text + "\n" + (source.display_name if not levels.is_empty() else "???")
	card.tooltip_text = planet_text + "\n" + (source.display_name if not levels.is_empty() else "???")
	if levels.is_empty():
		card.get_node("Content/SpriteSlot").texture = null
		card.get_node("Content/Status").text = "???\nLv.???"
	else:
		var level_text: PackedStringArray = []
		var restored_count := 0
		for level in levels:
			level_text.append(str(level))
			restored_count += memory_system.get_restored_count(source.fragment_id, level, faded)
		var status: Label = card.get_node("Content/Status")
		status.text = "획득 Lv.%s\n복원 완료 %d" % [", ".join(level_text), restored_count]
		status.clip_text = true
		status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		card.tooltip_text += "\n" + status.text
	item_list.add_child(card)

func _show_catalog_detail(source: MemoryFragmentData, faded: bool, planet_text: String) -> void:
	selected_piece = null
	_catalog_entry = {"source": source, "faded": faded, "planet": planet_text}
	current_view = View.DETAIL
	title_label.text = "기억 조각 도감" if faded else "기억 파편 도감"
	$Margin/VBox/DetailView/Footer/ListButton.text = "도감으로"
	back_button.text = "← 이전"
	list_view.hide()
	detail_view.show()
	restore_button.hide()
	_refresh_detail()
	_update_tabs()
	view_changed.emit()

func _refresh_catalog_detail() -> void:
	for child in detail_content.get_children():
		detail_content.remove_child(child)
		child.queue_free()
	var source: MemoryFragmentData = _catalog_entry.source
	var levels := memory_system.get_discovered_levels(source.fragment_id, _catalog_entry.faded)
	var text := "%s\n%s" % [_catalog_entry.planet, source.display_name if not levels.is_empty() else "???"]
	if levels.is_empty():
		text += "\n\n아직 획득하지 않은 기억입니다.\nLv.???"
	else:
		text += "\n\n" + source.description + "\n"
		for level in levels:
			text += "\n획득 Lv.%d · 복원 완료 %d" % [level, memory_system.get_restored_count(source.fragment_id, level, _catalog_entry.faded)]
	var info := Label.new()
	info.text = text
	info.add_theme_font_size_override("font_size", 24)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_content.add_child(info)

func _refresh_detail() -> void:
	if not _catalog_entry.is_empty():
		_refresh_catalog_detail()
		return
	if not is_instance_valid(detail_content) or selected_piece == null:
		return
	for child in detail_content.get_children():
		detail_content.remove_child(child)
		child.queue_free()
	var piece := selected_piece
	var name_label := Label.new()
	name_label.text = "%s  Lv.%d" % [piece.display_name(), piece.level]
	name_label.add_theme_font_size_override("font_size", 32)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail_content.add_child(name_label)
	var description := Label.new()
	description.text = piece.source.description if piece.source else ""
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_content.add_child(description)
	var status_label := Label.new()
	status_label.text = "복원 완료" if piece.restored else "복원도"
	detail_content.add_child(status_label)
	var progress := ProgressBar.new()
	progress.custom_minimum_size = Vector2(0, 32)
	progress.min_value = 0
	progress.max_value = max(1, piece.restoration_requirement)
	progress.value = min(piece.restoration, piece.restoration_requirement)
	progress.fill_mode = ProgressBar.FILL_BEGIN_TO_END
	progress.show_percentage = false
	progress.tooltip_text = "복원도 %d / %d" % [piece.restoration, piece.restoration_requirement]
	detail_content.add_child(progress)
	var progress_text := Label.new()
	progress_text.text = "%d / %d" % [min(piece.restoration, piece.restoration_requirement), piece.restoration_requirement]
	progress_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail_content.add_child(progress_text)
	var cost_label := Label.new()
	cost_label.text = _format_cost(piece)
	cost_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_content.add_child(cost_label)
	restore_button.text = "복원 완료" if piece.restored else "복원 시도" if piece.is_faded else "조사"
	restore_button.disabled = piece.restored or not _can_afford(piece)

func _format_cost(piece: MemoryPiece) -> String:
	if piece.restored:
		return "이 기억은 복원되었습니다."
	if not piece.is_faded:
		var analysis_bonus := memory_system.lumi_system.get_analysis_bonus() if memory_system != null and memory_system.lumi_system != null else 0
		return "별빛 정수 %s · 조사 1회 복원도 +10~50" % EconomyFormat.number(piece.star_essence_cost_per_attempt) + (" (루미 보너스 +%d)" % analysis_bonus if analysis_bonus > 0 else "")
	var parts: PackedStringArray = []
	for color_id in PlayerState.COLOR_ENERGY_ORDER:
		parts.append("%s %s" % [PlayerState.COLOR_ENERGY_INFO[color_id].name, EconomyFormat.number(int(piece.color_energy_cost.get(color_id, 0)))])
	return "필요 색채 에너지: " + ", ".join(parts)

func _can_afford(piece: MemoryPiece) -> bool:
	if player_state == null:
		return false
	return player_state.has_color_energy(piece.color_energy_cost) if piece.is_faded else player_state.has_star_essence(piece.star_essence_cost_per_attempt)

func _on_restore_pressed() -> void:
	if selected_piece != null and memory_system.attempt_restoration(selected_piece):
		_refresh_detail()

func _on_inventory_changed(_piece: MemoryPiece, _planet: CsvPlanetData) -> void:
	if visible and current_view == View.LIST:
		_refresh_list()
	elif visible and current_view == View.CATALOG:
		_refresh_catalog()

func _on_restoration_updated(_piece: MemoryPiece, _value := 0, _requirement := 0) -> void:
	if not visible:
		return
	if current_view == View.LIST:
		_refresh_list()
	elif current_view == View.DETAIL:
		_refresh_detail()
	elif current_view == View.CATALOG:
		_refresh_catalog()

func _on_player_resource_changed(_value) -> void:
	if visible and current_view == View.DETAIL:
		_refresh_detail()
