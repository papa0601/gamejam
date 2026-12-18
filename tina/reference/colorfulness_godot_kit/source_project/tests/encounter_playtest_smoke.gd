extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main := (load("res://00 scene/main.tscn") as PackedScene).instantiate()
	var save_path := "user://encounter_smoke_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	main.get_node("SaveSystem").save_path = save_path
	root.add_child(main)
	await process_frame
	var map: CsvMap = main.get_node("CanvasLayer/Map")
	var memory: MemorySystem = main.get_node("MemorySystem")
	var nav: NavigationSystem = main.get_node("NavigationSystem")
	var ship: Spaceship = main.get_node("Spaceship")
	var player: PlayerState = main.get_node("PlayerState")
	var encounters := main.get_node("EncounterSystem")
	var pickup: Button = main.get_node("CanvasLayer/Canvas/EncounterPickup")
	var destination := map.planets[1]
	memory.navigation_unlocks[destination.planet_id] = true
	memory.planet_navigation_changed.emit(destination, true)
	player.ether_capacity = encounters.config.detector_ether_per_second * 4 + 2000
	player.credit_ether(player.ether_capacity)
	encounters.unlock_detector()
	encounters.toggle_detector()
	var found: Array[Vector2] = encounters.detected_positions(ship.galactic_position)
	if not _check(found.size() == 1 and encounters.detected_positions(Vector2(9999, 9999)).is_empty(), "First signal and detector range"):
		return
	map.open_map()
	await process_frame
	encounters.toggle_detector()
	main._on_travel_requested(destination)
	if not _check(nav.is_travelling() and not map.visible, "Departure from the normal command path"):
		return
	nav.get_active_session().tick(2.0)
	ship._process(40.0)
	if not _check(pickup.visible, "Travel crossing presents pickup, including across a long frame"):
		return
	pickup.pressed.emit()
	pickup.pressed.emit()
	if not _check(player.encounter_material == 1 and not pickup.visible and encounters.export_state().signals.is_empty(), "Click awards once with detector off and consumes the signal"):
		return
	var restored := preload("res://01 script/Core/encounter_system.gd").new()
	restored.initialize(player)
	restored.import_state(encounters.export_state())
	restored.add_port(&"a", Vector2.ZERO)
	restored.add_port(&"b", Vector2(3000, 0))
	if not _check(restored.export_state().signals.is_empty(), "Reload does not respawn the recovered signal"):
		restored.free()
		return
	for cycle in 25:
		restored._process(300.0)
	if not _check(restored.export_state().signals.size() == 10, "Signal cap after repeated spawn intervals"):
		restored.free()
		return
	restored.free()
	main.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))
	print("Encounter playtest smoke passed.")
	quit()

func _check(ok: bool, label: String) -> bool:
	if not ok:
		push_error(label)
		quit(1)
	return ok
