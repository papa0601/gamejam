class_name CsvGameDataLoader
extends RefCounted

## 표형 밸런스 CSV를 타입화된 정적 정의로 변환합니다.
## spaceship_upgrades.csv를 타입화된 모듈 정의 목록으로 읽습니다.
static func load_spaceship_upgrades(csv_path: String) -> Array[SpaceshipUpgradeDefinition]:
	var definitions: Array[SpaceshipUpgradeDefinition] = []
	var upgrade_ids := {}
	for row in _read_rows(csv_path):
		var definition := SpaceshipUpgradeDefinition.new()
		definition.upgrade_id = StringName(row.get("upgrade_id", ""))
		if definition.upgrade_id.is_empty() or upgrade_ids.has(definition.upgrade_id):
			push_warning("업그레이드 CSV의 비어 있거나 중복된 ID를 건너뜁니다: %s" % definition.upgrade_id)
			continue
		definition.display_name = row.get("display_name", "모듈")
		definition.description = row.get("description", "")
		definition.currency = StringName(row.get("currency", ""))
		definition.base_cost = _to_float(row.get("base_cost", "0"))
		definition.cost_growth = _to_float(row.get("cost_growth", "0"))
		definition.base_effect = _to_float(row.get("base_effect", "0"))
		definition.effect_growth = _to_float(row.get("effect_growth", "0"))
		definition.production_base = _to_float(row.get("production_base", "0"))
		definition.production_bonus_interval = _to_int(row.get("production_bonus_interval", "0"))
		definition.production_bonus_amount = _to_float(row.get("production_bonus_amount", "0"))
		definition.production_bonus_cap = _to_float(row.get("production_bonus_cap", "0"))
		definition.production_early_growth = _to_float(row.get("production_early_growth", "0"))
		definition.production_early_growth_levels = _to_int(row.get("production_early_growth_levels", "0"))
		definition.max_level = _to_int(row.get("max_level", "0"))
		definition.effect_target = StringName(row.get("effect_target", ""))
		definition.prerequisite_id = StringName(row.get("prerequisite_id", ""))
		if not definition.is_valid_definition():
			push_warning("유효하지 않은 업그레이드 CSV 행을 건너뜁니다: %s" % definition.upgrade_id)
			continue
		upgrade_ids[definition.upgrade_id] = true
		definitions.append(definition)
	var resolved_definitions: Array[SpaceshipUpgradeDefinition] = []
	for definition in definitions:
		if not definition.prerequisite_id.is_empty() and not upgrade_ids.has(definition.prerequisite_id):
			push_warning("존재하지 않는 선행 모듈을 참조하는 업그레이드를 건너뜁니다: %s" % definition.upgrade_id)
			continue
		resolved_definitions.append(definition)
	return resolved_definitions

## spaceship_parts.csv를 타입화된 파츠 정의 목록으로 읽습니다.
static func load_spaceship_parts(csv_path: String) -> Array[SpaceshipPartDefinition]:
	var definitions: Array[SpaceshipPartDefinition] = []
	var part_ids := {}
	for row in _read_rows(csv_path):
		var definition := SpaceshipPartDefinition.new()
		definition.part_id = StringName(row.get("part_id", ""))
		if definition.part_id.is_empty() or part_ids.has(definition.part_id):
			push_warning("파츠 CSV의 비어 있거나 중복된 ID를 건너뜁니다: %s" % definition.part_id)
			continue
		definition.display_name = row.get("display_name", "파츠")
		definition.description = row.get("description", "")
		definition.currency = StringName(row.get("currency", ""))
		definition.base_cost = _to_float(row.get("base_cost", "0"))
		definition.cost_growth = _to_float(row.get("cost_growth", "0"))
		definition.base_effect = _to_float(row.get("base_effect", "0"))
		definition.effect_growth = _to_float(row.get("effect_growth", "0"))
		definition.max_level = _to_int(row.get("max_level", "0"))
		definition.effect_target = StringName(row.get("effect_target", ""))
		definition.prerequisite_id = StringName(row.get("prerequisite_id", ""))
		if not definition.is_valid_definition():
			push_warning("유효하지 않은 파츠 CSV 행을 건너뜁니다: %s" % definition.part_id)
			continue
		part_ids[definition.part_id] = true
		definitions.append(definition)
	var resolved_definitions: Array[SpaceshipPartDefinition] = []
	for definition in definitions:
		if not definition.prerequisite_id.is_empty() and not part_ids.has(definition.prerequisite_id):
			push_warning("존재하지 않는 선행 파츠를 참조하는 항목을 건너뜁니다: %s" % definition.part_id)
			continue
		resolved_definitions.append(definition)
	return resolved_definitions

## lumi_observation.csv를 레벨별 탐사 등급 가중치 정의로 읽습니다.
static func load_lumi_observation(csv_path: String) -> LumiObservationDefinition:
	var definition := LumiObservationDefinition.new()
	var rows := _read_rows(csv_path)
	var levels := {}
	for row in rows:
		var level := _to_int(row.get("level", "-1"))
		if level < 0 or levels.has(level):
			push_warning("관측 알고리즘 CSV의 잘못된 레벨을 건너뜁니다: %s" % level)
			continue
		var weights := PackedFloat32Array([
			_to_float(row.get("weight_grade_1", "0")),
			_to_float(row.get("weight_grade_2", "0")),
			_to_float(row.get("weight_grade_3", "0")),
			_to_float(row.get("weight_grade_4", "0")),
		])
		levels[level] = {"weights": weights, "cost": _parse_color_energy_cost(row)}
	if levels.is_empty():
		return null
	for level in range(levels.keys().max() + 1):
		if not levels.has(level):
			push_warning("관측 알고리즘 CSV에 레벨이 비어 있습니다: %d" % level)
			return null
		definition.weights_by_level.append(levels[level].weights)
		definition.restoration_bonus_by_level.append(0)
		definition.cost_by_level.append(levels[level].cost)
	if not definition.is_valid_definition():
		push_warning("유효하지 않은 관측 알고리즘 CSV를 무시합니다: %s" % csv_path)
		return null
	return definition

## lumi_analysis.csv를 분석 알고리즘 정의로 읽습니다. 등급 가중치는 균등값으로 채웁니다.
static func load_lumi_analysis(csv_path: String) -> LumiObservationDefinition:
	var definition := LumiObservationDefinition.new()
	var rows := _read_rows(csv_path)
	var levels := {}
	for row in rows:
		var level := _to_int(row.get("level", "-1"))
		if level < 0 or levels.has(level):
			push_warning("분석 알고리즘 CSV의 잘못된 레벨을 건너뜁니다: %s" % level)
			continue
		levels[level] = {
			"bonus": maxi(0, _to_int(row.get("restoration_bonus", "0"))),
			"cost": _parse_color_energy_cost(row),
		}
	if levels.is_empty():
		return null
	for level in range(levels.keys().max() + 1):
		if not levels.has(level):
			push_warning("분석 알고리즘 CSV에 레벨이 비어 있습니다: %d" % level)
			return null
		definition.weights_by_level.append(PackedFloat32Array([1.0, 1.0, 1.0, 1.0]))
		definition.restoration_bonus_by_level.append(int(levels[level].bonus))
		definition.cost_by_level.append(levels[level].cost)
	if not definition.is_valid_definition():
		push_warning("유효하지 않은 분석 알고리즘 CSV를 무시합니다: %s" % csv_path)
		return null
	return definition

static func _read_rows(csv_path: String) -> Array[Dictionary]:
	return CsvReader.read_rows(csv_path)

static func _parse_color_energy_cost(row: Dictionary) -> Dictionary:
	var amounts := {}
	for color_id in FadedMemoryData.COLOR_ENERGY_IDS:
		amounts[color_id] = max(0, _to_int(row.get("cost_%s" % color_id, "0")))
	return amounts

static func _to_int(value: Variant) -> int:
	return String(value).to_int()

static func _to_float(value: Variant) -> float:
	return String(value).to_float()
