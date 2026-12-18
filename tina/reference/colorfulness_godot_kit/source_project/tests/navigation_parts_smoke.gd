extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(main)
	await process_frame
	var player: PlayerState = main.get_node("PlayerState")
	var spaceship: Spaceship = main.get_node("Spaceship")
	var parts: SpaceshipPartsSystem = main.get_node("SpaceshipPartsSystem")
	var navigation: NavigationSystem = main.get_node("NavigationSystem")
	var modules: SpaceshipUpgradeSystem = main.get_node("SpaceshipUpgradeSystem")
	var planets: Array[CsvPlanetData] = (main.get_node("CanvasLayer/Map") as CsvMap).planets
	for index in [2, 4, 6, 8]:
		main.progression_system.record_planet_arrival(planets[index])
	_assert(main.get_node("CanvasLayer/Canvas/SpaceshipUpgradePanel/Margin/Content/Parts/storage_battery") is Button, "기존 파츠 행을 구매 버튼으로 전환")
	var destination := Vector2(10, 0)
	_assert(navigation.get_fuel_cost(Vector2.ZERO, destination) == 50, "기본 거리 연료 비용")
	_assert(not navigation.try_start_travel(destination), "연료 부족 출발 차단")
	_assert(player.ether == 0 and not spaceship.is_travelling, "부족 시 재화와 항해 상태 유지")
	player.credit_ether(2000)
	_assert(parts.try_purchase(&"storage_battery"), "축광 배터리 구매")
	_assert(player.ether_capacity == 2300, "축광 배터리 지수 저장 한도 적용")
	player.credit_ether(1000)
	_assert(parts.try_purchase(&"gravity_engine"), "중력 추진 엔진 구매")
	_assert(is_equal_approx(spaceship.travel_speed, 2.323), "중력 추진 엔진 속도 적용")
	player.credit_ether(1500)
	_assert(parts.try_purchase(&"spacetime_computer"), "시공간 연산장치 구매")
	_assert(is_equal_approx(parts.get_fuel_efficiency(), 1.01), "시공간 연산장치 효율 적용")
	_assert(navigation.get_fuel_cost(Vector2.ZERO, destination) == 50, "효율 적용 및 올림 연료 비용")
	spaceship.galactic_position = Vector2.ZERO
	var before_departure = player.ether
	_assert(navigation.try_start_travel(destination), "충분한 연료 출발")
	_assert(player.ether == before_departure and spaceship.is_travelling, "출발 시 연료 미선차감")
	spaceship._process(0.1)
	_assert(EconomyNumber.compare(player.ether, before_departure) < 0, "실제 이동 거리 연료 차감")
	var after_motion = player.ether
	spaceship.stop_travel()
	_assert(EconomyNumber.compare(player.ether, after_motion) <= 0, "중지 시 사용 연료 환불 없음")
	_assert(not spaceship.is_travelling, "우주선 수동 중지")

	player.credit_ether(100)
	spaceship.galactic_position = Vector2.ZERO
	_assert(navigation.try_start_travel(destination), "보호 구간 항해 시작")
	spaceship._process(0.1)
	var before_return = player.ether
	_assert(navigation.request_cancel_travel(), "보호 구간 취소 요청")
	_assert(spaceship.is_travelling and navigation.get_current_phase() == TravelSession.Phase.RETURNING, "보호 구간 원점 복귀 상태")
	spaceship._process(0.2)
	_assert(not spaceship.is_travelling and spaceship.galactic_position == Vector2.ZERO, "보호 구간 원래 행성 복귀")
	_assert(EconomyNumber.compare(player.ether, before_return) <= 0, "복귀 이동 연료 차감")
	var before_arrival = player.ether
	_assert(navigation.try_start_travel(Vector2(0.5, 0)), "도착 항해 시작")
	_assert(player.ether == before_arrival, "도착 항해 시작 시 연료 미선차감")
	spaceship._process(1.0)
	_assert(not spaceship.is_travelling and EconomyNumber.compare(player.ether, EconomyNumber.subtract(before_arrival, navigation.get_fuel_cost(Vector2.ZERO, Vector2(0.5, 0)))) == 0, "도착 시 실제 거리 연료 확정")
	player.credit_star_essence(25)
	_assert(parts.try_purchase(&"mass_synthesizer"), "에너지-질량 합성장치 구매")
	var battery := parts.get_definitions()[0] as SpaceshipPartDefinition
	var synthesizer := parts.get_definitions()[3] as SpaceshipPartDefinition
	var lens := modules.get_definitions()[0] as SpaceshipUpgradeDefinition
	_assert(parts.get_effective_max_level(battery) == 22, "배터리 최대 레벨 +10")
	_assert(parts.get_effective_max_level(synthesizer) == 1000, "합성장치 자신의 상한 유지")
	_assert(modules.get_effective_max_level(lens) == 22, "메인 모듈 최대 레벨 +10")
	quit()

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("항해·파츠 검증 실패: %s" % label)
	quit(1)
