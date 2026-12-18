@tool
extends EditorPlugin

const SAVE_PATH := "user://autosave.json"
const CSV_READER := preload("res://01 script/Data/csv_reader.gd")

var panel: VBoxContainer
var editor: TextEdit
var status: Label
var reset_dialog: ConfirmationDialog

func _enter_tree() -> void:
	panel = VBoxContainer.new()
	panel.name = "세이브 도구"
	var path_label := Label.new()
	path_label.text = "저장 경로: %s" % ProjectSettings.globalize_path(SAVE_PATH)
	path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(path_label)
	var actions := HBoxContainer.new()
	for spec in [["불러오기", _load_save], ["모든 기능 개방", _unlock_all_features], ["파일에 적용", _apply_save], ["초기화", _confirm_reset]]:
		var button := Button.new()
		button.text = spec[0]
		button.pressed.connect(spec[1])
		actions.add_child(button)
	panel.add_child(actions)
	editor = TextEdit.new()
	editor.custom_minimum_size = Vector2(440, 300)
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(editor)
	status = Label.new()
	panel.add_child(status)
	reset_dialog = ConfirmationDialog.new()
	reset_dialog.title = "세이브 초기화"
	reset_dialog.dialog_text = "autosave.json을 삭제해 새 게임으로 시작합니다. 계속할까요?"
	reset_dialog.confirmed.connect(_reset_save)
	panel.add_child(reset_dialog)
	add_control_to_bottom_panel(panel, "세이브 도구")
	_load_save()

func _exit_tree() -> void:
	remove_control_from_bottom_panel(panel)
	panel.queue_free()

func _load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		editor.text = ""
		status.text = "저장 파일이 없습니다."
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		status.text = "저장 파일을 읽을 수 없습니다."
		return
	editor.text = file.get_as_text()
	status.text = "불러왔습니다. 저장 스키마와 데이터를 편집할 수 있습니다."

func _apply_save() -> void:
	var json := JSON.new()
	if json.parse(editor.text) != OK or not json.data is Dictionary:
		status.text = "적용 실패: 올바른 JSON 객체가 아닙니다."
		return
	var dir := DirAccess.open("user://")
	if dir == null:
		status.text = "적용 실패: 사용자 데이터 폴더를 열 수 없습니다."
		return
	if FileAccess.file_exists(SAVE_PATH):
		if DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(SAVE_PATH + ".editor-backup")) != OK:
			status.text = "적용 실패: 기존 파일 백업을 만들 수 없습니다."
			return
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		status.text = "적용 실패: 저장 파일을 쓸 수 없습니다."
		return
	file.store_string(JSON.stringify(json.data, "\t"))
	file.close()
	status.text = "적용했습니다. 기존 파일은 autosave.json.editor-backup에 백업했습니다."

func _unlock_all_features() -> void:
	var json := JSON.new()
	if json.parse(editor.text) != OK or not json.data is Dictionary:
		status.text = "개방 실패: 먼저 유효한 저장 JSON을 불러오세요."
		return
	var payload: Dictionary = json.data
	var progression: Dictionary = payload.get("progression", {}).duplicate(true)
	var unlocked: Array = progression.get("unlocked", []).duplicate()
	var document := CSV_READER.read_document("res://03 data/tables/progression_unlocks.csv")
	if not document.errors.is_empty():
		status.text = "개방 실패: 진행 개방 CSV를 읽을 수 없습니다."
		return
	var lumi_cap := maxi(40, int(progression.get("lumi_cap", 40)))
	for row in document.rows:
		var kind := String(row.get("target_kind", ""))
		var id := String(row.get("target_id", ""))
		if kind == "lumi_tier":
			lumi_cap = maxi(lumi_cap, int(row.get("max_level", 40)))
		elif kind in ["module", "part", "lumi"]:
			var key := "%s:%s" % [kind, id]
			if not unlocked.has(key):
				unlocked.append(key)
	unlocked.sort()
	progression["unlocked"] = unlocked
	progression["lumi_cap"] = lumi_cap
	payload["progression"] = progression
	editor.text = JSON.stringify(payload, "\t")
	status.text = "모듈·파츠·루미 개방을 모두 반영했습니다. 적용 버튼을 눌러 저장하세요."

func _confirm_reset() -> void:
	reset_dialog.popup_centered()

func _reset_save() -> void:
	if FileAccess.file_exists(SAVE_PATH) and DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH)) != OK:
		status.text = "초기화 실패: 저장 파일을 삭제할 수 없습니다."
		return
	editor.text = ""
	status.text = "세이브를 초기화했습니다. 게임을 실행하면 새 저장이 생성됩니다."
