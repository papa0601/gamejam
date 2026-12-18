extends "res://tests/support/test_case.gd"

## 검사기가 잘못된 데이터를 실제로 잡는지 (고유 키, 필수 열, 범위, 참조, 반동 합 100, 층 불일치, 시트 범위, CSV 열 수).

func _has(errors: PackedStringArray, needle: String) -> bool:
	for e in errors:
		if e.contains(needle):
			return true
	return false

func run() -> void:
	var strategy := DataValidator.mass_balance_strategy()
	var headers := PackedStringArray(["mass_class", "display_name", "platform_mass", "min_jump_efficiency", "beam_range_multiplier", "platform_reaction", "player_reaction"])
	var good := {"mass_class": "light", "display_name": "경량", "platform_mass": "0.65", "min_jump_efficiency": "0.68", "beam_range_multiplier": "1.35", "platform_reaction": "85", "player_reaction": "15"}
	var rows: Array[Dictionary] = [good.duplicate(), good.duplicate()]
	check(_has(strategy.validate_table(headers, rows), "중복"), "중복 키 감지")
	var missing := headers.duplicate()
	missing.remove_at(missing.find("player_reaction"))
	check(_has(strategy.validate_table(missing, [good.duplicate()] as Array[Dictionary]), "필수 열 누락"), "필수 열 누락 감지")
	var out_of_range := good.duplicate()
	out_of_range.min_jump_efficiency = "1.5"
	check(_has(strategy.validate_table(headers, [out_of_range] as Array[Dictionary]), "범위"), "범위 밖 감지")
	var not_number := good.duplicate()
	not_number.platform_mass = "heavy"
	check(_has(strategy.validate_table(headers, [not_number] as Array[Dictionary]), "숫자가 아닙니다"), "숫자 아님 감지")
	var bad_enum := good.duplicate()
	bad_enum.mass_class = "ultra"
	check(_has(strategy.validate_table(headers, [bad_enum] as Array[Dictionary]), "허용 값"), "열거 값 감지")
	var bad_sum := good.duplicate()
	bad_sum.player_reaction = "20"
	check(_has(DataValidator.check_recoil_sums([bad_sum] as Array[Dictionary]), "합이 100"), "반동 합 100 위반 감지")
	check(DataValidator.check_recoil_sums([good.duplicate()] as Array[Dictionary]).is_empty(), "85+15 통과")

	var endings: Array[Dictionary] = [{"lagrange_id": "L2"}, {"lagrange_id": "L4"}, {"lagrange_id": "L4"}]
	var ending_errors := DataValidator.check_endings_complete(endings)
	check(_has(ending_errors, "L4 중복"), "엔딩 중복 감지")
	check(_has(ending_errors, "L5 엔딩이 없습니다") and _has(ending_errors, "L3 엔딩이 없습니다"), "엔딩 누락 감지")

	var gravity := GravityConfig.new()
	var logs: Array[Dictionary] = [{"log_id": "a", "r": "1040", "trigger_sector": "upper", "sequence": "1"}, {"log_id": "b", "r": "100", "trigger_sector": "lower", "sequence": "1"}]
	var log_errors := DataValidator.check_logs_against_gravity(logs, gravity)
	check(_has(log_errors, "층 'lower'"), "로그 층 불일치 감지")
	check(_has(log_errors, "R_EH~R_MAX 밖"), "로그 반경 범위 감지")
	check(_has(log_errors, "sequence 1 중복"), "로그 sequence 중복 감지")
	gravity.r_ergo = 2000.0
	check(not gravity.validate().is_empty(), "반경 경계 순서 위반 감지")

	var sheets: Array[Dictionary] = [{"sheet_id": "s", "path": "res://nope.png", "frame_width": "16", "frame_height": "16", "columns": "2", "rows": "1", "frame_count": "3", "origin_x": "40", "origin_y": "0"}]
	var anims: Array[Dictionary] = [{"anim_id": "x", "sheet_id": "s", "frames": "0;5"}, {"anim_id": "y", "sheet_id": "missing", "frames": "0"}]
	var sprite_errors := DataValidator.check_sprites(sheets, anims, true)
	check(_has(sprite_errors, "열×행"), "시트 격자 부족 감지")
	check(_has(sprite_errors, "원점이 프레임 밖"), "원점 범위 감지")
	check(_has(sprite_errors, "파일 없음"), "시트 파일 없음 감지")
	check(_has(sprite_errors, "프레임 '5'"), "애니 프레임 범위 감지")
	check(_has(sprite_errors, "'missing'"), "sheet_id 참조 오류 감지")

	var def := PlatformTypeDef.new()
	def.type_id = &"standard_light"
	def.mass_class = &"nonexistent"
	var platform_errors := DataValidator.check_platforms([def] as Array[PlatformTypeDef], [good.duplicate()] as Array[Dictionary], [] as Array[Dictionary])
	check(_has(platform_errors, "mass_class 'nonexistent'"), "발판 질량 등급 참조 오류 감지")
	check(_has(platform_errors, "shelter 정의가 없습니다"), "발판 6종 누락 감지")

	var credits: Array[Dictionary] = [{"credit_id": "a", "asset_dir": "res://assets/imported/papa0601"}, {"credit_id": "b", "asset_dir": "user://x"}]
	var credit_sheets: Array[Dictionary] = [{"sheet_id": "ok", "path": "res://assets/imported/papa0601/a.png"}, {"sheet_id": "orphan", "path": "res://assets/imported/other/b.png"}]
	var credit_errors := DataValidator.check_credits(credits, credit_sheets)
	check(_has(credit_errors, "orphan"), "크레딧 없는 시트 감지")
	check(not _has(credit_errors, "시트 ok"), "크레딧 있는 시트 통과")
	check(_has(credit_errors, "res://assets/ 아래가 아닙니다"), "크레딧 asset_dir 범위 감지")
	var empty_credit: Array[Dictionary] = [{"credit_id": "c", "asset_dir": "res://assets/x", "text": "", "source": "s"}]
	check(_has(DataValidator.credits_strategy().validate_table(PackedStringArray(["credit_id", "asset_dir", "text", "source"]), empty_credit), "text 값이 비어"), "크레딧 문구 빈칸 감지")

	var tuning := PenroseTuning.new()
	tuning.effect_scale = 1.5
	check(_has(tuning.validate(), "정수"), "펜로즈 효과 비정수 배율 거부(원칙 3)")
	var beam := BeamSettings.new()
	beam.ground_recoil_percent = 10.0
	check(_has(beam.validate(), "원칙 2"), "접지 반동 0% 강제(원칙 2)")
	# 카메라 줌 사다리 스키마(2026-12-19): 기준 계수 1.0, 양수 계수, 수축 구간 순서, 히스테리시스 범위
	check(CameraConfig.new().validate().is_empty(), "카메라 기본값 검증 통과")
	var cam := CameraConfig.new()
	cam.zoom_step_k_factors = PackedFloat32Array([2.0, 0.5])
	check(_has(cam.validate(), "기준 계수 1.0"), "사다리 기준 계수 1.0 누락 감지")
	cam = CameraConfig.new()
	cam.zoom_step_k_factors = PackedFloat32Array([1.0, -0.5])
	check(_has(cam.validate(), "양수"), "사다리 음수 계수 감지")
	cam = CameraConfig.new()
	cam.zoom_contraction_r_far = cam.zoom_contraction_r_near
	check(_has(cam.validate(), "zoom_contraction_r_far"), "수축 구간 순서 오류 감지")
	cam = CameraConfig.new()
	cam.zoom_step_hysteresis = 0.5
	check(_has(cam.validate(), "zoom_step_hysteresis"), "히스테리시스 범위 오류 감지")
	cam = CameraConfig.new()
	cam.zoom_step_base_height = 0.0
	check(_has(cam.validate(), "zoom_step_base_height"), "기준 높이 0 감지")

	var document := CsvReader.read_document("res://tests/fixtures/broken_columns.csv")
	check(_has(document.errors, "열 수"), "CSV 열 수 불일치 감지")
