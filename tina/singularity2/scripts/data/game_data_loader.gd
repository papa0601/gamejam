class_name GameDataLoader
extends RefCounted

## data/ 폴더를 읽어 GameDataSet을 만들고 DataValidator로 검사한다.
## 테스트는 다른 폴더(예: res://tests/fixtures/...)를 넘겨 같은 경로로 검사한다.

const NUMERIC_COLUMNS := {
	"mass_balance": ["platform_mass", "min_jump_efficiency", "beam_range_multiplier", "platform_reaction", "player_reaction"],
	"endings": ["r_offset", "theta_deg", "trigger_radius"],
	"tutorial_course": ["r", "theta_deg"],
	"logs": ["r", "theta_deg", "pickup_radius"],
	"sprite_sheets": ["frame_width", "frame_height", "columns", "rows", "frame_count", "origin_x", "origin_y"],
	"sprite_animations": ["fps"],
}

static func load_from(base_dir := "res://data", check_files := true) -> GameDataSet:
	var data := GameDataSet.new()
	data.gravity = _load_resource(base_dir.path_join("gravity_config.tres"), data.errors) as GravityConfig
	data.jump = _load_resource(base_dir.path_join("jump_config.tres"), data.errors) as JumpConfig
	data.beam = _load_resource(base_dir.path_join("settings.tres"), data.errors) as BeamSettings
	data.penrose = _load_resource(base_dir.path_join("penrose_tuning.tres"), data.errors) as TinaPenroseTuning
	data.camera = _load_resource(base_dir.path_join("camera_config.tres"), data.errors) as CameraConfig
	data.ecology = _load_resource(base_dir.path_join("ecology_config.tres"), data.errors) as EcologyConfig
	data.physics = _load_resource(base_dir.path_join("physics_tuning.tres"), data.errors) as PhysicsTuning
	data.audio = _load_resource(base_dir.path_join("audio_config.tres"), data.errors) as AudioConfig
	data.tutorial = _load_resource(base_dir.path_join("tutorial_tuning.tres"), data.errors) as TutorialTuning
	for config in [data.gravity, data.jump, data.beam, data.penrose, data.camera, data.ecology, data.physics, data.audio, data.tutorial]:
		if config != null:
			data.errors.append_array(config.validate())

	var mass_rows := _read_table(base_dir.path_join("mass_balance.csv"), DataValidator.mass_balance_strategy(), data.errors)
	var ending_rows := _read_table(base_dir.path_join("endings.csv"), DataValidator.endings_strategy(), data.errors)
	var log_rows := _read_table(base_dir.path_join("communication_logs.csv"), DataValidator.logs_strategy(), data.errors)
	var sheet_rows := _read_table(base_dir.path_join("sprite_sheets.csv"), DataValidator.sprite_sheets_strategy(), data.errors)
	var anim_rows := _read_table(base_dir.path_join("sprite_animations.csv"), DataValidator.sprite_animations_strategy(), data.errors)
	var credit_rows := _read_table(base_dir.path_join("credits.csv"), DataValidator.credits_strategy(), data.errors)
	var audio_state_rows := _read_table(base_dir.path_join("audio_dsp_states.csv"), DataValidator.audio_states_strategy(), data.errors)
	var course_rows := _read_table(base_dir.path_join("tutorial_course.csv"), DataValidator.tutorial_course_strategy(), data.errors)
	data.errors.append_array(DataValidator.check_audio_states(audio_state_rows))

	data.errors.append_array(DataValidator.check_recoil_sums(mass_rows))
	data.errors.append_array(DataValidator.check_endings_complete(ending_rows))
	data.errors.append_array(DataValidator.check_sprites(sheet_rows, anim_rows, check_files))
	data.errors.append_array(DataValidator.check_credits(credit_rows, sheet_rows))
	if data.gravity != null:
		data.errors.append_array(DataValidator.check_logs_against_gravity(log_rows, data.gravity))
		data.errors.append_array(DataValidator.check_endings_against_gravity(ending_rows, data.gravity))

	var defs := _load_platforms(base_dir.path_join("platforms"), data.errors)
	data.errors.append_array(DataValidator.check_platforms(defs, mass_rows, sheet_rows))
	data.errors.append_array(DataValidator.check_platform_art(defs, anim_rows))
	var defs_by_id := {}
	for def in defs:
		defs_by_id[def.type_id] = true
	data.errors.append_array(DataValidator.check_tutorial_course(course_rows, defs_by_id, data.gravity))

	for row in _typed(mass_rows, "mass_balance"):
		data.mass_classes[StringName(row.mass_class)] = row
	data.endings = _typed(ending_rows, "endings")
	# 엔딩 중심 반경은 R_TARGET 기준 상대값으로 둔다(GDD §9-1). 소비자는 계산된 row.r을 쓴다.
	var r_target := data.gravity.r_target if data.gravity != null else 0.0
	for row in data.endings:
		row.r = r_target + float(row.r_offset)
	for row in audio_state_rows:
		var state := {}
		for column in DataValidator.AUDIO_STATE_COLUMNS:
			var text := String(row.get(column, ""))
			if not text.is_empty():
				state[column] = text.to_float()
		data.audio_states[StringName(row.state_id)] = state
	data.tutorial_course = _typed(course_rows, "tutorial_course")
	data.logs = _typed(log_rows, "logs")
	data.logs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.sequence) < int(b.sequence))
	for row in _typed(sheet_rows, "sprite_sheets"):
		data.sprite_sheets[StringName(row.sheet_id)] = row
	for row in _typed(anim_rows, "sprite_animations"):
		row.loop = row.loop == "true"
		var frames := PackedInt32Array()
		for part in String(row.frames).split(";"):
			frames.append(part.to_int())
		row.frames = frames
		data.sprite_animations[StringName(row.anim_id)] = row
	data.credits = credit_rows
	for def in defs:
		data.platform_types[def.type_id] = def
	return data

static func _load_resource(path: String, errors: PackedStringArray) -> Resource:
	if not ResourceLoader.exists(path):
		errors.append("리소스 없음: %s" % path)
		return null
	var resource := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REUSE)
	if resource == null:
		errors.append("리소스를 읽을 수 없음: %s" % path)
	return resource

static func _read_table(path: String, strategy: TableStrategy, errors: PackedStringArray) -> Array[Dictionary]:
	var document := CsvReader.read_document(path)
	for error in document.errors:
		errors.append("%s: %s" % [path.get_file(), error])
	var rows: Array[Dictionary] = document.rows
	errors.append_array(strategy.validate_table(document.headers, rows))
	return rows

static func _load_platforms(dir_path: String, errors: PackedStringArray) -> Array[PlatformTypeDef]:
	var defs: Array[PlatformTypeDef] = []
	var dir := DirAccess.open(dir_path)
	if dir == null:
		errors.append("발판 정의 폴더 없음: %s" % dir_path)
		return defs
	var files := Array(dir.get_files())
	files.sort()
	for file in files:
		# 내보낸 빌드에서는 .tres가 .tres.remap으로 바뀐다.
		var name := String(file).trim_suffix(".remap")
		if not name.begins_with("platform_") or not name.ends_with(".tres"):
			continue
		var def := _load_resource(dir_path.path_join(name), errors) as PlatformTypeDef
		if def == null:
			errors.append("PlatformTypeDef가 아님: %s" % name)
			continue
		defs.append(def)
	return defs

## 숫자 열을 float로 바꾼 복사본. 원본 행(문자열)은 검사용으로 남긴다.
static func _typed(rows: Array[Dictionary], table: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in rows:
		var copy := row.duplicate()
		for column in NUMERIC_COLUMNS.get(table, []):
			if copy.has(column):
				copy[column] = String(copy[column]).to_float()
		if copy.has("sequence"):
			copy.sequence = String(copy.sequence).to_int()
		result.append(copy)
	return result
