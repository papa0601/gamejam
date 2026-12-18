extends SceneTree

func _initialize() -> void:
	var config: DialogueConfig = load("res://03 data/config/dialogue.tres")
	var catalog := DialogueCatalog.new()
	catalog.load_config(config)
	assert(catalog.errors.is_empty(), str(catalog.errors))
	assert(catalog.dialogues[&"detector_intro"].size() == 2)
	assert(catalog.dialogues[&"essence_facility_intro"].size() == 2)
	var auto_dialogues := [&"lumi_auto_default", &"lumi_auto_observation", &"lumi_auto_memory", &"lumi_auto_route"]
	assert(auto_dialogues.has(catalog.find_lumi_auto_dialogue(&"default")))
	assert(auto_dialogues.has(catalog.find_lumi_auto_dialogue(&"future_progress")))
	var file := FileAccess.open("user://dialogue_fixture.csv", FileAccess.WRITE)
	file.store_csv_line(PackedStringArray(DialogueCatalog.HEADERS))
	file.store_csv_line(PackedStringArray(["test", "quoted", "0", "lumi", "쉼표, 그리고 \"따옴표\"\n에테르·응집도·복원 완료"]))
	file.close()
	var document := CsvReader.read_document("user://dialogue_fixture.csv")
	assert(document.errors.is_empty())
	assert(document.rows.size() == 1)
	assert(document.rows[0].text == "쉼표, 그리고 \"따옴표\"\n에테르·응집도·복원 완료")
	assert(DialogueCatalog.validate_rows(document.headers, document.rows, catalog.speakers).is_empty())
	var rows: Array = document.rows.duplicate(true)
	rows.append(rows[0].duplicate())
	assert(DialogueCatalog.validate_rows(document.headers, rows, catalog.speakers).size() == 2)
	rows = document.rows.duplicate(true)
	rows[0].speaker_id = "unknown"
	assert(not DialogueCatalog.validate_rows(document.headers, rows, catalog.speakers).is_empty())
	rows[0].text = ""
	rows[0].order = "1.5"
	assert(DialogueCatalog.validate_rows(document.headers, rows, catalog.speakers).size() == 2)
	assert(not DialogueCatalog.validate_rows(PackedStringArray(["line_id"]), [], catalog.speakers).is_empty())
	var broken: DialogueConfig = config.duplicate(true)
	broken.speakers = []
	for speaker in config.speakers:
		broken.speakers.append(speaker.duplicate())
	broken.speakers[0].default_dialogue = &"missing"
	catalog.load_config(broken)
	assert(not catalog.errors.is_empty() and catalog.dialogues.is_empty())
	var strategy = load("res://addons/csv_data_tools/dialogue_strategy.gd").new()
	strategy.configure(PackedStringArray(DialogueCatalog.HEADERS), "line_id")
	document = CsvReader.read_document(config.csv_path)
	assert(strategy.validate(document.headers, document.rows).is_empty())
	print("Dialogue CSV: common parser, quotes, multiline Korean, keys, references, editor strategy PASS")
	quit()
