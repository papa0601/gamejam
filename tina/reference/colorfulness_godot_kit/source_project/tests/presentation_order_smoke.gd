extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://presentation_order_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	await process_frame
	var canvas: Control = main.get_node("CanvasLayer/Canvas")
	var presenter: TutorialPresenter = main.tutorial_presenter
	var dialogue: DialoguePresentation = main.dialogue_presentation
	check(presenter.visible, "새 게임 퀘스트 안내 표시")
	check(main.map.get_index() < canvas.get_index(), "지도보다 안내의 입력 순서가 앞")
	for panel in [main.memory_restore_panel, main.spaceship_upgrade_panel, main.lumi_upgrade_panel, main.map, main.color_energy_panel, main.acquisition_toast]:
		check(effective_z(presenter) > effective_z(panel), "퀘스트 안내가 %s보다 앞" % panel.name)
	dialogue.set_planet(main.get_node("CurrentPlanet").planet_view)
	dialogue.set_planet(main.get_node("CurrentPlanet").planet_view)
	check(presenter.get_index() == dialogue.get_child_count() - 1, "행성 재연결 뒤 안내 입력 순서 유지")
	var hud_button: Button = canvas.get_node("MapButton")
	var original_filter := hud_button.mouse_filter
	main._open_map()
	await process_frame
	check(hud_button.mouse_filter == Control.MOUSE_FILTER_IGNORE, "지도 뒤 HUD 입력 차단")
	check(presenter.visible, "지도 위 퀘스트 표시 유지")
	var marker: TextureRect = main.map.current_position_marker
	check(effective_z(main.map.get_node("Canvas/Panel")) > effective_z(marker), "지도 정보 패널이 우주선 마커보다 앞")
	await move_to(presenter.skip_button.get_global_rect().get_center())
	check(root.gui_get_hovered_control() == presenter.skip_button, "지도 위 안내 건너뛰기 입력")
	var close_button: Button = main.map.get_node("Canvas/Panel/Margin/VBox/CloseButton")
	await move_to(close_button.get_global_rect().get_center())
	check(root.gui_get_hovered_control() == close_button, "지도 정보 패널 입력 유지")
	main.map.close_map()
	check(hud_button.mouse_filter == original_filter, "지도 닫기 뒤 HUD 입력 복구")
	main._open_memory_restore()
	await process_frame
	await move_to(presenter.skip_button.get_global_rect().get_center())
	check(root.gui_get_hovered_control() == presenter.skip_button, "기억 패널 위 안내 입력")
	check(effective_z(main.get_node("Spaceship/Fire")) < effective_z(main.get_node("Spaceship/Sprite2D")), "불꽃은 선체 뒤")
	main.free()
	print("Presentation order and quest overlay PASS")
	quit()

func effective_z(item: CanvasItem) -> int:
	var result := item.z_index
	var parent := item.get_parent()
	if item.z_as_relative and parent is CanvasItem:
		result += effective_z(parent)
	return result

func move_to(position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = position
	motion.global_position = position
	root.push_input(motion, true)
	await process_frame

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error("표시 순서 검증 실패: %s" % message)
		quit(1)
