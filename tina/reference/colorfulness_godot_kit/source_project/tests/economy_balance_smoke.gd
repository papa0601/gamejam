extends SceneTree

var failures := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var modules := CsvGameDataLoader.load_spaceship_upgrades("res://03 data/tables/spaceship_upgrades.csv")
	var parts := CsvGameDataLoader.load_spaceship_parts("res://03 data/tables/spaceship_parts.csv")
	var panel: SpaceshipUpgradeDefinition
	var radio: SpaceshipUpgradeDefinition
	var cohesion: SpaceshipUpgradeDefinition
	var battery: SpaceshipPartDefinition
	for definition in modules:
		match definition.upgrade_id:
			&"photo_panel": panel = definition
			&"radio_telescope": radio = definition
			&"cohesion_module": cohesion = definition
	for definition in parts:
		if definition.part_id == &"storage_battery":
			battery = definition
	_assert(panel != null and radio != null and cohesion != null and battery != null, "밸런스 CSV 정의")
	_assert(roundi(2000.0 * battery.get_effect(1)) == 2300, "첫 배터리 용량")
	_assert(roundi(2000.0 * battery.get_effect(42)) > 700000, "최대 배터리 용량")
	_assert(battery.get_next_cost(41) < roundi(2000.0 * battery.get_effect(41)), "후반 배터리 비용을 저장 가능")
	_assert(panel.get_next_cost(41) < roundi(2000.0 * battery.get_effect(42)), "마지막 패널 비용을 저장 가능")
	_assert(is_equal_approx(panel.effect_growth, battery.effect_growth), "에테르 생산과 저장 증가율")
	_assert(is_equal_approx(radio.effect_growth, cohesion.effect_growth), "응집 생산과 저장 증가율")
	var economy := load("res://03 data/config/economy.tres") as EconomyConfig
	_assert(economy.cohesion_threshold == 1000 and is_equal_approx(economy.cohesion_collection_seconds, 30.0), "기존 수집 시작점과 30초 주기")
	_assert(is_equal_approx(panel.production_base, 1.0) and is_equal_approx(radio.production_base, 1.0), "1레벨 자동 생산 기본량 1")
	_assert(panel.get_production_bonus(1) == 0.0 and panel.get_production_bonus(10) == 1.0 and panel.get_production_bonus(200) == 20.0 and panel.get_production_bonus(10000) == 20.0, "10레벨 보너스와 최대 상한")
	for level in [1, 10, 20, 40, 100, 200]:
		var rate: float = (panel.production_base + panel.get_production_bonus(level)) * panel.get_effect(level) + (radio.production_base + radio.get_production_bonus(level)) * radio.get_effect(level)
		var same_level_capacity: float = 2000.0 * cohesion.get_effect(level)
		var fill: float = (economy.cohesion_threshold + economy.cohesion_collection_seconds * rate) / same_level_capacity
		_assert(fill < 0.5 and fill > 0.1 if level < 200 else is_equal_approx(fill, 0.5), "1~200레벨 30초 자동 수집 비율")
	var automatic_rate: float = (panel.production_base + panel.get_production_bonus(42)) * panel.get_effect(42) + (radio.production_base + radio.get_production_bonus(40)) * radio.get_effect(40)
	var capacity: float = 2000.0 * cohesion.get_effect(40)
	_assert((1000.0 + economy.cohesion_collection_seconds * automatic_rate) / capacity > 0.16 and (1000.0 + economy.cohesion_collection_seconds * automatic_rate) / capacity < 0.18, "42/40레벨 30초 수집은 약 17% 충전")
	for definition in modules:
		_assert(definition.cost_growth > definition.effect_growth, "모듈별 비용 배율은 효과 배율보다 조금 큼")
	_assert(10000.0 * log(panel.effect_growth) / log(10.0) > 308.0, "10000레벨은 실수 범위 밖")
	_assert(EconomyFormat.number(1234.0).ends_with("k"), "천 단위 SI 표기")
	_assert(EconomyFormat.number(1234567.0).ends_with("M"), "백만 단위 SI 표기")
	quit(1 if failures > 0 else 0)

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("경제 밸런스 검증 실패: %s" % label)
	failures += 1
