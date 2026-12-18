@tool
extends EditorPlugin

const CSV_READER := preload("res://01 script/Data/csv_reader.gd")
const PURCHASE_STRATEGY := preload("res://addons/csv_data_tools/purchase_strategy.gd")
const LEVEL_STRATEGY := preload("res://addons/csv_data_tools/level_strategy.gd")
const DIALOGUE_STRATEGY := preload("res://addons/csv_data_tools/dialogue_strategy.gd")
const TABLES := {
	"dialogue.csv": ["line_id", "dialogue_id", "order", "speaker_id", "text"],
	"spaceship_upgrades.csv": ["upgrade_id", "display_name", "currency", "base_cost", "cost_growth", "base_effect", "effect_growth", "production_base", "max_level", "effect_target", "prerequisite_id"],
	"spaceship_parts.csv": ["part_id", "display_name", "currency", "base_cost", "cost_growth", "base_effect", "effect_growth", "max_level", "effect_target", "prerequisite_id"],
	"lumi_observation.csv": ["level", "weight_grade_1", "weight_grade_2", "weight_grade_3", "weight_grade_4", "cost_blue", "cost_red", "cost_yellow", "cost_green", "cost_orange", "cost_purple"],
	"lumi_analysis.csv": ["level", "restoration_bonus", "cost_blue", "cost_red", "cost_yellow", "cost_green", "cost_orange", "cost_purple"],
	"progression_unlocks.csv": ["target_kind", "target_id", "planet_id", "memory_id", "max_level", "quest_id"],
	"tutorial_quests.csv": ["quest_id", "step", "objective_kind", "target_id", "reward_kind", "reward_amount", "dialogue_id", "objective_text"],
}

var panel: VBoxContainer
var report: TextEdit

func _enter_tree() -> void:
	panel = VBoxContainer.new()
	panel.name = "CSV 데이터 검증"
	var button := Button.new()
	button.text = "CSV 표 검증"
	button.pressed.connect(_validate_all)
	panel.add_child(button)
	report = TextEdit.new()
	report.editable = false
	report.custom_minimum_size = Vector2(440, 180)
	panel.add_child(report)
	add_control_to_bottom_panel(panel, "CSV 데이터")

func _exit_tree() -> void:
	remove_control_from_bottom_panel(panel)
	panel.queue_free()

## 표 이름으로 검증 전략을 선택하며, 새 표는 TABLES와 전략만 추가합니다.
func _validate_all() -> void:
	var messages: PackedStringArray = []
	for filename in TABLES:
		var path := "res://03 data/tables/%s" % filename
		var document := CSV_READER.read_document(path)
		var errors: PackedStringArray = document["errors"]
		if errors.is_empty():
			var strategy = PURCHASE_STRATEGY.new() if filename.begins_with("spaceship_") else LEVEL_STRATEGY.new()
			if filename == "dialogue.csv":
				strategy = DIALOGUE_STRATEGY.new()
			if filename == "progression_unlocks.csv" or filename == "tutorial_quests.csv":
				var planets: Array[CsvPlanetData] = preload("res://03 data/planets/catalog.tres").planets
				var catalog := ProgressionCatalog.new()
				catalog.load_data(planets, CsvGameDataLoader.load_spaceship_upgrades("res://03 data/tables/spaceship_upgrades.csv"), CsvGameDataLoader.load_spaceship_parts("res://03 data/tables/spaceship_parts.csv"))
				errors.append_array(catalog.errors)
				messages.append("%s: %s" % [filename, "정상" if errors.is_empty() else "오류 %d개" % errors.size()])
				for error in errors:
					messages.append("  %s" % error)
				continue
			var key := String(TABLES[filename][0])
			strategy.configure(PackedStringArray(TABLES[filename]), key)
			errors = strategy.validate(document["headers"], document["rows"])
		messages.append("%s: %s" % [filename, "정상" if errors.is_empty() else "오류 %d개" % errors.size()])
		for error in errors:
			messages.append("  %s" % error)
	report.text = "\n".join(messages)
