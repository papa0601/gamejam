extends SceneTree

const SCENE := preload("res://00 scene/debug_playtest.tscn")

var _save_path := "user://debug_playtest_smoke_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var _failed := false

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var scene := _spawn()
	await process_frame
	var main := scene.get_node("Main")
	var panel := scene.get_node("DebugPlaytestPanel")
	var save: SaveSystem = main.get_node("SaveSystem")
	var memory: MemorySystem = main.get_node("MemorySystem")
	var player: PlayerState = main.get_node("PlayerState")
	var ship: Spaceship = main.get_node("Spaceship")
	var start := memory.current_planet
	var starting_position := ship.galactic_position
	var target := memory.planet_order[17]
	_check(save.save_path == _save_path and save.save_path != SaveSystem.DEFAULT_SAVE_PATH, "Debug save is isolated")
	_check(panel.get_node("Overlay").visible and not main.can_process(), "Panel pauses the game")

	panel.get_node("%FinishExploration").pressed.emit()
	_check(memory.inventory.size() == 1 and memory.inventory[0].is_faded, "Exploration awards the detected memory")
	var faded: MemoryPiece = panel.get_node("%Pieces").get_selected_metadata()
	panel.get_node("%Restore").pressed.emit()
	_check(faded != null and faded.restored and memory.is_planet_navigation_unlocked(memory.planet_order[1]), "Restoration opens the next planet")
	_check(not memory.debug_restore_memory(faded), "Completed memory cannot be restored twice")

	var routes: OptionButton = panel.get_node("%Planets")
	for index in routes.item_count:
		if routes.get_item_metadata(index) == target:
			routes.select(index)
			break
	panel.get_node("%OpenRoute").pressed.emit()
	_check(memory.is_planet_navigation_unlocked(target) and memory.inventory.is_empty(), "Route restored predecessor memories")
	_check(memory.current_planet == start and ship.galactic_position == starting_position, "Route preserves location")
	_check(not main.get_node("ProgressionSystem").visited.has(String(target.planet_id)), "Route preserves arrival-based progression")
	_check(main.get_node("EncounterSystem").detector_unlocked and main.get_node("EssenceFacility").unlocked, "Unlock events reach the detector and facility")

	memory._process(1000.0)
	panel.set_open(false)
	panel.set_open(true)
	panel.get_node("%FinishExploration").pressed.emit()
	var essence_before = player.star_essence
	var fragment: MemoryPiece = panel.get_node("%Pieces").get_selected_metadata()
	if fragment != null and not fragment.is_faded:
		var reward_before := player.color_energy.duplicate()
		panel.get_node("%Restore").pressed.emit()
		_check(fragment.restored and player.star_essence == essence_before, "Fragment restoration skips investigation costs")
		for id in fragment.color_energy_reward:
			_check(player.color_energy[id] == reward_before[id] + fragment.color_energy_reward[id], "Fragment awards its normal color reward")
	else:
		_check(false, "Regular fragment is available after detection")

	var amounts: LineEdit = panel.get_node("%Amount")
	var currencies: OptionButton = panel.get_node("%Currencies")
	var credit: Button = panel.get_node("%Credit")
	_check(credit.text == "정수 지급", "Essence grant is ready when the panel opens")
	amounts.text = "20"
	credit.pressed.emit()
	_check(player.star_essence == essence_before + 20, "Essence grant reaches the wallet")
	amounts.text = "1e18"
	credit.pressed.emit()
	_check(EconomyNumber.compare(player.star_essence, "1e18") >= 0, "Essence accepts large economy numbers")
	currencies.select(0)
	amounts.text = "999999"
	credit.pressed.emit()
	_check(player.ether == player.ether_capacity, "Ether grant respects capacity")
	amounts.text = "20"
	var blue_before: int = player.color_energy.blue
	currencies.select(2)
	credit.pressed.emit()
	_check(player.color_energy.blue == blue_before + 20, "Color energy grant uses the chosen color")
	var material_before := player.get_encounter_material("d")
	currencies.select(currencies.item_count - 1)
	credit.pressed.emit()
	amounts.text = "-1"
	credit.pressed.emit()
	_check(player.get_encounter_material("d") == material_before + 20, "Material grant uses the chosen type and rejects negative amounts")
	_check_part_settings(main, panel)

	var overlay: Control = panel.get_node("Overlay")
	var launcher: Button = panel.get_node("OpenPanel")
	var toggle := InputEventKey.new()
	toggle.pressed = true
	toggle.keycode = KEY_F4
	amounts.grab_focus()
	root.push_input(toggle)
	_check(not overlay.visible and launcher.visible and main.can_process(), "Shortcut resumes play while the amount field has focus")
	await process_frame
	_click(launcher)
	_check(overlay.visible and not launcher.visible and not main.can_process(), "Launcher reopens the panel")
	_click(panel.get_node("%Close"))
	_check(not overlay.visible and main.can_process(), "Resume button closes the panel")
	root.push_input(toggle)
	_check(overlay.visible and not main.can_process(), "Shortcut reopens the panel")
	toggle.echo = true
	root.push_input(toggle)
	_check(overlay.visible, "Holding F4 does not toggle the panel repeatedly")
	toggle.echo = false
	toggle.alt_pressed = true
	root.push_input(toggle)
	_check(overlay.visible, "Modified F4 does not toggle the panel")
	await create_timer(save.save_delay_seconds + 0.2).timeout
	_check(FileAccess.file_exists(_save_path), "Autosave runs while the panel is open")
	scene.free()
	scene = _spawn()
	await process_frame
	memory = scene.get_node("Main/MemorySystem")
	player = scene.get_node("Main/PlayerState")
	_check(player.get_encounter_material("d") == material_before + 20 and memory.is_planet_navigation_unlocked(target), "Debug progress and grants reload")
	_check(EconomyNumber.compare(player.star_essence, "1e18") >= 0, "Essence grant reloads")
	var parts: SpaceshipPartsSystem = scene.get_node("Main/SpaceshipPartsSystem")
	var facility := scene.get_node("Main/EssenceFacility")
	_check(parts.get_level(&"mass_synthesizer") == 1 and parts.get_global_level_cap_bonus() > 0, "Ship part level and effect reload")
	_check(facility.level(facility.parts[0]) == 4 and facility.stored == facility.capacity(), "Facility part level and storage reload")
	_check(memory.get_restored_count(faded.source.fragment_id, faded.level, true) == 1, "Restored archive keeps a single entry")
	scene.free()
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	if not _failed:
		print("Debug playtest smoke passed.")
	quit(1 if _failed else 0)

func _spawn() -> Node:
	var scene := SCENE.instantiate()
	scene.debug_save_path = _save_path
	root.add_child(scene)
	return scene

func _check_part_settings(main: Node, panel: Node) -> void:
	var parts: SpaceshipPartsSystem = main.get_node("SpaceshipPartsSystem")
	var modules: SpaceshipUpgradeSystem = main.get_node("SpaceshipUpgradeSystem")
	var progression: ProgressionSystem = main.get_node("ProgressionSystem")
	var memory: MemorySystem = main.get_node("MemorySystem")
	var player: PlayerState = main.get_node("PlayerState")
	var ship: Spaceship = main.get_node("Spaceship")
	var facility := main.get_node("EssenceFacility")
	parts.part_purchased.connect(func(_id: StringName, _level: int) -> void:
		_check(false, "Setting a debug level must not count as a purchase"))
	_set_part(panel, &"storage_battery", 3)
	_check(parts.get_level(&"storage_battery") == 0, "Locked parts retain the arrival requirement")
	for planet in memory.planet_order:
		if planet.planet_id in [&"cobaltis", &"pelagia", &"viola", &"noctis"]:
			progression.record_planet_arrival(planet)
	_set_part(panel, &"gravity_engine", 2)
	_check(parts.get_level(&"gravity_engine") == 0, "Dependent parts require a prerequisite")
	var wallet_before = player.star_essence
	var original_capacity = player.ether_capacity
	var original_speed := ship.travel_speed
	_set_part(panel, &"storage_battery", 3)
	_check(parts.get_level(&"storage_battery") == 3 and EconomyNumber.compare(player.ether_capacity, original_capacity) > 0, "Battery level updates wallet capacity")
	player.credit_ether(player.ether_capacity)
	_set_part(panel, &"storage_battery", 0)
	_check(parts.get_level(&"storage_battery") == 3 and player.ether == player.ether_capacity, "Battery cannot discard held ether")
	_set_part(panel, &"gravity_engine", 2)
	_set_part(panel, &"spacetime_computer", 1)
	_set_part(panel, &"mass_synthesizer", 1)
	_check(ship.travel_speed > original_speed and parts.get_fuel_efficiency() > 1.0, "Navigation part effects update")
	_check(parts.get_level(&"mass_synthesizer") == 1 and modules.level_cap_bonus == parts.get_global_level_cap_bonus(), "Synthesizer updates module cap")
	_check(player.star_essence == wallet_before, "Part settings do not charge essence")
	var battery := parts.get_definitions().filter(func(part: SpaceshipPartDefinition) -> bool: return part.part_id == &"storage_battery")[0] as SpaceshipPartDefinition
	_set_part(panel, &"storage_battery", battery.max_level + 1)
	_set_part(panel, &"mass_synthesizer", 0)
	_check(parts.get_level(&"mass_synthesizer") == 1, "Synthesizer cannot invalidate a dependent level cap")
	var storage_capacity: int = facility.capacity()
	var material_before := player.get_encounter_material("a")
	_set_part(panel, &"storage_a", 4)
	_check(facility.level(facility.parts[0]) == 4 and facility.capacity() > storage_capacity, "Facility level updates storage capacity without docking")
	_check(player.get_encounter_material("a") == material_before, "Facility debug level does not charge materials")
	facility._process(facility.config.production_period * 1000)
	_set_part(panel, &"storage_a", 1)
	_check(facility.level(facility.parts[0]) == 4 and facility.stored == facility.capacity(), "Facility cannot discard stored essence")

func _set_part(panel: Node, id: StringName, level: int) -> void:
	var options: OptionButton = panel.get_node("%Parts")
	for index in options.item_count:
		if options.get_item_metadata(index).id == id:
			options.select(index)
			options.item_selected.emit(index)
			panel.get_node("%PartLevel").text = str(level)
			panel.get_node("%SetPartLevel").pressed.emit()
			return
	_check(false, "Missing part option: %s" % id)

func _click(button: Button) -> void:
	var pointer := button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = pointer
	motion.global_position = pointer
	root.push_input(motion)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = pointer
	click.global_position = pointer
	click.pressed = true
	root.push_input(click)
	click.pressed = false
	root.push_input(click)

func _check(ok: bool, label: String) -> void:
	if not ok:
		_failed = true
		push_error(label)
