extends "res://tests/support/test_case.gd"

## SaveService: 버전 있는 JSON 왕복, 엔딩·로그·옵션만, 잘못된 버전·체크포인트 항목 거부. 테스트 전용 user:// 경로.

const SAVE_SCRIPT := preload("res://scripts/core/save_service.gd")
const PATH := "user://test/save_service_test.json"

func run() -> void:
	var save = SAVE_SCRIPT.new()
	save.auto_save = false
	save.save_path = PATH
	save.delete_save()
	save.unlock_ending(&"ending_l3")
	save.unlock_ending(&"ending_l3")
	save.mark_log_read(&"log_02")
	save.mark_log_read(&"log_02")
	save.set_option("screen_shake", false)
	check(save.save_now(), "저장 성공")
	var state: Dictionary = save.export_state()
	check_eq(state.keys().size(), 4, "최상위 키 4개(버전·엔딩·로그·옵션)")
	for forbidden in ["checkpoint", "player", "position", "platforms", "world"]:
		check(not state.has(forbidden), "저장에 %s 없음(체크포인트 금지)" % forbidden)

	var loaded = SAVE_SCRIPT.new()
	loaded.save_path = PATH
	check(loaded.load_from_disk(), "다시 읽기 성공")
	check(loaded.is_ending_unlocked(&"ending_l3"), "엔딩 유지")
	check_eq(int(loaded.unlocked_endings["ending_l3"].count), 2, "엔딩 횟수")
	check(loaded.is_log_read(&"log_02"), "로그 유지")
	check_eq(loaded.read_logs.size(), 1, "로그 중복 없음")
	check_eq(loaded.options.screen_shake, false, "옵션 유지")
	var text := FileAccess.get_file_as_string(PATH)
	check(text.contains("\"schema_version\": %d" % SAVE_SCRIPT.SCHEMA_VERSION), "JSON에 schema_version")

	var legacy := state.duplicate(true)
	legacy.schema_version = 1
	legacy.options.music_volume = 0.8
	legacy.options.sfx_volume = 0.6
	check(loaded.import_state(legacy), "이전 저장 불러오기")
	check_eq(loaded.options.music_volume, 0.3, "이전 BGM 기본값 이관")
	check_eq(loaded.options.sfx_volume, 0.6, "사용자 지정 SFX 게인 유지")

	check(not loaded.import_state({"schema_version": 99, "endings": {}, "logs": [], "options": {}}), "미래 버전 거부")
	check(not loaded.import_state({"schema_version": 1, "endings": {}, "logs": [], "options": {}, "checkpoint": {"r": 1000}}), "체크포인트 항목 거부")
	check(loaded.is_ending_unlocked(&"ending_l3"), "거부 시 기존 상태 유지")

	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{ broken")
	file.close()
	var broken = SAVE_SCRIPT.new()
	broken.save_path = PATH
	check(not broken.load_from_disk(), "깨진 JSON 거부")
	check(FileAccess.file_exists(PATH + ".invalid"), "깨진 파일 백업")
	broken.delete_save()
	DirAccess.remove_absolute(PATH + ".invalid")
	for node in [save, loaded, broken]:
		node.free()
