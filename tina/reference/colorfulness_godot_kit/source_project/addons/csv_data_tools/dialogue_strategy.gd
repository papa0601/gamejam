@tool
extends "res://addons/csv_data_tools/csv_validation_strategy.gd"

func validate_rows(rows: Array[Dictionary]) -> PackedStringArray:
	var catalog := DialogueCatalog.new()
	var config: DialogueConfig = load("res://03 data/config/dialogue.tres")
	catalog.load_config(config)
	var errors := DialogueCatalog.validate_rows(required_headers, rows, catalog.speakers)
	for error in catalog.errors:
		if not errors.has(error):
			errors.append(error)
	return errors
