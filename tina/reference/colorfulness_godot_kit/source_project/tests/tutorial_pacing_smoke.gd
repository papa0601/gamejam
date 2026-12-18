extends SceneTree

## 초당 2회 클릭·구매 가능 시 렌즈 구매 경로의 첫 도착 시간을 재현합니다.
func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node2D = load("res://00 scene/main.tscn").instantiate()
	(main.get_node("SaveSystem") as SaveSystem).save_path = "user://tutorial_pacing_smoke.json"
	root.add_child(main)
	await process_frame
	var memory: MemorySystem = main.get_node("MemorySystem")
	var player: PlayerState = main.get_node("PlayerState")
	var ether: EtherController = main.get_node("PlayerState/EtherController")
	var upgrades: SpaceshipUpgradeSystem = main.get_node("SpaceshipUpgradeSystem")
	var navigation: NavigationSystem = main.get_node("NavigationSystem")
	memory.exploration_grade_values = PackedFloat32Array([1.875])
	memory.exploration_variance_range = Vector2.ONE
	var lens: SpaceshipUpgradeDefinition = upgrades.get_definitions()[0]
	var found_at := -1.0
	var ready_at := -1.0
	for tick in 2400:
		var elapsed := (tick + 1) * 0.5
		ether._add_progress(ether.ether_per_click, true)
		if found_at < 0.0 and upgrades.can_purchase(lens):
			upgrades.try_purchase(lens.upgrade_id)
		if found_at < 0.0 and not memory.inventory.is_empty():
			found_at = elapsed
			_assert(memory.attempt_restoration(memory.inventory[0]), "첫 기억 조사")
		var destination := memory.planet_order[1]
		var fuel := navigation.get_fuel_cost(memory.current_planet.galactic_position, destination.galactic_position)
		if found_at >= 0.0 and player.has_ether(fuel):
			ready_at = elapsed
			break
	_assert(found_at >= 0.0 and ready_at >= found_at, "첫 기억과 항해 준비 완료")
	var distance := memory.planet_order[0].galactic_position.distance_to(memory.planet_order[1].galactic_position)
	var estimated_arrival := ready_at + distance / (main.get_node("Spaceship") as Spaceship).travel_speed + 10.0
	_assert(estimated_arrival >= 300.0 and estimated_arrival <= 600.0, "첫 항해 5~10분 목표: %.1f초" % estimated_arrival)
	print("첫 기억 %.1f초, 연료 준비 %.1f초, UI 10초 포함 예상 도착 %.1f초" % [found_at, ready_at, estimated_arrival])
	main.free()
	quit()

func _assert(ok: bool, label: String) -> void:
	if not ok:
		push_error("튜토리얼 시간 검증 실패: %s" % label)
		quit(1)
