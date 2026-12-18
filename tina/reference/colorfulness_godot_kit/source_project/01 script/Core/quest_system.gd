class_name QuestSystem
extends Node

## 튜토리얼의 달성·보상 상태를 소유하고 대사 재생 여부와 분리합니다.
signal quest_activated(id: StringName)
signal quest_progress_changed(id: StringName, step: int)
signal quest_completed(id: StringName)
signal quest_reward_claimed(id: StringName, reward_kind: StringName, amount: int)
signal guidance_changed

var catalog: ProgressionCatalog
var reward_service: QuestRewardService
var states: Dictionary = {}
var evidence: Dictionary = {}
var guidance_skipped := false
var dismissed_guides: Dictionary = {}
var restoring := false
var _claiming := false

func initialize(data: ProgressionCatalog, player: PlayerState) -> void:
	catalog = data
	reward_service = QuestRewardService.new(player)
	for id in catalog.quests:
		states[id] = {"step": 0, "status": "locked"}

func activate(id: StringName) -> void:
	var key := String(id)
	if restoring or not states.has(key) or states[key].status != "locked":
		return
	states[key] = {"step": 0, "status": "active"}
	quest_activated.emit(id)
	_advance(key)
	guidance_changed.emit()

func record_manual_ether() -> void:
	_record("manual_ether", "")

func record_auto_ether() -> void:
	_record("auto_ether", "")

func record_essence_collected() -> void:
	_record("essence_collected", "")

func record_module_level(id: StringName) -> void:
	_record("module_level", String(id))

func record_part_level(id: StringName) -> void:
	_record("part_level", String(id))

func record_lumi_level(id: StringName) -> void:
	_record("lumi_level", String(id))

func record_memory_acquired(piece: MemoryPiece) -> void:
	if piece != null and not piece.is_faded:
		_record("fragment_acquired", "")

func record_memory_restored(piece: MemoryPiece) -> void:
	if piece != null and piece.is_faded and piece.source != null:
		_record("faded_restored", String(piece.source.fragment_id))

func record_planet_arrival(planet: CsvPlanetData) -> void:
	if planet != null:
		_record("planet_arrived", String(planet.planet_id))

func skip_guidance() -> void:
	var current := get_active_objective()
	if current.is_empty() or ["intro", "first_collection_bonus", "first_fragment_bonus"].has(String(current.quest_id)):
		guidance_skipped = true
	else:
		dismissed_guides[String(current.quest_id)] = true
	guidance_changed.emit()

func get_active_objective() -> Dictionary:
	if catalog == null:
		return {}
	for id in catalog.quests:
		if dismissed_guides.has(id) or guidance_skipped and ["intro", "first_collection_bonus", "first_fragment_bonus"].has(id):
			continue
		var state: Dictionary = states.get(id, {})
		if state.get("status", "") == "active":
			var steps: Array = catalog.quests[id]
			return steps[int(state.step)].merged({"quest_id": id})
	return {}

func export_state() -> Dictionary:
	return {"states": states.duplicate(true), "evidence": evidence.duplicate(), "guidance_skipped": guidance_skipped, "dismissed_guides": dismissed_guides.keys()}

func import_state(state: Dictionary) -> void:
	restoring = true
	for id in states:
		var value = state.get("states", {}).get(id, {})
		if value is Dictionary and ["locked", "active", "completed", "reward_claimed"].has(value.get("status", "")):
			var step := clampi(int(value.get("step", 0)), 0, catalog.quests[id].size())
			states[id] = {"step": step, "status": value.status}
	evidence = state.get("evidence", {}).duplicate() if state.get("evidence", {}) is Dictionary else {}
	guidance_skipped = bool(state.get("guidance_skipped", false))
	dismissed_guides.clear()
	for id in state.get("dismissed_guides", []):
		dismissed_guides[String(id)] = true
	restoring = false
	guidance_changed.emit()

## 이전 저장에서 이미 열린 기능은 보상과 강제 안내 없이 완료 처리합니다.
func import_legacy(progression: ProgressionSystem) -> void:
	restoring = true
	for id in ["intro", "first_collection_bonus", "first_fragment_bonus"]:
		states[id] = {"step": catalog.quests[id].size(), "status": "reward_claimed"}
	for row in catalog.unlocks:
		if String(row.quest_id).is_empty() or not progression.is_feature_unlocked(StringName(row.target_kind), StringName(row.target_id)):
			continue
		states[String(row.quest_id)] = {"step": catalog.quests[String(row.quest_id)].size(), "status": "reward_claimed"}
	guidance_skipped = true
	dismissed_guides.clear()
	restoring = false
	guidance_changed.emit()

## 이전 저장에서 적용되지 못한 완료 보상을 재시도할 수 있게 합니다.
func resume_completed() -> bool:
	var changed := false
	for id in states:
		if states[id].status == "completed":
			_try_claim(id)
			changed = changed or states[id].status == "reward_claimed"
	return changed

func is_reward_claim_in_progress() -> bool:
	return _claiming

func _record(kind: String, id: String) -> void:
	if restoring:
		return
	var key := "%s:%s" % [kind, id]
	if evidence.has(key):
		return
	evidence[key] = true
	for quest_id in states:
		_advance(quest_id)

func _advance(id: String) -> void:
	if restoring or states[id].status != "active":
		return
	var steps: Array = catalog.quests[id]
	var step := int(states[id].step)
	while step < steps.size():
		var row: Dictionary = steps[step]
		if not evidence.has("%s:%s" % [row.objective_kind, row.target_id]):
			break
		step += 1
		states[id].step = step
		quest_progress_changed.emit(StringName(id), step)
	if step < steps.size():
		guidance_changed.emit()
		return
	states[id].status = "completed"
	quest_completed.emit(StringName(id))
	_try_claim(id)
	guidance_changed.emit()

func _try_claim(id: String) -> void:
	if _claiming or states[id].status != "completed":
		return
	var last: Dictionary = catalog.quests[id][-1]
	_claiming = true
	if reward_service.apply(String(last.reward_kind), int(last.reward_amount)):
		states[id].status = "reward_claimed"
		quest_reward_claimed.emit(StringName(id), StringName(last.reward_kind), int(last.reward_amount))
	_claiming = false
