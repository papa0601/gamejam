class_name ProgressionCatalog
extends RefCounted

const UNLOCK_PATH := "res://03 data/tables/progression_unlocks.csv"
const QUEST_PATH := "res://03 data/tables/tutorial_quests.csv"
const UNLOCK_HEADERS := ["target_kind", "target_id", "planet_id", "memory_id", "max_level", "quest_id"]
const QUEST_HEADERS := ["quest_id", "step", "objective_kind", "target_id", "reward_kind", "reward_amount", "dialogue_id", "objective_text"]
const OBJECTIVES := ["manual_ether", "module_level", "essence_collected", "faded_restored", "planet_arrived", "fragment_acquired", "part_level", "lumi_level", "auto_ether"]

var unlocks: Array[Dictionary] = []
var quests: Dictionary = {}
var errors: PackedStringArray = []

func load_data(planets: Array[CsvPlanetData], modules: Array[SpaceshipUpgradeDefinition], parts: Array[SpaceshipPartDefinition]) -> void:
	unlocks.clear()
	quests.clear()
	errors.clear()
	var planet_ids := {}
	var memory_ids := {}
	var module_ids := {}
	var part_ids := {}
	for planet in planets:
		planet_ids[String(planet.planet_id)] = true
		memory_ids[String(planet.planet_memory_fragment.fragment_id)] = true
	for definition in modules:
		module_ids[String(definition.upgrade_id)] = true
	for definition in parts:
		part_ids[String(definition.part_id)] = true
	var dialogue_ids := {}
	var dialogue_document := CsvReader.read_document("res://03 data/tables/dialogue.csv")
	errors.append_array(dialogue_document.errors)
	for dialogue_row in dialogue_document.rows:
		dialogue_ids[String(dialogue_row.get("dialogue_id", ""))] = true
	var quest_document := CsvReader.read_document(QUEST_PATH)
	errors.append_array(quest_document.errors)
	_check_headers(quest_document.headers, QUEST_HEADERS, QUEST_PATH)
	for row in quest_document.rows:
		var id := String(row.get("quest_id", ""))
		var step_text := String(row.get("step", ""))
		var objective := String(row.get("objective_kind", ""))
		var reward := String(row.get("reward_kind", ""))
		var amount_text := String(row.get("reward_amount", ""))
		if id.is_empty() or not step_text.is_valid_int() or not OBJECTIVES.has(objective) or not amount_text.is_valid_int() or not ["none", "star_essence"].has(reward) or int(amount_text) < 0 or (reward == "none" and int(amount_text) != 0) or (reward != "none" and int(amount_text) == 0):
			errors.append("퀘스트 정의 오류: %s 단계 %s" % [id, step_text])
			continue
		var target := String(row.get("target_id", ""))
		if (objective == "module_level" and not module_ids.has(target)) or (objective == "part_level" and not part_ids.has(target)) or (objective == "lumi_level" and not [String(LumiSystem.OBSERVATION), String(LumiSystem.ANALYSIS)].has(target)) or (objective == "planet_arrived" and not planet_ids.has(target)) or (objective == "faded_restored" and not memory_ids.has(target)):
			errors.append("퀘스트 대상 오류: %s/%s" % [id, target])
		if not String(row.get("dialogue_id", "")).is_empty() and not dialogue_ids.has(String(row.dialogue_id)):
			errors.append("퀘스트 대사 참조 오류: %s" % id)
		if not quests.has(id):
			quests[id] = []
		quests[id].append(row)
	for id in quests:
		var steps: Array = quests[id]
		steps.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.step) < int(b.step))
		for index in steps.size():
			if int(steps[index].step) != index + 1 or String(steps[index].objective_text).is_empty():
				errors.append("퀘스트 단계 순서·문구 오류: %s" % id)
			if index < steps.size() - 1 and String(steps[index].reward_kind) != "none":
				errors.append("중간 단계 보상 오류: %s" % id)
	var unlock_document := CsvReader.read_document(UNLOCK_PATH)
	errors.append_array(unlock_document.errors)
	_check_headers(unlock_document.headers, UNLOCK_HEADERS, UNLOCK_PATH)
	var target_ids := {}
	var known_quests := {}
	var last_tier := 0
	for row in unlock_document.rows:
		var kind := String(row.get("target_kind", ""))
		var id := String(row.get("target_id", ""))
		var planet := String(row.get("planet_id", ""))
		var memory := String(row.get("memory_id", ""))
		var quest := String(row.get("quest_id", ""))
		var cap_text := String(row.get("max_level", ""))
		var key := "%s:%s:%s" % [kind, id, cap_text]
		if target_ids.has(key) or not planet.is_empty() and not planet_ids.has(planet) or not memory.is_empty() and memory != "first_fragment" and not memory_ids.has(memory) or not quest.is_empty() and not quests.has(quest):
			errors.append("개방 참조·중복 오류: %s" % key)
		if (kind == "module" and not module_ids.has(id)) or (kind == "part" and not part_ids.has(id)) or (kind == "lumi" and not [String(LumiSystem.OBSERVATION), String(LumiSystem.ANALYSIS)].has(id)) or (kind == "lumi_tier" and (id != "both" or not cap_text.is_valid_int() or int(cap_text) < 1)) or not ["module", "part", "lumi", "lumi_tier"].has(kind):
			errors.append("개방 대상 오류: %s" % key)
		if kind != "lumi_tier" and cap_text != "0" or planet.is_empty() and memory.is_empty() and cap_text != "40":
			errors.append("개방 조건·상한 오류: %s" % key)
		if kind == "lumi_tier":
			if int(cap_text) <= last_tier:
				errors.append("루미 구간 상한 순서 오류: %s" % key)
			last_tier = int(cap_text)
		target_ids[key] = true
		if not quest.is_empty():
			known_quests[quest] = true
		unlocks.append(row)
	for id in quests:
		if id != "intro" and id != "first_fragment_bonus" and id != "first_collection_bonus" and not known_quests.has(id):
			errors.append("연결되지 않은 퀘스트: %s" % id)
	_check_quest_cycles()
	if not errors.is_empty():
		unlocks.clear()
		quests.clear()

func _check_headers(actual: PackedStringArray, required: Array, path: String) -> void:
	for header in required:
		if not actual.has(header):
			errors.append("%s 필수 열 누락: %s" % [path, header])

func _check_quest_cycles() -> void:
	var feature_quests := {}
	for row in unlocks:
		if not String(row.quest_id).is_empty():
			feature_quests["%s:%s" % [row.target_kind, row.target_id]] = String(row.quest_id)
	var dependencies := {}
	for id in quests:
		dependencies[id] = []
		for step in quests[id]:
			var kind := "module" if step.objective_kind == "module_level" else "part" if step.objective_kind == "part_level" else "lumi" if step.objective_kind == "lumi_level" else ""
			var required_quest := String(feature_quests.get("%s:%s" % [kind, step.target_id], ""))
			if not kind.is_empty() and not required_quest.is_empty() and required_quest != id:
				dependencies[id].append(required_quest)
	var colors := {}
	for id in dependencies:
		if _has_quest_cycle(id, dependencies, colors):
			errors.append("퀘스트 목표 순환 의존: %s" % id)
			return

func _has_quest_cycle(id: String, dependencies: Dictionary, colors: Dictionary) -> bool:
	if int(colors.get(id, 0)) == 1:
		return true
	if int(colors.get(id, 0)) == 2:
		return false
	colors[id] = 1
	for required in dependencies[id]:
		if _has_quest_cycle(String(required), dependencies, colors):
			return true
	colors[id] = 2
	return false
