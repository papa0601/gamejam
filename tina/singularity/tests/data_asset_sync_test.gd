extends "res://tests/support/test_case.gd"

## Godot 사본(res://assets/imported/papa0601/)이 에셋 원본 사본(tina/assets/imported/papa0601/sheet/)과 바이트가 같은지,
## 우주인 사본(res://assets/imported/character_astronaut/)이 원본(tina/assets/character_astronaut/sheet/)과 바이트가 같은지,
## 그리고 시트 이미지 크기가 sprite_sheets.csv의 격자와 맞는지. 원본 폴더가 없으면(내보낸 빌드 등) 그 부분만 건너뛴다.

const GODOT_DIR := "res://assets/imported/papa0601"
const ASTRONAUT_DIR := "res://assets/imported/character_astronaut"
const ASTRONAUT_FILES := ["idle_breath_sheet.png", "idle_charge_sheet.png", "idle_jump_sheet.png", "idle_land_sheet.png", "idle_walk_sheet.png"]
## 렌더(astronaut_layers.gd)가 읽는 마스크 색인과 하위 폴더. 원본 tina/assets/character_astronaut/의 같은 상대 경로와 바이트 비교한다.
const ASTRONAUT_MASK_INDEX := "frame_masks.json"
const ASTRONAUT_SUBDIRS := ["masks", "layers/body", "layers/visor"]
const ASTRONAUT_MASK_COUNT := 42
## 팀 제작 그림 사본: res:// 경로 → 원본(tina/ 기준 상대 경로). 바이트 비교.
const TEAM_COPIES := {
	"res://assets/imported/shelter/shelter_sheet.png": "assets/shelter/sheet/shelter_sheet.png",
	"res://assets/imported/shelter/shelter.json": "assets/shelter/shelter.json",
	"res://assets/imported/penrose_light_debris/penrose_light_debris_sheet.png": "assets/penrose_light_debris/sheet/penrose_light_debris_sheet.png",
	"res://assets/imported/penrose_light_debris/penrose_light_debris.json": "assets/penrose_light_debris/penrose_light_debris.json",
	"res://assets/imported/papa0601/platform_mapping.json": "assets/imported/papa0601/platform_mapping.json",
} ## 대기 12 + 이동 16 + 점프 8 + 전용 차징 3 + 전용 착지 3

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
	check_eq(astronaut_files, ASTRONAUT_FILES, "우주인 사본 = 대기·이동·점프·전용 차징·전용 착지 시트 5개")
	if DirAccess.dir_exists_absolute(astronaut_source):
		for file in astronaut_files:
			check_eq(FileAccess.get_sha256(ASTRONAUT_DIR.path_join(file)), FileAccess.get_sha256(astronaut_source.path_join(file)), "SHA-256 우주인 %s" % file)
	# 마스크 색인·마스크·몸/바이저 레이어 (원본 폴더 루트 기준 같은 상대 경로)
	var astronaut_root := astronaut_source.get_base_dir()
	var layer_files: Array[String] = []
	for sub in ASTRONAUT_SUBDIRS:
		layer_files.append_array(_png_tree(ASTRONAUT_DIR.path_join(sub), sub))
	check_eq(layer_files.filter(func(f: String) -> bool: return f.begins_with("masks/")).size(), ASTRONAUT_MASK_COUNT, "마스크 42장")
	check_eq(layer_files.filter(func(f: String) -> bool: return f.begins_with("layers/body/")).size(), ASTRONAUT_MASK_COUNT, "몸 레이어 42장")
	check_eq(layer_files.filter(func(f: String) -> bool: return f.begins_with("layers/visor/")).size(), ASTRONAUT_MASK_COUNT, "바이저 레이어 42장")
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(ASTRONAUT_DIR.path_join(ASTRONAUT_MASK_INDEX)))
	check(index is Dictionary and index.size() == ASTRONAUT_MASK_COUNT, "frame_masks.json 42키")
	if index is Dictionary:
		for key in index:
			check(FileAccess.file_exists(ASTRONAUT_DIR.path_join(index[key])), "마스크 색인 경로 존재 %s" % key)
	if DirAccess.dir_exists_absolute(astronaut_root.path_join("masks")):
		check_eq(_png_tree(astronaut_root.path_join("masks"), "masks").size() + _png_tree(astronaut_root.path_join("layers/body"), "layers/body").size() + _png_tree(astronaut_root.path_join("layers/visor"), "layers/visor").size(), layer_files.size(), "원본과 마스크·레이어 파일 수 일치")
		check_eq(FileAccess.get_sha256(ASTRONAUT_DIR.path_join(ASTRONAUT_MASK_INDEX)), FileAccess.get_sha256(astronaut_root.path_join(ASTRONAUT_MASK_INDEX)), "SHA-256 frame_masks.json")
		var mismatched := layer_files.filter(func(f: String) -> bool: return FileAccess.get_sha256(ASTRONAUT_DIR.path_join(f)) != FileAccess.get_sha256(astronaut_root.path_join(f)))
		check_eq(mismatched.size(), 0, "SHA-256 마스크·레이어 %d장 일치 (불일치 %s)" % [layer_files.size(), mismatched])
	var tina_root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	for copy in TEAM_COPIES:
		check(FileAccess.file_exists(copy), "사본 존재 %s" % copy)
		var original: String = tina_root.path_join(TEAM_COPIES[copy])
		if FileAccess.file_exists(original):
			check_eq(FileAccess.get_sha256(copy), FileAccess.get_sha256(original), "SHA-256 %s" % copy.get_file())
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
	imported_paths.append_array(layer_files.map(func(f: String) -> String: return ASTRONAUT_DIR.path_join(f)))
	imported_paths.append_array(TEAM_COPIES.keys().filter(func(f: String) -> bool: return f.ends_with(".png")))
	for file in imported_paths:
		var import_text := FileAccess.get_file_as_string(file + ".import")
		check(import_text.contains("mipmaps/generate=false"), "import 밉맵 끔 %s" % file)
		check(import_text.contains("compress/mode=0"), "import 무손실 %s" % file)

## dir 아래 PNG를 재귀로 모아 prefix 기준 상대 경로로 돌려준다(이름순).
func _png_tree(dir: String, prefix: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".png"):
			out.append(prefix.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_png_tree(dir.path_join(sub), prefix.path_join(sub)))
	out.sort()
	return out
