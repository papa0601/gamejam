@tool
extends RefCounted

var required_headers: PackedStringArray
var key_column: String

func configure(headers: PackedStringArray, key: String) -> void:
	required_headers = headers
	key_column = key

## 공통 헤더·고유 키 검증 뒤 도메인별 규칙을 적용하는 템플릿 메서드입니다.
func validate(headers: PackedStringArray, rows: Array[Dictionary]) -> PackedStringArray:
	var errors: PackedStringArray = []
	for required in required_headers:
		if not headers.has(required):
			errors.append("필수 열 누락: %s" % required)
	if not errors.is_empty():
		return errors
	var seen := {}
	for index in rows.size():
		var key := String(rows[index].get(key_column, ""))
		if key.is_empty() or seen.has(key):
			errors.append("%d행: 비어 있거나 중복된 %s: %s" % [index + 2, key_column, key])
		seen[key] = true
	errors.append_array(validate_rows(rows))
	return errors

func validate_rows(_rows: Array[Dictionary]) -> PackedStringArray:
	return PackedStringArray()
