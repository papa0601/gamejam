class_name LumiSystem
extends Node

## 루미 두 알고리즘의 레벨·비용·효과를 함께 소유합니다.
signal lumi_changed
signal algorithm_purchased(algorithm_id: StringName, new_level: int)

const OBSERVATION := &"observation_algorithm"
const ANALYSIS := &"analysis_algorithm"

@export_file("*.csv") var observation_csv_path := "res://03 data/tables/lumi_observation.csv"
@export_file("*.csv") var analysis_csv_path := "res://03 data/tables/lumi_analysis.csv"

var observation_definition: LumiObservationDefinition
var analysis_definition: LumiObservationDefinition
var levels := {OBSERVATION: 0, ANALYSIS: 0}
var player_state: PlayerState
var progression_system: ProgressionSystem

func initialize(state: PlayerState) -> void:
	player_state = state
	observation_definition = CsvGameDataLoader.load_lumi_observation(observation_csv_path)
	analysis_definition = CsvGameDataLoader.load_lumi_analysis(analysis_csv_path)

func bind_progression(system: ProgressionSystem) -> void:
	progression_system = system
	system.progression_changed.connect(func() -> void: lumi_changed.emit())

func get_level(algorithm_id: StringName) -> int:
	return int(levels.get(algorithm_id, 0))

func export_state() -> Dictionary:
	return {"levels": levels.duplicate()}

func import_state(state: Dictionary) -> void:
	var saved_levels: Dictionary = state.get("levels", {})
	for algorithm_id in [OBSERVATION, ANALYSIS]:
		levels[algorithm_id] = clampi(int(saved_levels.get(algorithm_id, 0)), 0, get_max_level(algorithm_id))
	lumi_changed.emit()

func get_max_level(algorithm_id: StringName) -> int:
	var definition := _get_definition(algorithm_id)
	return maxi(0, definition.weights_by_level.size() - 1) if definition != null else 0

func get_purchase_max_level(algorithm_id: StringName) -> int:
	return mini(get_max_level(algorithm_id), progression_system.get_lumi_cap()) if progression_system != null else get_max_level(algorithm_id)

func get_next_cost(algorithm_id: StringName) -> Dictionary:
	var definition := _get_definition(algorithm_id)
	if definition == null:
		return {}
	return definition.get_cost(get_level(algorithm_id) + 1)

func can_purchase(algorithm_id: StringName) -> bool:
	if player_state == null or get_level(algorithm_id) >= get_purchase_max_level(algorithm_id):
		return false
	if progression_system != null and not progression_system.is_feature_unlocked(&"lumi", algorithm_id):
		return false
	return player_state.has_color_energy(get_next_cost(algorithm_id))

func get_purchase_block_reason(algorithm_id: StringName) -> String:
	if progression_system != null and not progression_system.is_feature_unlocked(&"lumi", algorithm_id):
		return progression_system.get_lock_reason(&"lumi", algorithm_id)
	if get_level(algorithm_id) >= get_purchase_max_level(algorithm_id):
		return "다음 색 기억 복원 필요" if get_level(algorithm_id) < get_max_level(algorithm_id) else "최대 레벨"
	return "색채 에너지 부족" if not can_purchase(algorithm_id) else ""

func try_purchase(algorithm_id: StringName) -> bool:
	if not can_purchase(algorithm_id):
		return false
	if not player_state.try_spend_color_energy(get_next_cost(algorithm_id)):
		return false
	levels[algorithm_id] = get_level(algorithm_id) + 1
	algorithm_purchased.emit(algorithm_id, get_level(algorithm_id))
	lumi_changed.emit()
	return true

func get_observation_weights() -> PackedFloat32Array:
	return observation_definition.get_weights(get_level(OBSERVATION)) if observation_definition != null else PackedFloat32Array([1.0, 1.0, 1.0, 1.0])

func get_grade_index() -> int:
	return get_grade_index_from_roll(randf())

func get_grade_index_from_roll(roll: float) -> int:
	return _weighted_index(get_observation_weights(), roll)

func get_analysis_bonus() -> int:
	return analysis_definition.get_restoration_bonus(get_level(ANALYSIS)) if analysis_definition != null else 0

func get_restoration_gain() -> int:
	return randi_range(10, 50) + get_analysis_bonus()

func get_restoration_gain_from_roll(roll: float) -> int:
	return 10 + roundi(clampf(roll, 0.0, 0.999999) * 41.0) + get_analysis_bonus()

func get_effect_text(algorithm_id: StringName, level: int = -1) -> String:
	var effective_level := get_level(algorithm_id) if level < 0 else level
	if algorithm_id == OBSERVATION:
		var weights := observation_definition.get_weights(effective_level) if observation_definition != null else PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
		return "등급 %.0f / %.0f / %.0f / %.0f" % [weights[0], weights[1], weights[2], weights[3]]
	return "복원도 +%d" % (analysis_definition.get_restoration_bonus(effective_level) if analysis_definition != null else 0)

func get_algorithm_display_name(algorithm_id: StringName) -> String:
	return "관측 알고리즘" if algorithm_id == OBSERVATION else "분석 알고리즘"

func _weighted_index(weights: PackedFloat32Array, roll: float) -> int:
	var total := 0.0
	for weight in weights:
		total += weight
	var cursor := clampf(roll, 0.0, 0.999999) * total
	for index in weights.size():
		cursor -= weights[index]
		if cursor < 0.0:
			return index
	return weights.size() - 1

func _get_definition(algorithm_id: StringName) -> LumiObservationDefinition:
	return observation_definition if algorithm_id == OBSERVATION else analysis_definition if algorithm_id == ANALYSIS else null
