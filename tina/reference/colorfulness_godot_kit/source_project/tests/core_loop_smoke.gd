extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(main)
	await process_frame
	var memory: MemorySystem = main.get_node("MemorySystem")
	var planet := (main.get_node("CanvasLayer/Map") as CsvMap).planets[0]
	memory.set_current_planet(planet)
	memory.exploration_grade_values = PackedFloat32Array([2000.0])
	memory.exploration_variance_range = Vector2.ONE
	memory.record_ether_generated(1)
	_assert(memory.inventory.size() == 1 and memory.inventory[0].is_faded, "탐사 완주 빛바랜 기억 드롭")
	_assert(memory.get_exploration(planet) == 0, "탐사 완주 뒤 현재 탐사도 초기화")
	memory.exploration_grade_values = PackedFloat32Array([1.0])
	memory.record_ether_generated(3)
	_assert(memory.get_exploration(planet) == 3, "한 생성 이벤트의 에테르 전체에 등급 적용")
	var player: PlayerState = main.get_node("PlayerState")
	var ether: EtherController = main.get_node("PlayerState/EtherController")
	var essence: EssenceController = main.get_node("PlayerState/EssenceController")
	player.ether = 0
	var cohesion_before = essence.cohesion
	ether._add_progress(3.0)
	_assert(player.ether == 3, "에테르 생성 이벤트의 보유량 반영")
	_assert(essence.cohesion == cohesion_before + 3, "에테르 생성과 응집도 1:1 전달")
	_assert(memory.get_exploration(planet) == 6, "에테르 생성 이벤트의 탐사 반영")
	memory.exploration_grade_values = PackedFloat32Array([0.5])
	memory.record_ether_generated(1)
	_assert(is_equal_approx(float(memory.get_exploration(planet)), 6.5), "0.5 등급의 소수 탐사도 유지")
	planet.exploration_target = "1.00000000000000e18"
	memory.planet_states[planet.planet_id].exploration = 0
	memory.record_ether_generated("1.00000000000000e17")
	_assert(EconomyNumber.compare(memory.get_exploration(planet), "5.00000000000000e16") == 0, "큰 생성 이벤트의 한 번 추첨과 큰 수 탐사")
	planet.exploration_target = "2000"
	var essence_before: int = player.star_essence
	essence.add_cohesion(essence.cohesion_threshold)
	_assert(not essence.timer.is_stopped(), "응집도 임계치 도달 시 수집 시작")
	essence._on_timer_timeout()
	_assert(player.star_essence == essence_before + 3 and essence.cohesion == 0, "첫 응집 수집과 일회성 정수 지원")
	var detection_count := [0]
	memory.memory_detection_changed.connect(func(_planet: CsvPlanetData, _kind: String) -> void: detection_count[0] += 1)
	var planet_state: Dictionary = memory.planet_states[planet.planet_id]
	planet_state.faded_memory_dropped = true
	planet_state.faded_memory_restored = true
	planet_state.fragment_detected = false
	planet_state.next_fragment_respawn_time = 0.0
	memory.planet_states[planet.planet_id] = planet_state
	memory._process(0.1)
	memory._process(0.1)
	_assert(detection_count[0] == 1 and bool(planet_state.fragment_detected), "빛바랜 기억 조각 복원 뒤 기억 파편 재탐지 1회 처리")
	quit()

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("핵심 루프 검증 실패: %s" % label)
	quit(1)
