extends Node

## 오토로드 SaveService: 엔딩·로그·옵션만 저장한다. 버전 있는 JSON, user:// 아래.
## 체크포인트·물리 월드·플레이어 위치는 절대 저장하지 않는다(GDD §1 장르 규칙). save_run_state 같은 API를 만들지 않는다.
## 테스트·디버그는 use_path()로 전용 경로를 쓴다(DEV_RULES §4).

signal save_loaded(found_valid_save: bool)
signal save_completed(path: String)
signal save_failed(reason: String)
signal progress_changed

const SCHEMA_VERSION := 2
const DEFAULT_SAVE_PATH := "user://save/progress.json"
const ALLOWED_TOP_KEYS := ["schema_version", "endings", "logs", "options"]
const DEFAULT_OPTIONS := {
	"master_volume": 1.0,
	"sfx_volume": 0.8,
	"music_volume": 0.3,
	"screen_shake": true,
	"show_trajectory": true,
	"fullscreen": false,
	"language": "", ## "ko" / "en". 비어 있으면 시스템 언어를 따른다
}
const LEGACY_AUDIO_DEFAULTS := {"sfx_volume": 1.0, "music_volume": 0.8}

var save_path := DEFAULT_SAVE_PATH
var unlocked_endings: Dictionary = {} ## ending_id(String) → {"count": int, "first_unix": int}
var read_logs: Dictionary = {} ## log_id(String) → true
var options: Dictionary = DEFAULT_OPTIONS.duplicate()
var auto_save := true

func _ready() -> void:
	load_from_disk()

## 다른 경로로 바꾸고 그 파일을 읽는다. 디버그 씬은 user://debug/, 테스트는 user://test/ 를 쓴다.
func use_path(path: String, load_now := true) -> void:
	save_path = path
	reset_progress()
	if not load_now or not load_from_disk():
		progress_changed.emit()

func reset_progress() -> void:
	unlocked_endings.clear()
	read_logs.clear()
	options = DEFAULT_OPTIONS.duplicate()

# ── 명령 ───────────────────────────────────────────────────────────────
func unlock_ending(ending_id: StringName) -> void:
	var key := String(ending_id)
	var entry: Dictionary = unlocked_endings.get(key, {"count": 0, "first_unix": int(Time.get_unix_time_from_system())})
	entry.count = int(entry.count) + 1
	unlocked_endings[key] = entry
	_changed()

func mark_log_read(log_id: StringName) -> void:
	if read_logs.has(String(log_id)):
		return
	read_logs[String(log_id)] = true
	_changed()

func set_option(key: String, value: Variant) -> void:
	if not DEFAULT_OPTIONS.has(key):
		push_error("SaveService: 알 수 없는 옵션 %s" % key)
		return
	options[key] = value
	_changed()

func is_ending_unlocked(ending_id: StringName) -> bool:
	return unlocked_endings.has(String(ending_id))

func is_log_read(log_id: StringName) -> bool:
	return read_logs.has(String(log_id))

# ── 직렬화 ─────────────────────────────────────────────────────────────
func export_state() -> Dictionary:
	var logs := read_logs.keys()
	logs.sort()
	return {
		"schema_version": SCHEMA_VERSION,
		"endings": unlocked_endings.duplicate(true),
		"logs": logs,
		"options": options.duplicate(),
	}

## 검사 후 적용. 성공하면 true. 알 수 없는 최상위 키(예: 체크포인트)가 있으면 거부한다.
func import_state(payload: Dictionary) -> bool:
	var version := int(payload.get("schema_version", -1))
	if version < 1 or version > SCHEMA_VERSION:
		save_failed.emit("지원하지 않는 저장 버전입니다: %s" % version)
		return false
	for key in payload.keys():
		if not ALLOWED_TOP_KEYS.has(key):
			save_failed.emit("허용되지 않은 저장 항목: %s" % key)
			return false
	if not (payload.get("endings", {}) is Dictionary and payload.get("logs", []) is Array and payload.get("options", {}) is Dictionary):
		save_failed.emit("저장 항목 형식 오류")
		return false
	reset_progress()
	for key in payload.endings:
		var entry = payload.endings[key]
		if entry is Dictionary:
			unlocked_endings[String(key)] = {"count": int(entry.get("count", 1)), "first_unix": int(entry.get("first_unix", 0))}
	for log_id in payload.logs:
		read_logs[String(log_id)] = true
	for key in payload.options:
		if not DEFAULT_OPTIONS.has(key):
			continue
		var value: Variant = payload.options[key]
		if version == 1 and LEGACY_AUDIO_DEFAULTS.has(key) and value == LEGACY_AUDIO_DEFAULTS[key]:
			continue # 기존 기본 볼륨은 새 기본값으로 이관한다.
		options[key] = value
	return true

func load_from_disk() -> bool:
	if not FileAccess.file_exists(save_path):
		save_loaded.emit(false)
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		save_failed.emit("저장 파일을 열 수 없습니다: %s" % save_path)
		return false
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		file.close()
		_backup_invalid()
		save_failed.emit("저장 파일 형식이 올바르지 않습니다")
		return false
	file.close()
	var ok := import_state(json.data)
	if not ok:
		_backup_invalid()
	save_loaded.emit(ok)
	progress_changed.emit()
	return ok

func save_now() -> bool:
	DirAccess.make_dir_recursive_absolute(save_path.get_base_dir())
	var temp_path := save_path + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		save_failed.emit("저장 파일을 쓸 수 없습니다: %s" % save_path)
		return false
	file.store_string(JSON.stringify(export_state(), "\t", true))
	file.close()
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	var error := DirAccess.rename_absolute(temp_path, save_path)
	if error != OK:
		save_failed.emit("저장 파일 교체 실패: %s" % error)
		return false
	save_completed.emit(save_path)
	return true

func delete_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	reset_progress()
	progress_changed.emit()

func _changed() -> void:
	progress_changed.emit()
	if auto_save:
		save_now()

func _backup_invalid() -> void:
	var backup := save_path + ".invalid"
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	DirAccess.rename_absolute(save_path, backup)
