class_name DialogueDirector
extends Node

## 토큰은 취소되거나 교체된 발화의 완료 콜백을 무효화합니다.
signal line_started(line: DialogueLine, context: Dictionary, token: int)
signal dialogue_finished(dialogue_id: StringName, context: Dictionary)
signal dialogue_cancelled(dialogue_id: StringName, context: Dictionary)
signal suspension_changed(suspended: bool)

var catalog: DialogueCatalog
var current: Dictionary = {}
var queue: Array[Dictionary] = []
var line_index := 0
var token := 0
var suspended := false

## 문맥은 context_id, user_initiated, event_key, npc_id, open_exchange를 사용합니다.
func request_dialogue(dialogue_id: StringName, speaker_context: Dictionary) -> bool:
	if catalog == null or not catalog.dialogues.has(dialogue_id):
		return false
	var request := {"dialogue_id": dialogue_id, "context": speaker_context.duplicate()}
	var user := bool(speaker_context.get("user_initiated", false))
	if not user and not request.context.has("event_key"):
		request.context["event_key"] = String(dialogue_id)
	if not current.is_empty():
		if user:
			if current.context.get("user_initiated", false):
				return false
			_cancel_current()
		else:
			var key: String = speaker_context.get("event_key", String(dialogue_id))
			if current.context.get("event_key", "") == key:
				return false
			for pending in queue:
				if pending.context.get("event_key", "") == key:
					return false
			request.context["event_key"] = key
			queue.append(request)
			if queue.size() > catalog.config.queue_limit:
				queue.pop_front()
			return true
	_start(request)
	return true

func _start(request: Dictionary) -> void:
	current = request
	line_index = 0
	_emit_line()

func _emit_line() -> void:
	token += 1
	line_started.emit(catalog.dialogues[current.dialogue_id][line_index], current.context.duplicate(), token)

## 화면이 보류된 동안에는 오래된 자동 완료와 사용자 진행을 모두 무시합니다.
func advance(expected_token: int = -1) -> void:
	if current.is_empty() or suspended or (expected_token != -1 and expected_token != token):
		return
	line_index += 1
	if line_index < catalog.dialogues[current.dialogue_id].size():
		_emit_line()
		return
	var finished := current
	current = {}
	token += 1
	dialogue_finished.emit(finished.dialogue_id, finished.context.duplicate())
	_start_queued()

## 씬 교체·출항은 해당 NPC 문맥과 그 대기 요청만 취소합니다.
func cancel_context(context_id: StringName) -> void:
	queue = queue.filter(func(request: Dictionary) -> bool: return StringName(request.context.get("context_id", "")) != context_id)
	if not current.is_empty() and StringName(current.context.get("context_id", "")) == context_id:
		_cancel_current()
		_start_queued()

func _cancel_current() -> void:
	var cancelled := current
	current = {}
	token += 1
	dialogue_cancelled.emit(cancelled.dialogue_id, cancelled.context.duplicate())

func _start_queued() -> void:
	if current.is_empty() and not queue.is_empty():
		_start(queue.pop_front())

## 가림 패널은 재생만 보류하며 게임 도메인을 정지시키지 않습니다.
func set_suspended(value: bool) -> void:
	if suspended == value:
		return
	suspended = value
	suspension_changed.emit(value)

## 사건 선택은 Resource가 담당하며 현재 상태를 소급해서 발화하지 않습니다.
func request_event(event: StringName, target: StringName = &"", context: Dictionary = {}) -> bool:
	var effective := context.duplicate()
	effective["event_key"] = "%s:%s" % [event, target]
	effective["user_initiated"] = false
	return request_dialogue(catalog.find_event(event, target), effective)

## 자동 대사는 진행도 키별로 하나만 대기시켜 반복 타이머가 대기열을 채우지 않게 합니다.
func request_lumi_auto_dialogue(progress_key: StringName) -> bool:
	var dialogue_id := catalog.find_lumi_auto_dialogue(progress_key)
	if dialogue_id.is_empty():
		return false
	return request_dialogue(dialogue_id, {
		"context_id": &"lumi",
		"progress_key": progress_key,
		"user_initiated": false,
		"event_key": "lumi_auto:%s" % progress_key,
	})
