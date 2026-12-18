extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var planets: Array[CsvPlanetData] = (load("res://03 data/planets/catalog.tres") as PlanetCatalog).planets
	var state := PlayerState.new()
	var memory := MemorySystem.new()
	root.add_child(memory)
	await process_frame
	memory.initialize(planets, state, planets[5].galactic_position)
	_assert(memory.current_planet.planet_id == &"aurelia", "시작 좌표에서 가장 가까운 행성 선택")
	_assert(memory.is_planet_navigation_unlocked(planets[5]), "현재 행성 항해 해금")
	_assert(not memory.is_planet_navigation_unlocked(planets[0]), "다른 행성 초기 잠금")
	var regular := MemoryPiece.from_fragment(planets[6].memory_fragment_drops[0], 12)
	memory._configure_piece(regular)
	_assert(regular.restoration_requirement == 1800, "실제 드롭 레벨에 비례한 복원 요구도")
	var faded := MemoryPiece.from_faded(planets[5].planet_memory_fragment)
	memory._configure_piece(faded)
	state.credit_color_energy(faded.color_energy_cost)
	_assert(memory.attempt_restoration(faded), "보라군 첫 행성 빛바랜 기억 복원")
	_assert(memory.is_planet_navigation_unlocked(planets[6]), "다음 행성 항해 해금")
	memory.free()
	state.free()
	quit()

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("기억·항해 검증 실패: %s" % label)
	quit(1)
