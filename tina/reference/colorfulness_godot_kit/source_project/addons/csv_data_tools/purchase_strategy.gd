@tool
extends "res://addons/csv_data_tools/csv_validation_strategy.gd"

func validate_rows(rows: Array[Dictionary]) -> PackedStringArray:
	var errors: PackedStringArray = []
	var keys := {}
	for row in rows:
		keys[String(row.get(key_column, ""))] = true
	for index in rows.size():
		var row := rows[index]
		if not ["ether", "star_essence"].has(String(row.get("currency", ""))):
			errors.append("%d행: 지원하지 않는 재화" % (index + 2))
		for column in ["base_cost", "cost_growth", "base_effect", "effect_growth", "max_level"]:
			var value := String(row.get(column, ""))
			if (column == "max_level" and (not value.is_valid_int() or value.to_int() <= 0)) or (column != "max_level" and (not value.is_valid_float() or value.to_float() <= 0.0)):
				errors.append("%d행: %s는 양수여야 합니다" % [index + 2, column])
		var prerequisite := String(row.get("prerequisite_id", ""))
		if not prerequisite.is_empty() and (not keys.has(prerequisite) or prerequisite == String(row.get(key_column, ""))):
			errors.append("%d행: 유효하지 않은 선행 항목 %s" % [index + 2, prerequisite])
		if row.has("production_base"):
			var production := String(row["production_base"])
			if not production.is_valid_float() or production.to_float() < 0.0:
				errors.append("%d행: production_base는 0 이상이어야 합니다" % (index + 2))
	return errors
