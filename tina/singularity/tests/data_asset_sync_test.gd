extends "res://tests/support/test_case.gd"

## Godot 사본(res://assets/imported/papa0601/)이 에셋 원본 사본(tina/assets/imported/papa0601/sheet/)과 바이트가 같은지,
## 우주인 사본(res://assets/imported/character_astronaut/)이 원본(tina/assets/character_astronaut/sheet/)과 바이트가 같은지,
## 그리고 시트 이미지 크기가 sprite_sheets.csv의 격자와 맞는지. 원본 폴더가 없으면(내보낸 빌드 등) 그 부분만 건너뛴다.

const GODOT_DIR := "res://assets/imported/papa0601"
const ASTRONAUT_DIR := "res://assets/imported/character_astronaut"
const ASTRONAUT_FILES := ["idle_breath_sheet.png", "idle_jump_sheet.png", "idle_walk_sheet.png"]

func run() -> void:
	var source_dir := ProjectSettings.globalize_path("res://").path_join("../assets/imported/papa0601/sheet").simplify_path()
	var godot_files := Array(DirAccess.get_files_at(GODOT_DIR)).filter(func(f: String) -> bool: return f.ends_with(".png"))
	check(godot_files.size() == 12, "Godot 사본 PNG 12개 (실제 %d)" % godot_files.size())
	check(not godot_files.any(func(f: String) -> bool: return f.begins_with("researcher_") or f.begins_with("grapple_")), "연구원·그래플 그림 없음")
	if DirAccess.dir_exists_absolute(source_dir):
		var source_files := Array(DirAccess.get_files_at(source_dir)).filter(func(f: String) -> bool: return f.ends_with(".png"))
		source_files.sort()
		godot_files.sort()
		check(source_files == godot_files, "파일 목록 일치")
		for file in godot_files:
			check_eq(FileAccess.get_sha256(GODOT_DIR.path_join(file)), FileAccess.get_sha256(source_dir.path_join(file)), "SHA-256 %s" % file)
	var astronaut_source := ProjectSettings.globalize_path("res://").path_join("../assets/character_astronaut/sheet").simplify_path()
	var astronaut_files := Array(DirAccess.get_files_at(ASTRONAUT_DIR)).filter(func(f: String) -> bool: return f.ends_with(".png"))
	astronaut_files.sort()
	check_eq(astronaut_files, ASTRONAUT_FILES, "우주인 사본 = 대기·이동·점프 시트 3개")
	if DirAccess.dir_exists_absolute(astronaut_source):
		for file in astronaut_files:
			check_eq(FileAccess.get_sha256(ASTRONAUT_DIR.path_join(file)), FileAccess.get_sha256(astronaut_source.path_join(file)), "SHA-256 우주인 %s" % file)
	var data := GameDataLoader.load_from("res://data")
	for sheet_id in data.sprite_sheets:
		var sheet: Dictionary = data.sprite_sheets[sheet_id]
		var image := Image.load_from_file(ProjectSettings.globalize_path(String(sheet.path)))
		check(image != null, "이미지 읽기 %s" % sheet_id)
		if image == null:
			continue
		check_eq(Vector2i(image.get_width(), image.get_height()), Vector2i(int(sheet.frame_width) * int(sheet.columns), int(sheet.frame_height) * int(sheet.rows)), "시트 크기 = 프레임×격자 %s" % sheet_id)
		var texture := load(String(sheet.path)) as Texture2D
		check(texture != null, "텍스처 로드 %s" % sheet_id)
	var imported_paths := godot_files.map(func(f: String) -> String: return GODOT_DIR.path_join(f))
	imported_paths.append_array(astronaut_files.map(func(f: String) -> String: return ASTRONAUT_DIR.path_join(f)))
	for file in imported_paths:
		var import_text := FileAccess.get_file_as_string(file + ".import")
		check(import_text.contains("mipmaps/generate=false"), "import 밉맵 끔 %s" % file)
		check(import_text.contains("compress/mode=0"), "import 무손실 %s" % file)
