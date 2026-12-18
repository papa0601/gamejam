extends SceneTree

const CONFIG := preload("res://03 data/config/memory_system.tres")

var failures := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var planets: Array[CsvPlanetData] = (load("res://03 data/planets/catalog.tres") as PlanetCatalog).planets
	var player := PlayerState.new()
	var memory := MemorySystem.new()
	root.add_child(memory)
	memory.initialize(planets, player, planets[0].galactic_position)
	for planet in planets:
		_check(planet.fragment_respawn_acceleration_enabled, "가속 기본 활성화: %s" % planet.planet_id)
		_check(memory._fragment_respawn_interval(planet) == _base_interval(planet), "설정된 기본 간격: %s" % planet.planet_id)

	var first := planets[0]
	var second := planets[1]
	var third := planets[2]
	var accelerated := CONFIG.accelerated_fragment_respawn_interval_range
	memory.fragment_respawn_accelerated.connect(func(planet: CsvPlanetData, remaining: float) -> void:
		_check(remaining >= accelerated.x and remaining <= accelerated.y, "가속 범위: %s" % planet.planet_id))
	_restore_faded(memory, player, first)
	_restore_faded(memory, player, second)
	_check(memory.get_planet_state(first).fragment_respawn_acceleration_used, "첫 행성 가속")
	_check(not memory.get_planet_state(second).fragment_respawn_acceleration_used, "두 번째 행성은 자기 다음 행성을 기다림")
	memory._process(_base_interval(second).y)
	_check(memory.get_planet_state(second).fragment_detected, "기본 대기 상한까지 파편 탐지")
	_drop(memory, third)
	_check(not memory.get_planet_state(second).fragment_respawn_acceleration_used, "이미 탐지된 파편은 가속 보류")

	memory.import_state(memory.export_state())
	_drop(memory, second)
	_check(memory.get_planet_state(second).fragment_respawn_acceleration_used, "저장 복원 후 두 번째 행성 다음 예약 가속")
	_check(_remaining(memory, second) <= accelerated.y, "두 번째 행성 가속 시간")
	memory._process(accelerated.y)
	_drop(memory, second)
	_check(_remaining(memory, second) >= _base_interval(second).x, "같은 행성 가속 한 번만 적용")

	var last := planets[-1]
	_restore_faded(memory, player, last)
	_check(memory.get_planet_state(last).fragment_respawn_acceleration_used and _remaining(memory, last) <= accelerated.y, "마지막 행성 첫 예약 가속")

	var legacy := memory.export_state()
	legacy.first_return_respawn_shortened = true
	legacy.planets[first.planet_id].erase("fragment_respawn_acceleration_used")
	var first_maximum := _base_interval(first).y
	legacy.planets[first.planet_id].next_fragment_respawn_remaining = first_maximum * 2.0
	memory.import_state(legacy)
	_check(memory.get_planet_state(first).fragment_respawn_acceleration_used, "구저장의 첫 행성 가속 사용 기록 이전")
	_check(is_equal_approx(_remaining(memory, first), first_maximum), "구저장의 긴 타이머도 설정된 상한으로 제한")

	var disabled := planets[3].duplicate() as CsvPlanetData
	disabled.fragment_respawn_acceleration_enabled = false
	planets[3] = disabled
	var other_memory := MemorySystem.new()
	root.add_child(other_memory)
	other_memory.initialize(planets, player, first.galactic_position)
	_restore_faded(other_memory, player, disabled)
	_drop(other_memory, planets[4])
	_check(not other_memory.get_planet_state(disabled).fragment_respawn_acceleration_used and _remaining(other_memory, disabled) >= _base_interval(disabled).x, "설정에서 가속을 끈 행성")
	other_memory.free()
	memory.free()
	player.free()
	quit(1 if failures else 0)

func _base_interval(planet: CsvPlanetData) -> Vector2:
	return CONFIG.fragment_respawn_interval_range if planet.fragment_respawn_interval_range == Vector2.ZERO else planet.fragment_respawn_interval_range

func _drop(memory: MemorySystem, planet: CsvPlanetData) -> void:
	memory._drop_for_completed_exploration(planet, memory._ensure_planet_state(planet))

func _restore_faded(memory: MemorySystem, player: PlayerState, planet: CsvPlanetData) -> void:
	_drop(memory, planet)
	var faded := memory.inventory[-1]
	player.credit_color_energy(faded.color_energy_cost)
	_check(memory.attempt_restoration(faded), "빛바랜 기억 복원: %s" % planet.planet_id)

func _remaining(memory: MemorySystem, planet: CsvPlanetData) -> float:
	return float(memory.get_planet_state(planet).next_fragment_respawn_time) - memory.elapsed_time

func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error("파편 재탐지 검증 실패: %s" % label)
		failures += 1
