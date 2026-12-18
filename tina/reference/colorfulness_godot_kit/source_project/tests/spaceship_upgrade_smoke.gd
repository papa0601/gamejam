extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(main)
	await process_frame
	var upgrades: SpaceshipUpgradeSystem = main.get_node("SpaceshipUpgradeSystem")
	var player: PlayerState = main.get_node("PlayerState")
	var ether_controller: EtherController = main.get_node("PlayerState/EtherController")
	var essence_controller: EssenceController = main.get_node("PlayerState/EssenceController")
	var planets: Array[CsvPlanetData] = (main.get_node("CanvasLayer/Map") as CsvMap).planets
	main.progression_system.record_planet_arrival(planets[3])
	main.progression_system.record_planet_arrival(planets[7])
	_assert(is_zero_approx(ether_controller.ether_per_second), "광전 패널 구매 전 자동 에테르 생산 없음")
	player.credit_ether(2000)
	_assert(upgrades.try_purchase(&"collector_lens"), "선행 모듈 구매")
	_assert(upgrades.try_purchase(&"photo_panel"), "광전 패널 구매")
	_assert(is_equal_approx(ether_controller.ether_per_second, 1.148671875), "광전 패널 레벨 1의 기본 생산량과 배율")
	_assert(upgrades.try_purchase(&"radio_telescope"), "전파 망원경 구매")
	_assert(is_equal_approx(essence_controller.cohesion_per_second, 1.148671875), "전파 망원경 레벨 1의 기본 생산량과 배율")
	var panel: Panel = main.get_node("CanvasLayer/Canvas/SpaceshipUpgradePanel")
	_assert(not panel.visible, "우주선 업그레이드 패널 초기 닫힘")
	main.get_node("CanvasLayer/Canvas/SpaceshipUpgradeButton").pressed.emit()
	_assert(panel.visible, "우주선 업그레이드 버튼으로 패널 열기")
	main.get_node("CanvasLayer/Canvas/SpaceshipUpgradePanel/Margin/Content/Header/CloseButton").pressed.emit()
	_assert(not panel.visible, "닫기 버튼으로 패널 닫기")
	var lumi_panel: Panel = main.get_node("CanvasLayer/Canvas/LumiUpgradePanel")
	main.get_node("CanvasLayer/Canvas/LumiButton").pressed.emit()
	_assert(lumi_panel.visible, "루미 버튼으로 루미 패널 열기")
	_assert(main.get_node("CanvasLayer/Canvas/LumiUpgradePanel/Margin/Content/LumiUpgradeDock").get_child_count() == 2, "루미 두 알고리즘 표시")
	main.get_node("CanvasLayer/Canvas/LumiUpgradePanel/Margin/Content/Header/CloseButton").pressed.emit()
	_assert(not lumi_panel.visible, "루미 패널 닫기")
	var map: CsvMap = main.get_node("CanvasLayer/Map")
	main.get_node("CanvasLayer/Canvas/MapButton").pressed.emit()
	_assert(map.visible, "메인 씬의 지도 버튼으로 지도 열기")
	_assert(map.get_node("Canvas/Panel/Margin/VBox/CloseButton").visible, "지도에 메인 화면 버튼 표시")
	_assert(map.get_node("Canvas/Panel/Margin/VBox/CloseButton").text == "메인 화면", "지도 복귀 버튼 문구")
	_assert(map.get_node("Canvas/Panel/Margin/VBox/TravelButton").text == "항해 시작", "통합 항해 버튼 초기 상태")
	_assert(not map.get_node("Canvas/Panel/Margin/VBox/StopButton").visible, "분리된 중지 버튼 숨김")
	map.get_node("Canvas/Panel/Margin/VBox/CloseButton").pressed.emit()
	_assert(not map.visible, "메인 화면 버튼으로 지도 닫기")
	var memory_panel: MemoryCollectionPanel = main.get_node("CanvasLayer/Canvas/MemoryRestorePanel")
	main.get_node("CanvasLayer/Canvas/MemoryRestoreButton").pressed.emit()
	_assert(memory_panel.visible and not map.visible, "기억 복원 패널과 지도 전환")
	upgrades.set_level_cap_bonus(30)
	for level in [9, 10, 19, 20, 40]:
		upgrades.import_state({"levels": {"photo_panel": level, "radio_telescope": level}})
		var base: float = 1.0 + minf(float(floori(level / 10)), 20.0)
		var expected: float = base * pow(1.148671875, level)
		_assert(is_equal_approx(ether_controller.ether_per_second, expected), "광전 패널 10레벨 보너스 적용")
		_assert(is_equal_approx(essence_controller.cohesion_per_second, expected), "전파 망원경 10레벨 보너스 적용")
	quit()

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("우주선 업그레이드 검증 실패: %s" % label)
	quit(1)
