extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var save_path := "user://facility_smoke_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var main := _spawn_game(save_path)
	await process_frame
	var facility := main.get_node("EssenceFacility")
	var encounters := main.get_node("EncounterSystem")
	var map: CsvMap = main.get_node("CanvasLayer/Map")
	var player: PlayerState = main.get_node("PlayerState")
	var ship: Spaceship = main.get_node("Spaceship")
	if not _check(not facility.unlocked and not encounters.detector_unlocked, "Both features initially locked"):
		return
	_unlock(main, map.planets[15])
	if not _check(encounters.detector_unlocked and not facility.unlocked, "Detector unlocks at 16"):
		return
	var detector_button: Button = map.get_node("Canvas/Panel/Margin/VBox/DetectorToggle")
	player.ether_capacity = encounters.config.detector_ether_per_second * 4 + 2000
	player.credit_ether(player.ether_capacity)
	detector_button.pressed.emit()
	var before: int = player.ether
	encounters._process(1.0)
	if not _check(encounters.detector_active and before - player.ether == encounters.config.detector_ether_per_second, "Map toggle charges recurring ether"):
		return
	detector_button.pressed.emit()
	player.try_spend_ether(player.ether)
	player.credit_ether(encounters.config.detector_ether_per_second - 1)
	detector_button.pressed.emit()
	if not _check(not encounters.detector_active, "Detector rejects activation when ether is insufficient"):
		return
	player.credit_ether(player.ether_capacity)
	_unlock(main, map.planets[17])
	if not _check(facility.unlocked and facility.parts.size() == 4 and facility.levels.values() == [1, 1, 1, 1], "Facility unlocks at 18 with all four parts installed"):
		return
	ship.galactic_position = map.planets[16].galactic_position
	ship.galactic_position_changed.emit(ship.galactic_position)
	map.open_map()
	map._facility_selected = true
	map._on_travel_pressed()
	if not _check(ship.is_travelling and ship.target_position == facility.config.position, "Map travel button routes to the separate facility"):
		return
	ship._process(1000.0)
	map.open_map()
	facility._process(facility.config.production_period * 20)
	if not _check(facility.is_docked() and facility.stored == facility.capacity(), "Facility arrival and storage cap"):
		return
	var capacity: int = facility.capacity()
	var production: int = facility.production()
	var storage_part: Dictionary = facility.parts[0]
	var production_part: Dictionary = facility.parts[2]
	var cost: int = facility.upgrade_cost(storage_part)
	if not _check(cost == 15, "First upgrade requires 15 materials"):
		return
	player.credit_encounter_material(cost, "b")
	if not _check(not facility.try_upgrade(0), "Wrong material cannot upgrade storage A"):
		return
	player.credit_encounter_material(cost, "a")
	map.facility_upgrade_requested.emit(0)
	player.credit_encounter_material(facility.upgrade_cost(production_part), "c")
	map.facility_upgrade_requested.emit(2)
	if not _check(facility.upgrade_cost(storage_part) == cost * 2 and facility.capacity() > capacity and facility.production() > production, "Correct material increases each effect and increases cost linearly"):
		return
	map._on_travel_pressed()
	if not _check(facility.stored == 0 and player.star_essence == capacity, "Docked collection credits stored essence"):
		return
	facility._process(facility.config.production_period)
	main.free()
	main = _spawn_game(save_path)
	await process_frame
	facility = main.get_node("EssenceFacility")
	player = main.get_node("PlayerState")
	if not _check(facility.unlocked and facility.is_docked() and facility.levels.storage_a == 2 and facility.stored == facility.production() and player.get_encounter_material("b") == cost, "Facility and typed material save restored"):
		return
	main.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	print("Essence facility smoke passed.")
	quit()

func _spawn_game(save_path: String) -> Node:
	var main := (load("res://00 scene/main.tscn") as PackedScene).instantiate()
	main.get_node("SaveSystem").save_path = save_path
	root.add_child(main)
	return main

func _unlock(main: Node, planet: CsvPlanetData) -> void:
	var memory: MemorySystem = main.get_node("MemorySystem")
	memory.navigation_unlocks[planet.planet_id] = true
	memory.planet_navigation_changed.emit(planet, true)

func _check(ok: bool, label: String) -> bool:
	if not ok:
		push_error(label)
		quit(1)
	return ok
