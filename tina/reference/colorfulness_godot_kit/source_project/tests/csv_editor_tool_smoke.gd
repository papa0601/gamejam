extends SceneTree

const PURCHASE := preload("res://addons/csv_data_tools/purchase_strategy.gd")
const LEVEL := preload("res://addons/csv_data_tools/level_strategy.gd")

func _init() -> void:
	var purchase := PURCHASE.new()
	purchase.configure(PackedStringArray(["upgrade_id", "base_cost", "cost_growth", "base_effect", "effect_growth", "max_level", "prerequisite_id"]), "upgrade_id")
	var upgrades := CsvReader.read_document("res://03 data/tables/spaceship_upgrades.csv")
	assert(upgrades["errors"].is_empty())
	assert(purchase.validate(upgrades["headers"], upgrades["rows"]).is_empty())
	var bad_purchase: Array[Dictionary] = [{"upgrade_id": "a", "currency": "ether", "base_cost": "-1", "cost_growth": "1", "base_effect": "1", "effect_growth": "1", "max_level": "1", "prerequisite_id": "missing"}]
	assert(purchase.validate(upgrades["headers"], bad_purchase).size() == 2)

	var level := LEVEL.new()
	level.configure(PackedStringArray(["level", "restoration_bonus"]), "level")
	var analysis := CsvReader.read_document("res://03 data/tables/lumi_analysis.csv")
	assert(analysis["errors"].is_empty())
	assert(level.validate(analysis["headers"], analysis["rows"]).is_empty())
	var bad_levels: Array[Dictionary] = [{"level": "0", "restoration_bonus": "0"}, {"level": "2", "restoration_bonus": "1"}]
	assert(level.validate(analysis["headers"], bad_levels).size() == 1)
	quit()
