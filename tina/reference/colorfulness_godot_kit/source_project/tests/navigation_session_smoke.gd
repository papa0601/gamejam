extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(main)
	await process_frame
	var player: PlayerState = main.get_node("PlayerState")
	var spaceship: Spaceship = main.get_node("Spaceship")
	var navigation: NavigationSystem = main.get_node("NavigationSystem")
	spaceship.set_process(false)
	player.ether = 1000
	spaceship.galactic_position = Vector2.ZERO

	_assert(navigation.try_start_travel(Vector2(10, 0)), "보호 세션 출발")
	_assert(player.ether == 1000, "출발 순간 일괄 차감하지 않음")
	_assert(navigation.try_change_destination(Vector2(0, 10)), "항해 중 목적지 변경")
	_assert(navigation.get_active_session().destination == Vector2(0, 10) and spaceship.target_position == Vector2(0, 10), "새 목적지와 우주선 항로 동기화")
	spaceship.galactic_position = Vector2(0.46, 0)
	spaceship.galactic_position_changed.emit(spaceship.galactic_position)
	_assert(navigation.get_current_phase() == TravelSession.Phase.DEPARTURE_GRACE, "출발 보호 단계 유지")
	_assert(navigation.request_cancel_travel(), "보호 단계 취소")
	_assert(navigation.get_current_phase() == TravelSession.Phase.RETURNING and spaceship.target_position == Vector2.ZERO, "원래 행성 복귀 명령")
	spaceship.galactic_position = Vector2.ZERO
	spaceship.galactic_position_changed.emit(spaceship.galactic_position)
	spaceship.stop_travel()
	_assert(navigation.get_current_phase() == TravelSession.Phase.RETURNED, "원래 행성 복귀 완료")
	_assert(player.ether == 995, "왕복 실제 거리 연료만 차감")

	_assert(navigation.try_start_travel(Vector2(10, 0)), "일반 항해 출발")
	navigation._process(2.0)
	_assert(navigation.get_current_phase() == TravelSession.Phase.OUTBOUND, "보호 단계 이후 항해 단계")
	spaceship.galactic_position = Vector2(1, 0)
	spaceship.galactic_position_changed.emit(spaceship.galactic_position)
	_assert(navigation.request_cancel_travel(), "보호 이후 취소")
	_assert(navigation.get_current_phase() == TravelSession.Phase.STOPPED and not spaceship.is_travelling, "우주 공간 정지")
	_assert(player.ether == 990, "정지 시 사용 거리 비용 유지")

	_assert(navigation.try_start_travel(Vector2(10, 0)), "잔여 연료 항해 출발")
	navigation._process(2.0)
	spaceship.galactic_position = Vector2(1, 0)
	spaceship.galactic_position_changed.emit(spaceship.galactic_position)
	player.try_spend_ether(player.ether)
	_assert(navigation.get_current_phase() == TravelSession.Phase.STOPPED and not spaceship.is_travelling, "에테르 소진 즉시 현 위치 정지")
	_assert(not navigation.try_start_travel(Vector2(10, 0)), "에테르 소진 뒤 재출발 차단")

	player.credit_ether(100)
	spaceship.galactic_position = Vector2.ZERO
	_assert(navigation.try_start_travel(Vector2(10, 0)), "이동 중 차감 실패 재현 항해")
	player.ether = 1
	spaceship.set_process(true)
	spaceship._process(1.0)
	spaceship.set_process(false)
	_assert(not spaceship.is_travelling and navigation.get_current_phase() == TravelSession.Phase.STOPPED, "이동 신호 중 연료 소진 정지")
	main.free()
	quit()

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("항해 세션 검증 실패: %s" % label)
	quit(1)
