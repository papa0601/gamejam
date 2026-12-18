class_name DataValidator
extends RefCounted

## 데이터 검사 (DEV_RULES §3): 고유 키, 필수 열, 범위, 참조, 반동 비율 합 100, 구역 경계.
## 표 하나씩 검사(strategy) → 표 사이 참조 검사(cross) 순서다. 오류는 문장 목록으로 돌려준다.

const ENDING_IDS_REQUIRED := ["L2", "L4", "L5", "L3"]
const AUDIO_STATES_REQUIRED := ["base", "outer", "l4", "l5", "l3", "shelter", "fall", "dive"]
const AUDIO_STATE_COLUMNS := ["hpf_strong", "hpf_extreme", "lpf_strong", "lpf_extreme", "q_strong", "q_extreme", "duck_strong", "duck_extreme", "wet_strong", "wet_extreme", "dry_strong", "dry_extreme"]
const TUTORIAL_ROLES := ["wake", "step", "hold_jump", "gun_item", "gun_target", "penrose", "finish"]

static func mass_balance_strategy() -> TableStrategy:
	return TableStrategy.new("mass_balance.csv", PackedStringArray(["mass_class", "display_name", "platform_mass", "min_jump_efficiency", "beam_range_multiplier", "platform_reaction", "player_reaction"]), "mass_class") \
		.with_range("platform_mass", 0.01, 100.0) \
		.with_range("min_jump_efficiency", 0.01, 1.0) \
		.with_range("beam_range_multiplier", 1.0, 3.0) \
		.with_range("platform_reaction", 0.0, 100.0) \
		.with_range("player_reaction", 0.0, 100.0) \
		.with_enum("mass_class", PackedStringArray(["light", "medium", "heavy"]))

static func endings_strategy() -> TableStrategy:
	return TableStrategy.new("endings.csv", PackedStringArray(["ending_id", "lagrange_id", "ending_kind", "r_offset", "theta_deg", "trigger_radius", "radar_label", "radar_hidden_label", "color", "tag", "title", "body"]), "ending_id") \
		.with_range("r_offset", -5000.0, 5000.0) \
		.with_range("theta_deg", -180.0, 180.0) \
		.with_range("trigger_radius", 1.0, 1000.0) \
		.with_enum("lagrange_id", PackedStringArray(ENDING_IDS_REQUIRED)) \
		.with_enum("ending_kind", PackedStringArray(["normal", "branch_a", "branch_b", "hidden"])) \
		.with_non_empty(PackedStringArray(["radar_label", "title", "body", "color"]))

static func audio_states_strategy() -> TableStrategy:
	var strategy := TableStrategy.new("audio_dsp_states.csv", PackedStringArray(AUDIO_STATE_COLUMNS + ["state_id", "note"]), "state_id") \
		.with_enum("state_id", PackedStringArray(AUDIO_STATES_REQUIRED))
	return strategy

## 빈 칸 = "유지"(그 상태가 이 값을 바꾸지 않음). 숫자 칸은 범위를 본다.
static func check_audio_states(rows: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	var ranges := {"hpf": Vector2(10.0, 20000.0), "lpf": Vector2(20.0, 24000.0), "q": Vector2(0.1, 10.0), "duck": Vector2(-60.0, 12.0), "wet": Vector2(0.0, 1.0), "dry": Vector2(0.0, 1.0)}
	var seen := {}
	for row in rows:
		seen[String(row.get("state_id", ""))] = true
		for column in AUDIO_STATE_COLUMNS:
			var text := String(row.get(column, ""))
			if text.is_empty():
				continue
			var limit: Vector2 = ranges[column.get_slice("_", 0)]
			if not text.is_valid_float() or text.to_float() < limit.x or text.to_float() > limit.y:
				errors.append("audio_dsp_states.csv: %s.%s 값 '%s'가 %s 밖" % [row.get("state_id", "?"), column, text, limit])
	for required in ["base", "outer"]:
		if not seen.has(required):
			errors.append("audio_dsp_states.csv: %s 상태가 없습니다" % required)
		else:
			for row in rows:
				if row.get("state_id") == required:
					for column in AUDIO_STATE_COLUMNS:
						if String(row.get(column, "")).is_empty():
							errors.append("audio_dsp_states.csv: %s는 모든 값이 있어야 합니다(%s 비어 있음)" % [required, column])
	return errors

static func tutorial_course_strategy() -> TableStrategy:
	return TableStrategy.new("tutorial_course.csv", PackedStringArray(["step_id", "role", "type_id", "r", "theta_deg", "debris", "prompt"]), "step_id") \
		.with_range("r", 0.0, 100000.0) \
		.with_range("theta_deg", -180.0, 180.0) \
		.with_enum("role", PackedStringArray(TUTORIAL_ROLES)) \
		.with_enum("debris", PackedStringArray(["", "light", "heavy"]))

## 역할 하나씩(wake·gun_item·gun_target·finish 필수), 발판 종류 참조, 반경이 R_EH 위인지.
static func check_tutorial_course(rows: Array[Dictionary], platform_types: Dictionary, gravity: GravityConfig) -> PackedStringArray:
	var errors := PackedStringArray()
	var counts := {}
	for row in rows:
		var role := String(row.get("role", ""))
		counts[role] = int(counts.get(role, 0)) + 1
		var type_id := String(row.get("type_id", ""))
		if role == "gun_item":
			if not type_id.is_empty():
				errors.append("tutorial_course.csv: gun_item 행은 발판이 아니므로 type_id가 비어야 합니다")
		elif not platform_types.has(StringName(type_id)):
			errors.append("tutorial_course.csv: %s 발판 종류 '%s' 없음" % [row.get("step_id", "?"), type_id])
		if gravity != null and String(row.get("r", "0")).to_float() <= gravity.r_event_horizon:
			errors.append("tutorial_course.csv: %s 반경이 R_EH 아래" % row.get("step_id", "?"))
	for role in ["wake", "gun_item", "gun_target", "finish"]:
		if int(counts.get(role, 0)) != 1:
			errors.append("tutorial_course.csv: 역할 %s는 정확히 1개여야 합니다(%d개)" % [role, int(counts.get(role, 0))])
	return errors

static func logs_strategy() -> TableStrategy:
	return TableStrategy.new("communication_logs.csv", PackedStringArray(["log_id", "sequence", "speaker_id", "r", "theta_deg", "pickup_radius", "trigger_sector", "title", "text"]), "log_id") \
		.with_integer("sequence") \
		.with_range("sequence", 1.0, 999.0) \
		.with_range("r", 0.0, 100000.0) \
		.with_range("theta_deg", -180.0, 180.0) \
		.with_range("pickup_radius", 1.0, 1000.0) \
		.with_enum("trigger_sector", PackedStringArray(["lower", "middle", "upper"])) \
		.with_non_empty(PackedStringArray(["speaker_id", "title", "text"]))

static func sprite_sheets_strategy() -> TableStrategy:
	return TableStrategy.new("sprite_sheets.csv", PackedStringArray(["sheet_id", "path", "frame_width", "frame_height", "columns", "rows", "frame_count", "origin_x", "origin_y"]), "sheet_id") \
		.with_integer("frame_width").with_integer("frame_height").with_integer("columns").with_integer("rows").with_integer("frame_count") \
		.with_integer("origin_x").with_integer("origin_y") \
		.with_range("frame_width", 1.0, 1024.0).with_range("frame_height", 1.0, 1024.0) \
		.with_range("columns", 1.0, 256.0).with_range("rows", 1.0, 256.0).with_range("frame_count", 1.0, 4096.0) \
		.with_non_empty(PackedStringArray(["path"]))

static func sprite_animations_strategy() -> TableStrategy:
	return TableStrategy.new("sprite_animations.csv", PackedStringArray(["anim_id", "sheet_id", "frames", "fps", "loop"]), "anim_id") \
		.with_range("fps", 0.0, 120.0) \
		.with_enum("loop", PackedStringArray(["true", "false"])) \
		.with_non_empty(PackedStringArray(["frames"]))

static func credits_strategy() -> TableStrategy:
	return TableStrategy.new("credits.csv", PackedStringArray(["credit_id", "asset_dir", "text", "source"]), "credit_id") \
		.with_non_empty(PackedStringArray(["asset_dir", "text", "source"]))

## 크레딧: asset_dir은 res://assets/ 아래, 모든 스프라이트 시트 경로는 어느 크레딧의 asset_dir 아래에 있어야 한다.
static func check_credits(credit_rows: Array[Dictionary], sheet_rows: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	var dirs := PackedStringArray()
	for row in credit_rows:
		var dir := String(row.get("asset_dir", "")).trim_suffix("/")
		if not dir.begins_with("res://assets/"):
			errors.append("credits.csv: %s asset_dir '%s'가 res://assets/ 아래가 아닙니다" % [row.get("credit_id", "?"), dir])
		dirs.append(dir + "/")
	for row in sheet_rows:
		var path := String(row.get("path", ""))
		if not Array(dirs).any(func(dir: String) -> bool: return path.begins_with(dir)):
			errors.append("credits.csv: 시트 %s(%s)의 크레딧이 없습니다" % [row.get("sheet_id", "?"), path])
	return errors

## 질량 등급마다 platform_reaction + player_reaction = 100 (GDD 85:15 / 50:50 / 10:90).
static func check_recoil_sums(rows: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	for row in rows:
		var total := String(row.get("platform_reaction", "0")).to_float() + String(row.get("player_reaction", "0")).to_float()
		if not is_equal_approx(total, 100.0):
			errors.append("mass_balance.csv: %s 반동 비율 합이 100이 아닙니다(%s)" % [row.get("mass_class", "?"), total])
	return errors

## 엔딩 4개(L2·L4·L5·L3)가 모두 하나씩 있어야 한다.
static func check_endings_complete(rows: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	var seen := {}
	for row in rows:
		var lagrange := String(row.get("lagrange_id", ""))
		if seen.has(lagrange):
			errors.append("endings.csv: lagrange_id %s 중복" % lagrange)
		seen[lagrange] = true
	for required in ENDING_IDS_REQUIRED:
		if not seen.has(required):
			errors.append("endings.csv: %s 엔딩이 없습니다" % required)
	return errors

## 로그 부표의 trigger_sector가 실제 반경 층과 맞는지, 위치가 R_EH~R_MAX 안인지, sequence가 고유한지.
static func check_logs_against_gravity(rows: Array[Dictionary], gravity: GravityConfig) -> PackedStringArray:
	var errors := PackedStringArray()
	var sequences := {}
	for row in rows:
		var log_id := String(row.get("log_id", ""))
		var r := String(row.get("r", "0")).to_float()
		if r <= gravity.r_event_horizon or r > gravity.r_max:
			errors.append("communication_logs.csv: %s 반경 %s가 R_EH~R_MAX 밖" % [log_id, r])
		var band := String(gravity.band_for_radius(r))
		if band != String(row.get("trigger_sector", "")):
			errors.append("communication_logs.csv: %s trigger_sector '%s'가 반경 %s의 층 '%s'와 다릅니다" % [log_id, row.get("trigger_sector", ""), r, band])
		var seq := String(row.get("sequence", ""))
		if sequences.has(seq):
			errors.append("communication_logs.csv: sequence %s 중복" % seq)
		sequences[seq] = true
	return errors

## 엔딩 중심 반경 = R_TARGET + r_offset (GDD §9-1: 라그랑주 엔딩 중심은 r = R_TARGET). R_TARGET 값이 바뀌면 따라간다.
static func check_endings_against_gravity(rows: Array[Dictionary], gravity: GravityConfig) -> PackedStringArray:
	var errors := PackedStringArray()
	for row in rows:
		var r := gravity.r_target + String(row.get("r_offset", "0")).to_float()
		if r <= gravity.r_middle_band_end or r > gravity.r_max:
			errors.append("endings.csv: %s 반경 %s가 상층부~R_MAX 밖" % [row.get("ending_id", "?"), r])
	return errors

## 시트 격자(열×행 ≥ 프레임 수), 원점이 프레임 안, 애니 프레임 번호가 시트 범위 안, sheet_id 참조.
static func check_sprites(sheet_rows: Array[Dictionary], anim_rows: Array[Dictionary], check_files := true) -> PackedStringArray:
	var errors := PackedStringArray()
	var sheets := {}
	for row in sheet_rows:
		var id := String(row.get("sheet_id", ""))
		sheets[id] = row
		var count := String(row.frame_count).to_int()
		if String(row.columns).to_int() * String(row.rows).to_int() < count:
			errors.append("sprite_sheets.csv: %s 열×행이 frame_count보다 작습니다" % id)
		var ox := String(row.origin_x).to_int()
		var oy := String(row.origin_y).to_int()
		if ox < 0 or oy < 0 or ox > String(row.frame_width).to_int() or oy > String(row.frame_height).to_int():
			errors.append("sprite_sheets.csv: %s 원점이 프레임 밖" % id)
		if check_files and not ResourceLoader.exists(String(row.path)) and not FileAccess.file_exists(String(row.path)):
			errors.append("sprite_sheets.csv: %s 파일 없음 %s" % [id, row.path])
	for row in anim_rows:
		var id := String(row.get("anim_id", ""))
		var sheet_id := String(row.get("sheet_id", ""))
		if not sheets.has(sheet_id):
			errors.append("sprite_animations.csv: %s의 sheet_id '%s'가 sprite_sheets.csv에 없습니다" % [id, sheet_id])
			continue
		var count := String(sheets[sheet_id].frame_count).to_int()
		for part in String(row.get("frames", "")).split(";"):
			if not part.is_valid_int() or part.to_int() < 0 or part.to_int() >= count:
				errors.append("sprite_animations.csv: %s 프레임 '%s'가 0~%d 밖" % [id, part, count - 1])
	return errors

## 발판 정의: mass_class 참조, 질량이 mass_balance의 등급 질량과 어긋나지 않는지(같은 등급 안 경고 없음), 6종 존재.
## 발판 그림 참조: art_anim_id가 sprite_animations.csv에 있고, 그 시트가 art_sheet_id와 같은지.
static func check_platform_art(defs: Array[PlatformTypeDef], anim_rows: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	var anims := {}
	for row in anim_rows:
		anims[StringName(row.anim_id)] = StringName(row.sheet_id)
	for def in defs:
		if String(def.art_anim_id).is_empty():
			continue
		if not anims.has(def.art_anim_id):
			errors.append("platform %s: art_anim_id '%s'가 sprite_animations.csv에 없습니다" % [def.type_id, def.art_anim_id])
		elif anims[def.art_anim_id] != def.art_sheet_id:
			errors.append("platform %s: art_anim_id '%s'의 시트(%s)가 art_sheet_id(%s)와 다릅니다" % [def.type_id, def.art_anim_id, anims[def.art_anim_id], def.art_sheet_id])
	return errors

static func check_platforms(defs: Array[PlatformTypeDef], mass_rows: Array[Dictionary], sheet_rows: Array[Dictionary]) -> PackedStringArray:
	var errors := PackedStringArray()
	var mass_classes := {}
	for row in mass_rows:
		mass_classes[StringName(row.mass_class)] = row
	var sheet_ids := {}
	for row in sheet_rows:
		sheet_ids[StringName(row.sheet_id)] = true
	var seen := {}
	for def in defs:
		if seen.has(def.type_id):
			errors.append("platform: type_id %s 중복" % def.type_id)
		seen[def.type_id] = true
		errors.append_array(def.validate(mass_classes, sheet_ids))
	for required in [&"standard_light", &"standard_medium", &"anchor", &"shelter", &"planetesimal", &"satellite"]:
		if not seen.has(required):
			errors.append("platform: GDD §6 종류 %s 정의가 없습니다" % required)
	return errors
