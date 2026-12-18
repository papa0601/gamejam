class_name CsvReader
extends RefCounted

## 헤더가 있는 CSV를 읽고 구조 오류를 함께 돌려줍니다. 런타임과 에디터가 같은 파서를 씁니다.
static func read_document(path: String) -> Dictionary:
	var rows: Array[Dictionary] = []
	var errors: PackedStringArray = []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		errors.append("파일을 열 수 없습니다: %s" % path)
		return {"rows": rows, "headers": PackedStringArray(), "errors": errors}
	var headers := file.get_csv_line()
	if headers.is_empty() or (headers.size() == 1 and headers[0].strip_edges().is_empty()):
		errors.append("헤더가 비어 있습니다: %s" % path)
		return {"rows": rows, "headers": headers, "errors": errors}
	var seen := {}
	for index in headers.size():
		headers[index] = headers[index].strip_edges()
		if headers[index].is_empty() or seen.has(headers[index]):
			errors.append("비어 있거나 중복된 헤더: %s" % headers[index])
		seen[headers[index]] = true
	var row_number := 1
	while file.get_position() < file.get_length():
		row_number += 1
		var values := file.get_csv_line()
		var has_value := false
		for value in values:
			if not value.strip_edges().is_empty():
				has_value = true
				break
		if not has_value:
			continue
		if values.size() != headers.size():
			errors.append("%d행: 열 수가 %d개이며 헤더는 %d개입니다" % [row_number, values.size(), headers.size()])
			continue
		var row := {}
		for index in headers.size():
			row[headers[index]] = values[index].strip_edges()
		rows.append(row)
	return {"rows": rows, "headers": headers, "errors": errors}

static func read_rows(path: String) -> Array[Dictionary]:
	var document := read_document(path)
	for error in document["errors"]:
		push_warning("CSV %s: %s" % [path, error])
	var rows: Array[Dictionary] = document["rows"]
	return rows
