class_name ProgressionSystem
extends Node

## 도착·기억 마일스톤에서 기능 개방을 판정합니다. 구매 레벨과 보상은 소유하지 않습니다.
signal feature_unlocked(kind: StringName, id: StringName, quest_id: StringName)
signal lumi_tier_changed(cap: int)
signal progression_changed

var catalog: ProgressionCatalog
var visited: Dictionary = {}
var restored_faded: Dictionary = {}
var first_fragment_acquired := false
var unlocked: Dictionary = {}
var lumi_cap := 40

func initialize(data: ProgressionCatalog) -> void:
	catalog = data
	_recompute(false)

func record_planet_arrival(planet: CsvPlanetData) -> void:
	if planet == null or visited.has(String(planet.planet_id)):
		return
	visited[String(planet.planet_id)] = true
	_recompute(true)

func record_memory_acquired(piece: MemoryPiece) -> void:
	if piece == null or piece.is_faded or first_fragment_acquired:
		return
	first_fragment_acquired = true
	_recompute(true)

func record_memory_restored(piece: MemoryPiece) -> void:
	if piece == null or not piece.is_faded or piece.source == null:
		return
	var id := String(piece.source.fragment_id)
	if restored_faded.has(id):
		return
	restored_faded[id] = true
	_recompute(true)

func is_feature_unlocked(kind: StringName, id: StringName) -> bool:
	return bool(unlocked.get("%s:%s" % [kind, id], false))

func get_lumi_cap() -> int:
	return lumi_cap

func is_next_feature(kind: StringName, id: StringName) -> bool:
	for row in catalog.unlocks:
		if row.target_kind == String(kind) and not is_feature_unlocked(kind, StringName(row.target_id)):
			return row.target_id == String(id)
	return false

func get_lock_reason(kind: StringName, id: StringName) -> String:
	if is_feature_unlocked(kind, id) or catalog == null:
		return ""
	for row in catalog.unlocks:
		if row.target_kind == String(kind) and row.target_id == String(id):
			if String(row.memory_id) == "first_fragment":
				return "네레움 도착·일반 파편 획득"
			var planet_id := String(row.planet_id)
			for definition in preload("res://03 data/planets/catalog.tres").planets:
				if String(definition.planet_id) == planet_id:
					return "%s 도착" % definition.display_name
	return "진행 후 개방"

func export_state() -> Dictionary:
	return {"visited": visited.keys(), "restored_faded": restored_faded.keys(), "first_fragment_acquired": first_fragment_acquired, "unlocked": unlocked.keys(), "lumi_cap": lumi_cap}

func import_state(state: Dictionary) -> void:
	visited.clear()
	restored_faded.clear()
	unlocked.clear()
	lumi_cap = 40
	for id in state.get("visited", []):
		visited[String(id)] = true
	for id in state.get("restored_faded", []):
		restored_faded[String(id)] = true
	for key in state.get("unlocked", []):
		unlocked[String(key)] = true
	first_fragment_acquired = bool(state.get("first_fragment_acquired", false))
	lumi_cap = maxi(lumi_cap, int(state.get("lumi_cap", 40)))
	_recompute(false)
	progression_changed.emit()

## 구버전 저장은 확인 가능한 현재 행성과 복원 완료 기억만 방문 근거로 사용합니다.
func import_legacy(memory: MemorySystem, modules: SpaceshipUpgradeSystem, parts: SpaceshipPartsSystem, lumi: LumiSystem) -> void:
	visited.clear()
	restored_faded.clear()
	unlocked.clear()
	lumi_cap = 40
	if memory.current_planet != null:
		visited[String(memory.current_planet.planet_id)] = true
	for planet in memory.planet_order:
		if bool(memory.get_planet_state(planet).get("faded_memory_restored", false)):
			visited[String(planet.planet_id)] = true
			restored_faded[String(planet.planet_memory_fragment.fragment_id)] = true
	first_fragment_acquired = not (memory.restored_archive.get("fragment", {}) as Dictionary).is_empty()
	for piece in memory.inventory:
		if not piece.is_faded:
			first_fragment_acquired = true
	_recompute(false)
	for definition in modules.get_definitions():
		if modules.get_level(definition.upgrade_id) > 0:
			unlocked["module:%s" % definition.upgrade_id] = true
	for definition in parts.get_definitions():
		if parts.get_level(definition.part_id) > 0:
			unlocked["part:%s" % definition.part_id] = true
	for algorithm_id in [LumiSystem.ANALYSIS, LumiSystem.OBSERVATION]:
		if lumi.get_level(algorithm_id) > 0:
			unlocked["lumi:%s" % algorithm_id] = true
			lumi_cap = maxi(lumi_cap, lumi.get_level(algorithm_id))
	progression_changed.emit()

func _recompute(emit_events: bool) -> void:
	if catalog == null:
		return
	var previous_cap := lumi_cap
	for row in catalog.unlocks:
		if not _met(row):
			continue
		if row.target_kind == "lumi_tier":
			lumi_cap = maxi(lumi_cap, int(row.max_level))
			continue
		var key := "%s:%s" % [row.target_kind, row.target_id]
		if unlocked.has(key):
			continue
		unlocked[key] = true
		if emit_events:
			feature_unlocked.emit(StringName(row.target_kind), StringName(row.target_id), StringName(row.quest_id))
	if emit_events and previous_cap != lumi_cap:
		lumi_tier_changed.emit(lumi_cap)
	if emit_events:
		progression_changed.emit()

func _met(row: Dictionary) -> bool:
	var planet := String(row.planet_id)
	var memory := String(row.memory_id)
	var memory_met := memory.is_empty() or restored_faded.has(memory)
	if memory == "first_fragment":
		memory_met = first_fragment_acquired
	return (planet.is_empty() or visited.has(planet)) and memory_met
