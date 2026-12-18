extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://memory_grid_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	main.quest_system.skip_guidance()
	var memory: MemorySystem = main.memory_system
	# 새 게임의 첫 진입은 카드가 없는 상태부터 검증합니다.
	main._open_memory_restore()
	await process_frame
	await process_frame
	var empty_panel: MemoryCollectionPanel = main.memory_restore_panel
	var empty_label: Label = empty_panel.item_list.get_child(0)
	check(empty_label.size.x >= empty_panel.item_list.size.x - 4, "첫 진입의 빈 목록 안내가 전체 폭을 사용")
	check(empty_label.size.y <= 80, "빈 목록 안내가 세로로 눌리지 않음")
	if DisplayServer.get_name() != "headless":
		await capture("memory_empty_first_entry_1x")
		root.size = Vector2i(3840, 2160)
		await capture("memory_empty_first_entry_2x")
		check(empty_label.size.x >= empty_panel.item_list.size.x - 4 and empty_label.size.y <= 80, "2배 첫 진입의 빈 목록 안내")
		root.size = Vector2i(1920, 1080)
	empty_panel.category_view.get_node("CategoryButtons/FragmentButton").pressed.emit()
	await process_frame
	await process_frame
	empty_label = empty_panel.item_list.get_child(0)
	check(empty_label.size.x >= empty_panel.item_list.size.x - 4 and empty_label.size.y <= 80, "빈 파편 탭의 안내 배치")
	empty_panel.close()
	for i in 6:
		var piece := MemoryPiece.from_faded(memory.planet_order[i].planet_memory_fragment)
		memory.inventory.append(piece)
		if i == 0:
			main._open_memory_restore()
			await process_frame
			await process_frame
			var single_card: Button = empty_panel.item_list.get_child(0)
			check(single_card.size.x >= 128 and single_card.get_node("Content/Name").size.x > 128, "첫 카드 한 개의 배치")
			empty_panel.close()
	main._open_memory_restore()
	await process_frame
	await process_frame
	var panel: MemoryCollectionPanel = main.memory_restore_panel
	check(panel.current_view == MemoryCollectionPanel.View.LIST and panel.shows_faded_pieces, "기억 조각 목록 바로 표시")
	check(panel.category_view.visible and not panel.category_view.get_node("Description").visible, "하단 탭 유지")
	check(panel.item_list.columns == 2 and panel.item_list.get_child_count() == 6, "2열 스크롤 목록")
	var first: Button = panel.item_list.get_child(0)
	var second: Button = panel.item_list.get_child(1)
	var third: Button = panel.item_list.get_child(2)
	check(first.position.y == second.position.y and third.position.y > first.position.y and third.position.x == first.position.x, "2x2 카드 배치")
	check(first.get_node("Content/SpriteSlot").size.y == 128, "이미지 공간 확보")
	check(first.scene_file_path == "res://05 components/UI/memory_card.tscn", "복원 목록은 공통 카드 씬 사용")
	check(first.get_node("Content/SpriteSlot").texture == memory.inventory[0].source.texture, "복원 카드의 정의 스프라이트 표시")
	await click_at(first.get_global_rect().get_center())
	check(panel.current_view == MemoryCollectionPanel.View.DETAIL and panel.selected_piece == memory.inventory[0], "카드 클릭 상세 진입")
	panel.back_button.pressed.emit()
	check(panel.current_view == MemoryCollectionPanel.View.LIST, "상세에서 목록 복귀")
	panel.category_view.get_node("CategoryButtons/FragmentButton").pressed.emit()
	check(not panel.shows_faded_pieces and panel.current_view == MemoryCollectionPanel.View.LIST, "하단 파편 탭 전환")
	panel.back_button.pressed.emit()
	check(not panel.visible, "목록에서 바로 닫기")
	panel.open()
	check(panel.shows_faded_pieces, "재진입 시 조각 목록")
	if DisplayServer.get_name() != "headless":
		main.process_mode = Node.PROCESS_MODE_DISABLED
		await capture("memory_grid_1x")
		root.size = Vector2i(3840, 2160)
		await capture("memory_grid_2x")
		panel._show_catalog()
		await capture("memory_catalog_2x")
		root.size = Vector2i(1920, 1080)
		await capture("memory_catalog_1x")
	main.free()
	print("Memory direct entry, 2x2 cards, tabs and detail PASS")
	quit()

func capture(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot_test_data/%s.png" % name)

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		quit(1)

func click_at(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	root.push_input(motion, true)
	await process_frame
	var event := InputEventMouseButton.new()
	event.position = position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	event.pressed = false
	root.push_input(event, true)
	await process_frame
