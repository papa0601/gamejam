extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main: Node2D = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://tutorial_ui_smoke.json"
	root.add_child(main)
	await process_frame
	var quests: QuestSystem = main.quest_system
	var presenter: TutorialPresenter = main.tutorial_presenter
	var panel: MemoryCollectionPanel = main.memory_restore_panel
	var memory: MemorySystem = main.memory_system
	var map_button: Button = main.get_node("CanvasLayer/Canvas/MapButton")
	check(map_button.disabled, "첫 클릭 안내 입력 제한")
	await click_at(Vector2(900, 400))
	check(EconomyNumber.compare(main.player_state.ether, 0) > 0, "첫 화면 클릭 에테르 생산")
	check(not map_button.disabled, "에테르 대기 중 입력 제한 해제")
	main.player_state.credit_ether(80)
	check(presenter._shield.get_child_count() > 0, "구매 안내의 화면 입력 차단")
	var before_click = main.player_state.ether
	await click_at(Vector2(900, 400))
	check(EconomyNumber.compare(main.player_state.ether, before_click) == 0, "구매 안내 중 화면 다른 위치의 에테르 생산 차단")
	await click_at(map_button.get_global_rect().get_center())
	check(not main.map.visible, "구매 안내 중 지도 열기 차단")
	await click_at((main.get_node("CanvasLayer/Canvas/SpaceshipModuleDock/collector_lens") as Button).get_global_rect().get_center())
	check(main.spaceship_upgrade_system.get_level(&"collector_lens") == 1, "차단 중 안내 대상 렌즈 구매")
	var terra: CsvPlanetData = memory.planet_order[0]
	var piece := MemoryPiece.from_faded(terra.planet_memory_fragment)
	memory._configure_piece(piece)
	memory.inventory.append(piece)
	memory.memory_piece_dropped.emit(piece, terra)
	check(presenter._highlighted == main.get_node("CanvasLayer/Canvas/MemoryRestoreButton"), "기억 버튼 안내")
	panel.open()
	check(panel.current_view == MemoryCollectionPanel.View.LIST and panel.shows_faded_pieces, "기억 조각 목록으로 바로 진입")
	check(presenter._highlighted == panel.item_list.get_child(0), "첫 기억 목록 안내")
	panel._show_detail(piece)
	check(presenter._highlighted == panel.restore_button, "복원 버튼 안내")
	await click_at(panel.back_button.get_global_rect().get_center())
	check(panel.current_view == MemoryCollectionPanel.View.LIST, "안내 중 패널 뒤로가기 허용")
	panel.close()
	await click_at(presenter.skip_button.get_global_rect().get_center())
	check(not map_button.disabled and presenter._highlighted == null, "패널 닫기와 안내 건너뛰기 후 제한 해제")
	check(main.dialogue_director.current.is_empty() or main.dialogue_director.current.context.get("context_id", &"") != &"tutorial", "안내 건너뛰기 뒤 튜토리얼 대사 취소")
	before_click = main.player_state.ether
	await click_at(Vector2(900, 400))
	check(EconomyNumber.compare(main.player_state.ether, before_click) > 0, "안내 건너뛰기 뒤 일반 클릭 복구")
	main.free()
	root.size = Vector2i(3840, 2160)
	var scaled: Node2D = load("res://00 scene/main.tscn").instantiate()
	scaled.get_node("SaveSystem").save_path = "user://tutorial_ui_smoke_2x.json"
	root.add_child(scaled)
	await process_frame
	await click_at(Vector2(1800, 800))
	scaled.player_state.credit_ether(80)
	var scaled_before = scaled.player_state.ether
	await click_at(Vector2(1800, 800))
	check(EconomyNumber.compare(scaled.player_state.ether, scaled_before) == 0, "2배 배율에서 목표 밖 클릭 차단")
	var scaled_lens: Button = scaled.get_node("CanvasLayer/Canvas/SpaceshipModuleDock/collector_lens")
	await click_at(scaled_lens.get_global_transform_with_canvas() * (scaled_lens.size * 0.5))
	check(scaled.spaceship_upgrade_system.get_level(&"collector_lens") == 1, "2배 배율에서 안내 대상 클릭 허용")
	scaled.free()
	quit()

func check(ok: bool, label: String) -> void:
	if not ok:
		push_error("튜토리얼 UI 검증 실패: %s" % label)
		quit(1)

func click_at(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	root.push_input(motion, true)
	await process_frame
	var press := InputEventMouseButton.new()
	press.position = position
	press.global_position = position
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	root.push_input(press, true)
	await process_frame
	var release := InputEventMouseButton.new()
	release.position = position
	release.global_position = position
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	root.push_input(release, true)
	await process_frame
