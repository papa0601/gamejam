extends SceneTree

const PLANET_CATALOG := preload("res://03 data/planets/catalog.tres")
const MEMORY_CONFIG := preload("res://03 data/config/memory_system.tres")
const TRAVEL_CONFIG := preload("res://03 data/config/travel.tres")
const ECONOMY_CONFIG := preload("res://03 data/config/economy.tres")
const UPGRADES_CSV := "res://03 data/tables/spaceship_upgrades.csv"
const PARTS_CSV := "res://03 data/tables/spaceship_parts.csv"
const OBSERVATION_CSV := "res://03 data/tables/lumi_observation.csv"
const ANALYSIS_CSV := "res://03 data/tables/lumi_analysis.csv"

var failures := 0

func _init() -> void:
	var planets: Array[CsvPlanetData] = PLANET_CATALOG.planets
	_assert(PLANET_CATALOG.is_valid_definition(), "행성 카탈로그 유효성")
	_assert(planets.size() == 36, "6개 행성군의 행성 정의 수")
	_assert(planets.all(func(planet: CsvPlanetData) -> bool: return planet.is_valid_definition()), "행성 정의 유효성")
	_assert(planets[0].memory_fragment_drops.size() == 2, "테라 기억 파편 참조")
	_assert(planets[5].planet_id == &"aurelia", "두 번째 행성군 시작")
	var group_ids := [&"blue", &"purple", &"red", &"orange", &"yellow", &"green"]
	var group_sizes := [5, 5, 6, 6, 7, 7]
	var group_starts := [0, 5, 10, 16, 22, 29]
	for group_index in group_ids.size():
		for local_index in group_sizes[group_index]:
			_assert(planets[group_starts[group_index] + local_index].group_id == group_ids[group_index], "행성군 순서와 5~7개 구성")
	for index in planets.size():
		var planet := planets[index]
		_assert(planet.memory_fragment_drops.size() == 2, "행성당 일반 기억 두 종류: %s" % planet.planet_id)
		if index > 0:
			_assert(EconomyNumber.compare(planet.get_exploration_target(), planets[index - 1].get_exploration_target()) > 0, "탐사 요구도 증가: %s" % planet.planet_id)
			_assert(planet.planet_memory_fragment.fixed_level > planets[index - 1].planet_memory_fragment.fixed_level, "기억 레벨 증가: %s" % planet.planet_id)
		var cost := planet.planet_memory_fragment.restoration_color_energy_cost
		_assert(int(cost["blue"]) > 0, "이전 행성군의 파랑 에너지 사용: %s" % planet.planet_id)
		_assert(int(cost["purple"]) > 0 if index >= 5 else int(cost["purple"]) == 0, "보라 에너지 도입 구간: %s" % planet.planet_id)
		if index >= 10:
			_assert(int(cost[String(planet.group_id)]) > 0, "주력 색채 에너지 비용: %s" % planet.planet_id)
		for fragment in planet.memory_fragment_drops:
			_assert(fragment.base_restoration_requirement == fragment.base_level * 150, "기억 파편 복원 요구도: %s" % fragment.fragment_id)
	_assert(int(planets[4].memory_fragment_drops[0].color_energy_reward["purple"]) > 0, "다음 행성군 진입용 보라 에너지 공급")
	for boundary_index in range(2, group_starts.size()):
		var boundary: int = group_starts[boundary_index]
		var incoming := String(group_ids[boundary_index])
		var first_cost := int(planets[boundary].planet_memory_fragment.restoration_color_energy_cost[incoming])
		var bridge_reward := int(planets[boundary - 1].memory_fragment_drops[0].color_energy_reward[incoming])
		_assert(bridge_reward >= first_cost, "다음 행성군 진입 색채 공급: %s" % incoming)
	for index in range(1, planets.size()):
		var distance := planets[index - 1].galactic_position.distance_to(planets[index].galactic_position)
		_assert(distance >= 145.0 if group_starts.has(index) else distance >= 48.0 and distance <= 95.0, "군 간 장거리·군 내부 분산 배치: %s" % planets[index].planet_id)
		if index < 22:
			_assert(ceili(distance * 5.0) <= 2000, "초기 에테르 보유 한도 안의 초중반 인접 항해: %s" % planets[index].planet_id)
	_assert(ceili(planets[0].galactic_position.distance_to(planets[5].galactic_position) * 5.0) * 2 <= 2000, "초기 한도 안의 테라·아우렐리아 직항 왕복")
	var config: MemorySystemConfig = MEMORY_CONFIG
	_assert(config != null and config.is_valid_definition(), "기억 시스템 밸런스")
	_assert(config.exploration_grade_values == PackedFloat32Array([0.5, 1.0, 2.0, 4.0]), "기본 탐사 증가 등급")
	_assert(config.fragment_respawn_interval_range == Vector2(180.0, 300.0), "파편 재탐지 간격")
	var upgrades := CsvGameDataLoader.load_spaceship_upgrades(UPGRADES_CSV)
	_assert(upgrades.size() == 4, "업그레이드 정의 수")
	_assert(upgrades.all(func(definition: SpaceshipUpgradeDefinition) -> bool: return definition.is_valid_definition()), "업그레이드 정의 유효성")
	_assert(upgrades[1].production_base == 1.0 and upgrades[2].production_base == 1.0, "광전 패널·전파 망원경 생산 기반값")
	_assert(upgrades[1].get_production_bonus(9) == 0.0 and upgrades[1].get_production_bonus(10) == 1.0 and upgrades[1].get_production_bonus(200) == 20.0 and upgrades[1].get_production_bonus(10000) == 20.0, "10레벨 생산 보너스와 상한")
	var parts := CsvGameDataLoader.load_spaceship_parts(PARTS_CSV)
	_assert(parts.size() == 4, "파츠 정의 수")
	_assert(parts.all(func(definition: SpaceshipPartDefinition) -> bool: return definition.is_valid_definition()), "파츠 정의 유효성")
	_assert(parts[3].currency == SpaceshipPartDefinition.STAR_ESSENCE and parts[3].effect_target == &"global_level_cap_bonus", "합성장치 정의")
	var travel: TravelDefinition = TRAVEL_CONFIG
	_assert(travel != null and travel.base_fuel_cost_per_distance == 5.0 and travel.base_travel_speed == 2.3 and travel.departure_grace_seconds == 1.5, "항해 연료·속도·보호 구간 정의")
	_assert(travel.galaxy_bounds == Rect2(-520, -348, 1056, 912), "행성군 지도 범위 정의")
	for planet in planets:
		var margin := Vector2.ONE * planet.radius
		_assert(travel.galaxy_bounds.encloses(Rect2(planet.galactic_position - margin, margin * 2.0)), "행성 반경을 포함하는 은하 지도 범위: %s" % planet.planet_id)
	_assert(ECONOMY_CONFIG.is_valid_definition() and ECONOMY_CONFIG.cohesion_threshold == 1000, "경제 설정")
	var observation := CsvGameDataLoader.load_lumi_observation(OBSERVATION_CSV)
	_assert(observation != null and observation.is_valid_definition() and observation.weights_by_level.size() == 301, "관측 알고리즘 정의")
	_assert(observation.get_weights(100)[3] < 2.0 and observation.get_weights(100)[3] > observation.get_weights(0)[3], "관측 가중치 완만한 증가")
	_assert(int(observation.get_cost(40)["purple"]) == 0 and int(observation.get_cost(41)["purple"]) > 0, "관측 에너지 구간")
	var analysis := CsvGameDataLoader.load_lumi_analysis(ANALYSIS_CSV)
	_assert(analysis != null and analysis.is_valid_definition() and analysis.restoration_bonus_by_level.size() == 301 and analysis.restoration_bonus_by_level[100] == 300 and analysis.restoration_bonus_by_level[300] == 900, "분석 알고리즘 정의")
	_assert(int(analysis.get_cost(40)["purple"]) == 0 and int(analysis.get_cost(41)["purple"]) > 0, "분석 에너지 구간")
	_assert(CsvGameDataLoader.load_spaceship_upgrades(_write_fixture("duplicate_upgrades", "upgrade_id,display_name,description,currency,base_cost,cost_growth,base_effect,effect_growth,max_level,effect_target,prerequisite_id\na,A,,ether,1,1,1,1,1,ether_per_click,\na,B,,ether,1,1,1,1,1,ether_per_click," )).size() == 1, "중복 업그레이드 제외")
	_assert(CsvReader.read_document(_write_fixture("bad_columns", "id,value\na,1,extra"))["errors"].size() == 1, "공통 CSV 리더 열 수 검증")
	_assert(CsvGameDataLoader.load_spaceship_parts(_write_fixture("duplicate_parts", "part_id,display_name,description,currency,base_cost,cost_growth,base_effect,effect_growth,max_level,effect_target,prerequisite_id\na,A,,ether,1,1,1,1,1,ether_capacity,\na,B,,ether,1,1,1,1,1,ether_capacity,")).size() == 1, "중복 파츠 제외")
	_assert(CsvGameDataLoader.load_spaceship_parts(_write_fixture("invalid_part_currency", "part_id,display_name,description,currency,base_cost,cost_growth,base_effect,effect_growth,max_level,effect_target,prerequisite_id\na,A,,color,1,1,1,1,1,ether_capacity,")).is_empty(), "잘못된 파츠 통화 제외")
	_assert(CsvGameDataLoader.load_spaceship_parts(_write_fixture("invalid_part_target", "part_id,display_name,description,currency,base_cost,cost_growth,base_effect,effect_growth,max_level,effect_target,prerequisite_id\na,A,,ether,1,1,1,1,1,unknown,")).is_empty(), "잘못된 파츠 효과 대상 제외")
	_assert(CsvGameDataLoader.load_spaceship_parts(_write_fixture("missing_part_prerequisite", "part_id,display_name,description,currency,base_cost,cost_growth,base_effect,effect_growth,max_level,effect_target,prerequisite_id\na,A,,ether,1,1,1,1,1,ether_capacity,missing")).is_empty(), "없는 선행 파츠 제외")
	quit(1 if failures > 0 else 0)

func _assert(condition: bool, label: String) -> void:
	if not condition:
		push_error("CSV 검증 실패: %s" % label)
		failures += 1

func _write_fixture(name: String, contents: String) -> String:
	var path := "user://%s.csv" % name
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(contents)
	return path
