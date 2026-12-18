extends SceneTree

var failures := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var catalog := load("res://03 data/planets/catalog.tres") as PlanetCatalog
	var player := PlayerState.new()
	var memory := MemorySystem.new()
	root.add_child(memory)
	await process_frame
	memory.initialize(catalog.planets, player, Vector2.ZERO)
	var source := catalog.planets[0].memory_fragment_drops[0]
	var legacy_rows: Array[Dictionary] = []
	for index in 1000:
		var piece := MemoryPiece.from_fragment(source, 1)
		piece.restored = true
		memory.inventory.append(piece)
		legacy_rows.append({"source_id": String(source.fragment_id), "level": 1, "is_faded": false, "restoration": 150, "color_energy_paid": false, "color_energy_rewarded": true, "restored": true})
	var active := MemoryPiece.from_fragment(source, 2)
	active.restoration = 17
	memory.inventory.append(active)
	var saved := memory.export_state()
	_check(saved["active"].size() == 1 and saved["restored"]["fragment"][String(source.fragment_id)]["1"] == 1000, "복원 완료본 집계")
	_check(JSON.stringify(saved).length() < JSON.stringify({"inventory": legacy_rows}).length() / 5, "중복 복원본 저장 길이 감소")
	memory.import_state(saved)
	_check(memory.inventory.size() == 1 and memory.inventory[0].restoration == 17, "진행 중 복원도 유지")
	_check(memory.get_restored_count(source.fragment_id, 1, false) == 1000, "복원 완료 개수 유지")
	_check(memory.get_discovered_levels(source.fragment_id, false) == PackedInt32Array([1, 2]), "획득 레벨 기록")

	var legacy := {"inventory": [
		{"source_id": String(source.fragment_id), "level": 3, "is_faded": false, "restoration": 450, "color_energy_paid": false, "color_energy_rewarded": true, "restored": true},
		{"source_id": String(source.fragment_id), "level": 2, "is_faded": false, "restoration": 21, "color_energy_paid": false, "color_energy_rewarded": false, "restored": false},
	]}
	memory.import_state(legacy)
	_check(memory.inventory.size() == 1 and memory.inventory[0].restoration == 21, "버전 1 진행 중 파편 이전")
	_check(memory.get_restored_count(source.fragment_id, 3, false) == 1, "버전 1 복원 완료본 이전")

	var panel := load("res://05 components/UI/memory_collection_panel.tscn").instantiate() as MemoryCollectionPanel
	root.add_child(panel)
	await process_frame
	panel.setup(memory, player)
	panel.open()
	panel._show_catalog()
	var cards: Array[Button] = []
	for child in panel.item_list.get_children():
		if child is Button:
			cards.append(child)
	_check(cards.size() == catalog.planets.size() and panel.item_list.columns == 2, "기억 조각만 표시하는 2열 도감")
	_check(cards.all(func(card: Button) -> bool: return card.get_meta("catalog_is_faded")), "조각 도감 종류 필터")
	_check(cards[0].get_node("Content/Status").text == "???\nLv.???" and cards[0].get_node("Content/SpriteSlot").texture == null, "미획득 기억·이미지 비공개")
	_check(cards[1].get_node("Content/Name").text.contains("???"), "미획득 행성명 비공개")
	var fragment_tab: Button = panel.category_view.get_node("CategoryButtons/FragmentButton")
	fragment_tab.pressed.emit()
	_check(panel.current_view == MemoryCollectionPanel.View.CATALOG and not panel.shows_faded_pieces and fragment_tab.button_pressed, "도감에서 파편 탭 전환")
	cards.clear()
	var fragment_count := 0
	for planet in catalog.planets:
		fragment_count += planet.memory_fragment_drops.size()
	for child in panel.item_list.get_children():
		cards.append(child)
	_check(cards.size() == fragment_count and cards.all(func(card: Button) -> bool: return not card.get_meta("catalog_is_faded")), "파편 도감 종류 필터")
	_check(cards[0].get_node("Content/Name").text.contains(source.display_name) and cards[0].get_node("Content/Status").text.contains("Lv.2, 3"), "획득 종류와 레벨 표시")
	_check(cards[0].scene_file_path == "res://05 components/UI/memory_card.tscn" and cards[0].get_node("Content/SpriteSlot").texture == source.texture, "도감도 동일 카드 씬·스프라이트 사용")
	cards[0].pressed.emit()
	_check(panel.current_view == MemoryCollectionPanel.View.DETAIL and not panel.restore_button.visible, "도감 상세는 읽기 전용")
	_check(panel.detail_content.get_child(0).text.contains("획득 Lv.3 · 복원 완료 1"), "도감 상세 레벨별 집계")
	panel.get_node("Margin/VBox/DetailView/Footer/ListButton").pressed.emit()
	_check(panel.current_view == MemoryCollectionPanel.View.CATALOG and not panel.shows_faded_pieces and fragment_tab.button_pressed, "도감 상세에서 선택한 탭으로 복귀")
	panel.item_list.get_child(0).pressed.emit()
	panel.category_view.get_node("CategoryButtons/FadedButton").pressed.emit()
	_check(panel.current_view == MemoryCollectionPanel.View.CATALOG and panel.shows_faded_pieces, "도감 상세에서도 조각 탭 전환")
	panel.get_node("Margin/VBox/ListView/Footer/CategoryButton").pressed.emit()
	_check(panel.current_view == MemoryCollectionPanel.View.LIST and panel.shows_faded_pieces, "도감에서 선택 종류의 복원 목록으로 복귀")
	panel.queue_free()
	memory.queue_free()
	await process_frame
	await process_frame
	player.free()
	quit(1 if failures > 0 else 0)

func _check(condition: bool, label: String) -> void:
	if not condition:
		push_error("기억 도감·저장 검증 실패: %s" % label)
		failures += 1
