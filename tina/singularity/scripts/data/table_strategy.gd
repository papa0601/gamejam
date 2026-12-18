class_name TableStrategy
extends "res://scripts/data/csv_validation_strategy.gd"

## 키트 csv_validation_strategy(필수 열·고유 키)에 범위·열거·숫자 검사를 더한 표 정의.
## 표마다 하나씩 만든다: TableStrategy.new("mass_balance", headers, "mass_class")

var table_name := ""
var numeric_ranges := {} ## 열 이름 → Vector2(min, max), 양끝 포함
var integer_columns := PackedStringArray()
var enum_values := {} ## 열 이름 → PackedStringArray
var non_empty_columns := PackedStringArray()

func _init(name := "", headers := PackedStringArray(), key := "") -> void:
	table_name = name
	configure(headers, key)

func with_range(column: String, min_value: float, max_value: float) -> TableStrategy:
	numeric_ranges[column] = Vector2(min_value, max_value)
	return self

func with_integer(column: String) -> TableStrategy:
	integer_columns.append(column)
	return self

func with_enum(column: String, values: PackedStringArray) -> TableStrategy:
	enum_values[column] = values
	return self

func with_non_empty(columns: PackedStringArray) -> TableStrategy:
	non_empty_columns.append_array(columns)
	return self

## 오류 문장 앞에 표 이름을 붙인다.
func validate_table(headers: PackedStringArray, rows: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	for error in validate(headers, rows):
		errors.append("%s: %s" % [table_name, error])
	return errors

func validate_rows(rows: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	for index in rows.size():
		var row: Dictionary = rows[index]
		var line := index + 2
		for column in non_empty_columns:
			if String(row.get(column, "")).is_empty():
				errors.append("%d행: %s 값이 비어 있습니다" % [line, column])
		for column in numeric_ranges:
			var text := String(row.get(column, ""))
			if not text.is_valid_float():
				errors.append("%d행: %s 숫자가 아닙니다: '%s'" % [line, column, text])
				continue
			var value := text.to_float()
			var limits: Vector2 = numeric_ranges[column]
			if value < limits.x or value > limits.y:
				errors.append("%d행: %s=%s 범위 [%s, %s] 밖" % [line, column, text, limits.x, limits.y])
		for column in integer_columns:
			var text := String(row.get(column, ""))
			if not text.is_valid_int():
				errors.append("%d행: %s 정수가 아닙니다: '%s'" % [line, column, text])
		for column in enum_values:
			var text := String(row.get(column, ""))
			var allowed: PackedStringArray = enum_values[column]
			if not allowed.has(text):
				errors.append("%d행: %s='%s'는 허용 값 %s가 아닙니다" % [line, column, text, allowed])
	return errors
