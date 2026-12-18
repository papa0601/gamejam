@tool
extends "res://addons/csv_data_tools/csv_validation_strategy.gd"

func validate_rows(rows: Array[Dictionary]) -> PackedStringArray:
	var errors: PackedStringArray = []
	var levels := {}
	for index in rows.size():
		var row := rows[index]
		var value := String(row.get("level", ""))
		if not value.is_valid_int() or value.to_int() < 0:
			errors.append("%d행: level은 0 이상의 정수여야 합니다" % (index + 2))
		else:
			levels[value.to_int()] = true
		var weight_sum := 0.0
		for column in row:
			var name := String(column)
			if name.begins_with("cost_") or name.begins_with("weight_grade_") or name == "restoration_bonus":
				var amount := String(row[column])
				var is_valid := amount.is_valid_float() and amount.to_float() >= 0.0 if name.begins_with("weight_grade_") else amount.is_valid_int() and amount.to_int() >= 0
				if not is_valid:
					errors.append("%d행: %s는 0 이상의 수여야 합니다" % [index + 2, name])
				elif name.begins_with("weight_grade_"):
					weight_sum += amount.to_float()
		if row.has("weight_grade_1") and weight_sum <= 0.0:
			errors.append("%d행: 탐사 등급 가중치 합이 0입니다" % (index + 2))
	for level in rows.size():
		if not levels.has(level):
			errors.append("누락된 level: %d" % level)
	return errors
