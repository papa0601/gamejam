extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var first: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(first)
	await process_frame
	var player: PlayerState = first.get_node("PlayerState")
	var essence: EssenceController = first.get_node("PlayerState/EssenceController")
	var memory: MemorySystem = first.get_node("MemorySystem")
	var upgrades: SpaceshipUpgradeSystem = first.get_node("SpaceshipUpgradeSystem")
	var parts: SpaceshipPartsSystem = first.get_node("SpaceshipPartsSystem")
	var lumi: LumiSystem = first.get_node("LumiSystem")
	var spaceship: Spaceship = first.get_node("Spaceship")
	var save_system: SaveSystem = first.get_node("SaveSystem")
	var progression: ProgressionSystem = first.get_node("ProgressionSystem")
	progression.record_planet_arrival(memory.planet_order[2])
	progression.record_planet_arrival(memory.planet_order[5])
	player.credit_ether(100000)
	player.credit_star_essence(100)
	player.credit_color_energy({"blue": 100, "red": 100, "yellow": 100, "green": 100, "orange": 100, "purple": 100})
	_assert(upgrades.try_purchase(&"collector_lens"), "메인 모듈 레벨 저장 준비")
	_assert(parts.try_purchase(&"storage_battery"), "파츠 레벨 저장 준비")
	_assert(lumi.try_purchase(LumiSystem.OBSERVATION), "루미 레벨 저장 준비")
	essence.add_cohesion(essence.cohesion_threshold)
	var first_bar = first.get_node("CanvasLayer/Canvas/CohesionBar/CollectionBar")
	_assert(first_bar.timer == essence.timer, "첫 정수 수집 전 진행 바 타이머 연결")
	essence.timer.start(15.0)
	first_bar._process(0.0)
	_assert(first_bar.value > 49.0 and first_bar.value < 51.0, "첫 정수 수집 진행 바 표시")
	_assert(first_bar.material.get_shader_parameter("fill_per") > 0.49, "첫 정수 수집 액체 채움 표시")
	var planet := memory.current_planet
	var planet_state: Dictionary = memory.planet_states[planet.planet_id]
	planet_state.exploration = 77.5
	planet_state.faded_memory_dropped = true
	planet_state.faded_memory_restored = true
	planet_state.next_fragment_respawn_time = memory.elapsed_time + 12.0
	var piece := MemoryPiece.from_faded(planet.planet_memory_fragment)
	piece.color_energy_paid = true
	piece.restoration = 1
	piece.restored = true
	memory.inventory.append(piece)
	spaceship.galactic_position = Vector2(321.0, -654.0)
	var expected_star_essence: Variant = player.star_essence
	var expected_cohesion: Variant = essence.cohesion
	_assert(save_system.save_now(), "자동 저장 파일 생성")
	var saved_payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://autosave.json"))
	_assert(int(saved_payload.get("schema_version", 0)) == 3 and saved_payload.memory.has("restored") and not saved_payload.memory.has("inventory"), "버전 3 압축 저장 형식")
	first.free()
	await process_frame

	var restored: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(restored)
	await process_frame
	var restored_player: PlayerState = restored.get_node("PlayerState")
	var restored_essence: EssenceController = restored.get_node("PlayerState/EssenceController")
	var restored_memory: MemorySystem = restored.get_node("MemorySystem")
	var restored_upgrades: SpaceshipUpgradeSystem = restored.get_node("SpaceshipUpgradeSystem")
	var restored_parts: SpaceshipPartsSystem = restored.get_node("SpaceshipPartsSystem")
	var restored_lumi: LumiSystem = restored.get_node("LumiSystem")
	var restored_ship: Spaceship = restored.get_node("Spaceship")
	_assert(restored_player.star_essence == expected_star_essence, "별빛 정수 복원")
	_assert(restored_essence.cohesion == expected_cohesion and not restored_essence.timer.is_stopped(), "응집도와 수집 진행 상태 복원")
	var restored_bar = restored.get_node("CanvasLayer/Canvas/CohesionBar/CollectionBar")
	_assert(restored_bar.timer == restored_essence.timer, "저장된 첫 수집의 진행 바 타이머 연결")
	restored_bar._process(0.0)
	_assert(restored_bar.value > 0.0, "저장된 수집 진행 바 표시")
	_assert(restored_bar.material.get_shader_parameter("fill_per") > 0.0, "저장된 수집 액체 채움 표시")
	_assert(restored_upgrades.get_level(&"collector_lens") == 1, "메인 모듈 레벨 복원")
	_assert(restored_parts.get_level(&"storage_battery") == 1, "파츠 레벨 복원")
	_assert(restored_lumi.get_level(LumiSystem.OBSERVATION) == 1, "루미 레벨 복원")
	_assert(restored_ship.galactic_position == Vector2(321.0, -654.0), "우주 정지 좌표 복원")
	_assert(not restored_ship.is_travelling, "재시작 시 항해 중지")
	_assert(restored_memory.current_planet.planet_id == planet.planet_id, "현재 행성 복원")
	_assert(is_equal_approx(float(restored_memory.planet_states[planet.planet_id].exploration), 77.5), "0.5 단위 탐사도 복원")
	_assert(restored_memory.inventory.is_empty() and restored_memory.get_restored_count(planet.planet_memory_fragment.fragment_id, piece.level, true) == 1, "복원 완료 기억의 압축 보관")
	restored.free()
	await process_frame
	saved_payload.schema_version = 1
	saved_payload.memory.erase("active")
	saved_payload.memory.erase("restored")
	saved_payload.memory.inventory = [{"source_id": String(piece.source.fragment_id), "level": piece.level, "is_faded": true, "restoration": 1, "color_energy_paid": true, "color_energy_rewarded": false, "restored": true}]
	var legacy_file := FileAccess.open("user://autosave.json", FileAccess.WRITE)
	legacy_file.store_string(JSON.stringify(saved_payload))
	legacy_file.close()
	var legacy_main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(legacy_main)
	await process_frame
	var legacy_memory: MemorySystem = legacy_main.get_node("MemorySystem")
	var legacy_save: SaveSystem = legacy_main.get_node("SaveSystem")
	_assert(legacy_memory.get_restored_count(piece.source.fragment_id, piece.level, true) == 1, "버전 1 저장 복원")
	_assert(legacy_save.save_now(), "버전 1 저장을 버전 3으로 기록")
	var upgraded_payload: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://autosave.json"))
	_assert(int(upgraded_payload.get("schema_version", 0)) == 3, "저장 스키마 이전")
	_assert(int(upgraded_payload.get("map_layout_version", 0)) == 3, "새 행성 배치 버전 기록")
	legacy_main.free()
	await process_frame
	upgraded_payload.memory.current_planet_id = "aurelia"
	upgraded_payload.spaceship.galactic_position = [97.0, 71.0]
	var moved_planet_file := FileAccess.open("user://autosave.json", FileAccess.WRITE)
	moved_planet_file.store_string(JSON.stringify(upgraded_payload))
	moved_planet_file.close()
	var moved_main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(moved_main)
	await process_frame
	_assert(moved_main.get_node("Spaceship").galactic_position == Vector2(-70, -220), "기존 아우렐리아 정박 좌표 이전")
	_assert(moved_main.get_node("SaveSystem").needs_schema_upgrade, "좌표 이전 뒤 재저장 예약")
	moved_main.free()
	await process_frame
	upgraded_payload.memory.current_planet_id = "rubra"
	upgraded_payload.spaceship.galactic_position = [126.0, -359.0]
	var newer_planet_file := FileAccess.open("user://autosave.json", FileAccess.WRITE)
	newer_planet_file.store_string(JSON.stringify(upgraded_payload))
	newer_planet_file.close()
	var newer_main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(newer_main)
	await process_frame
	_assert(newer_main.get_node("Spaceship").galactic_position == Vector2(98, -239), "추가 행성의 이전 정박 좌표 이전")
	newer_main.free()
	await process_frame
	var legacy_map_payload: Dictionary = upgraded_payload.duplicate(true)
	legacy_map_payload.map_layout_version = 2
	legacy_map_payload.memory.current_planet_id = "rubra"
	legacy_map_payload.spaceship.galactic_position = [166.0, -221.5]
	var legacy_map_file := FileAccess.open("user://autosave.json", FileAccess.WRITE)
	legacy_map_file.store_string(JSON.stringify(legacy_map_payload))
	legacy_map_file.close()
	var legacy_map_main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(legacy_map_main)
	await process_frame
	_assert(legacy_map_main.get_node("Spaceship").galactic_position == Vector2(98, -239), "옛 지도 항해 중 저장은 현재 행성으로 복원")
	_assert(legacy_map_main.get_node("SaveSystem").needs_schema_upgrade, "옛 지도 저장을 새 좌표로 재저장 예약")
	legacy_map_main.free()
	await process_frame
	var corrupt_file := FileAccess.open("user://autosave.json", FileAccess.WRITE)
	corrupt_file.store_string("{")
	corrupt_file.close()
	var fallback: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(fallback)
	await process_frame
	var fallback_player: PlayerState = fallback.get_node("PlayerState")
	_assert(fallback_player.ether == 0, "손상된 저장은 새 게임으로 시작")
	_assert(FileAccess.file_exists("user://autosave.json.invalid"), "손상된 저장 파일 백업")
	fallback.free()
	quit()

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("저장 검증 실패: %s" % label)
	quit(1)
