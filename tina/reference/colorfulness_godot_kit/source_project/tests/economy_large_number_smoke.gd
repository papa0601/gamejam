extends SceneTree

var failures := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var modules := CsvGameDataLoader.load_spaceship_upgrades("res://03 data/tables/spaceship_upgrades.csv")
	var parts := CsvGameDataLoader.load_spaceship_parts("res://03 data/tables/spaceship_parts.csv")
	var panel: SpaceshipUpgradeDefinition
	var radio: SpaceshipUpgradeDefinition
	var cohesion_module: SpaceshipUpgradeDefinition
	var battery: SpaceshipPartDefinition
	var engine: SpaceshipPartDefinition
	var computer: SpaceshipPartDefinition
	var synthesizer: SpaceshipPartDefinition
	for definition in modules:
		match definition.upgrade_id:
			&"photo_panel": panel = definition
			&"radio_telescope": radio = definition
			&"cohesion_module": cohesion_module = definition
	for definition in parts:
		match definition.part_id:
			&"storage_battery": battery = definition
			&"gravity_engine": engine = definition
			&"spacetime_computer": computer = definition
			&"mass_synthesizer": synthesizer = definition
	_assert(panel != null and radio != null and cohesion_module != null and battery != null and engine != null and computer != null and synthesizer != null, "경제 정의")
	var ether_per_second = EconomyNumber.multiply(panel.production_base + panel.get_production_bonus(10000), panel.get_effect(10000), false)
	var cohesion_per_second = EconomyNumber.multiply(radio.production_base + radio.get_production_bonus(10000), radio.get_effect(10000), false)
	var ether_capacity = EconomyNumber.multiply(2000, battery.get_effect(10000))
	var cohesion_capacity = EconomyNumber.multiply(2000, cohesion_module.get_effect(10000))
	_assert(ether_per_second is String and int(EconomyNumber.parts(ether_per_second).e) > 600, "10000레벨 자동 생산")
	_assert(EconomyNumber.compare(ether_capacity, panel.get_next_cost(9999)) > 0, "10000레벨 구매 비용과 저장 용량")
	_assert(EconomyNumber.compare(ether_capacity, engine.get_next_cost(9999)) > 0, "10000레벨 엔진 비용")
	_assert(EconomyNumber.compare(ether_capacity, computer.get_next_cost(9999)) > 0, "10000레벨 연산장치 비용")
	for definition in modules:
		var cost_ratio := EconomyNumber.ratio(definition.get_next_cost(9999), ether_capacity)
		_assert(cost_ratio >= 0.85 and cost_ratio <= 0.95, "모듈별 10000레벨 구매 비용은 에테르 저장 한도의 약 90%")
	for definition in parts:
		if definition.currency != SpaceshipPartDefinition.ETHER:
			continue
		var cost_ratio := EconomyNumber.ratio(definition.get_next_cost(9999), ether_capacity)
		_assert(cost_ratio >= 0.85 and cost_ratio <= 0.95, "파츠별 10000레벨 구매 비용은 에테르 저장 한도의 약 90%")
	_assert(is_equal_approx(engine.get_effect(10000), 101.0) and is_equal_approx(computer.get_effect(10000), 101.0), "10000레벨 항해 효과")
	_assert(synthesizer.max_level >= 999 and 12 + roundi(synthesizer.get_effect(999) * 999) >= 10000, "합성장치로 10000레벨 해금")
	_assert(EconomyNumber.compare(synthesizer.get_next_cost(999), EconomyNumber.divide_floor(cohesion_capacity, 1000)) > 0, "합성장치 비용과 수집 정수의 규모")
	_assert(EconomyNumber.compare(synthesizer.get_next_cost(999), EconomyNumber.multiply(EconomyNumber.divide_floor(cohesion_capacity, 1000), 4)) < 0, "합성장치 비용과 응집 한도 비교")
	var economy := load("res://03 data/config/economy.tres") as EconomyConfig
	var gain = EconomyNumber.multiply(EconomyNumber.add(ether_per_second, cohesion_per_second), economy.cohesion_collection_seconds)
	var fill := EconomyNumber.ratio(gain, cohesion_capacity)
	_assert(fill >= 0.499 and fill <= 0.501, "10,000레벨 30초 자동 수집량은 저장 한도의 50%")
	_assert(EconomyNumber.compare(synthesizer.get_next_cost(999), EconomyNumber.multiply(EconomyNumber.divide_floor(gain, 1000), 7)) < 0, "합성장치 비용은 10,000레벨 자동 수집 일곱 번 이내")
	var state := PlayerState.new()
	state.ether_capacity = ether_capacity
	state.credit_ether(ether_capacity)
	_assert(EconomyNumber.compare(state.ether, ether_capacity) == 0, "큰 수 에테르 적립")
	var before_spend = state.ether
	_assert(state.try_spend_ether(panel.get_next_cost(9999)), "큰 수 에테르 구매")
	_assert(EconomyNumber.compare(state.ether, before_spend) < 0, "큰 수 구매 비용 차감")
	state.credit_star_essence(EconomyNumber.divide_floor(cohesion_capacity, 1000))
	var json := JSON.stringify(state.export_state())
	var decoded: Dictionary = JSON.parse_string(json)
	var restored := PlayerState.new()
	restored.ether_capacity = ether_capacity
	restored.import_state(decoded)
	_assert(EconomyNumber.compare(restored.ether, state.ether) == 0, "큰 수 에테르 JSON 복원")
	_assert(EconomyNumber.compare(restored.star_essence, state.star_essence) == 0, "큰 수 별빛 정수 JSON 복원")
	var essence := EssenceController.new()
	var timer := Timer.new()
	timer.name = "Timer"
	essence.add_child(timer)
	root.add_child(essence)
	essence.set_cohesion_capacity(cohesion_capacity)
	essence.star_essence_generated.connect(state.credit_star_essence)
	essence.add_cohesion(gain)
	_assert(EconomyNumber.ratio(essence.cohesion, cohesion_capacity) >= 0.49, "10,000레벨 수집 직전 응집도")
	var saved_essence: Dictionary = JSON.parse_string(JSON.stringify(essence.export_state()))
	var restored_essence := EssenceController.new()
	var restored_timer := Timer.new()
	restored_timer.name = "Timer"
	restored_essence.add_child(restored_timer)
	root.add_child(restored_essence)
	restored_essence.set_cohesion_capacity(cohesion_capacity)
	restored_essence.import_state(saved_essence)
	_assert(EconomyNumber.compare(restored_essence.cohesion, essence.cohesion) == 0, "큰 수 응집도 JSON 복원")
	var essence_before = state.star_essence
	essence.timer.stop()
	essence._on_timer_timeout()
	_assert(EconomyNumber.compare(state.star_essence, essence_before) > 0, "큰 수 별빛 정수 수집")
	var memory := MemorySystem.new()
	memory.current_planet = load("res://03 data/planets/terra.tres") as CsvPlanetData
	memory.record_ether_generated(ether_per_second)
	_assert(memory.inventory.size() == 1, "큰 생산량의 탐사 이벤트 집계")
	_assert(EconomyFormat.number("1.25e30").ends_with("Q"), "큰 수 SI 표기")
	_assert(EconomyFormat.number(ether_capacity).contains("e"), "SI 범위 초과 지수 표기")
	essence.queue_free()
	restored_essence.queue_free()
	state.free()
	restored.free()
	memory.free()
	quit(1 if failures > 0 else 0)

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("큰 수 경제 검증 실패: %s" % label)
	failures += 1
