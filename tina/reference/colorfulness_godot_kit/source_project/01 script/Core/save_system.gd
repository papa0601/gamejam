class_name SaveSystem
extends Node

## 단일 자동 저장은 도메인 상태를 모으고, 복원은 각 시스템의 import_state에 위임합니다.
signal save_loaded(found_valid_save: bool)
signal save_completed
signal save_failed(reason: String)

const SCHEMA_VERSION := 3
const MAP_LAYOUT_VERSION := 3
const DEFAULT_SAVE_PATH := "user://autosave.json"

@export var save_path := DEFAULT_SAVE_PATH
@export var save_delay_seconds := 0.5

var player_state: PlayerState
var essence_controller: EssenceController
var memory_system: MemorySystem
var upgrade_system: SpaceshipUpgradeSystem
var parts_system: SpaceshipPartsSystem
var lumi_system: LumiSystem
var navigation_system: NavigationSystem
var spaceship: Spaceship
var save_timer: Timer
var is_ready := false
var skin_selection: SkinSelectionState
var needs_schema_upgrade := false
var progression_system: ProgressionSystem
var quest_system: QuestSystem

## 저장 대상 시스템 등록표입니다. 각 항목은 {key, node}이며 export_state/import_state 계약을 가집니다.
## 새 시스템을 저장에 포함하려면 register() 호출만 추가하면 되고, 이 파일은 수정하지 않습니다.
var _entries: Array[Dictionary] = []

func _ready() -> void:
	save_timer = Timer.new()
	save_timer.one_shot = true
	add_child(save_timer)
	save_timer.timeout.connect(save_now)

func initialize(player: PlayerState, essence: EssenceController, memory: MemorySystem, upgrades: SpaceshipUpgradeSystem, parts: SpaceshipPartsSystem, lumi: LumiSystem, navigation: NavigationSystem, ship: Spaceship) -> void:
	player_state = player
	essence_controller = essence
	memory_system = memory
	upgrade_system = upgrades
	parts_system = parts
	lumi_system = lumi
	navigation_system = navigation
	spaceship = ship
	# parts는 upgrades의 레벨 상한(합성장치 보너스)을 먼저 반영해야 하므로 upgrades보다 앞선다.
	register("parts", parts_system)
	register("upgrades", upgrade_system)
	register("lumi", lumi_system)
	register("player", player_state)
	register("essence", essence_controller)
	register("memory", memory_system)

## key는 저장 JSON 최상위 필드명과 같습니다. node는 export_state()/import_state()를 구현해야 합니다.
func register(key: String, node: Node) -> void:
	if node == null or not (node.has_method("export_state") and node.has_method("import_state")):
		push_error("Saveable 계약 누락: %s" % key)
		return
	for entry in _entries:
		if entry.key == key:
			entry.node = node
			return
	_entries.append({"key": key, "node": node})

func load_from_disk() -> bool:
	if not FileAccess.file_exists(save_path):
		save_loaded.emit(false)
		return false
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		save_failed.emit("저장 파일을 열 수 없습니다.")
		return false
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK or not json.data is Dictionary:
		_backup_invalid_save()
		save_failed.emit("저장 파일 형식이 올바르지 않습니다.")
		return false
	var payload: Dictionary = json.data
	var saved_version := int(payload.get("schema_version", -1))
	if saved_version < 1 or saved_version > SCHEMA_VERSION:
		_backup_invalid_save()
		save_failed.emit("지원하지 않는 저장 버전입니다.")
		return false
	needs_schema_upgrade = saved_version < SCHEMA_VERSION
	_apply_payload(payload)
	if saved_version < 3 and progression_system != null and quest_system != null:
		progression_system.import_legacy(memory_system, upgrade_system, parts_system, lumi_system)
		quest_system.import_legacy(progression_system)
	if quest_system != null and quest_system.resume_completed():
		needs_schema_upgrade = true
	save_loaded.emit(true)
	return true

func begin_auto_save() -> void:
	if is_ready:
		return
	is_ready = true
	player_state.ether_changed.connect(request_save)
	player_state.star_essence_changed.connect(request_save)
	player_state.color_energy_changed.connect(request_save)
	essence_controller.cohesion_changed.connect(request_save)
	essence_controller.essence_collection_started.connect(func(_timer: Timer) -> void: request_save())
	memory_system.memory_piece_dropped.connect(func(_piece: MemoryPiece, _planet: CsvPlanetData) -> void: request_save())
	memory_system.restoration_updated.connect(func(_piece: MemoryPiece, _current: int, _required: int) -> void: request_save())
	memory_system.memory_restored.connect(func(_piece: MemoryPiece) -> void: request_save())
	memory_system.planet_navigation_changed.connect(func(_planet: CsvPlanetData, _unlocked: bool) -> void: request_save())
	upgrade_system.upgrades_changed.connect(request_save)
	parts_system.parts_changed.connect(request_save)
	lumi_system.lumi_changed.connect(request_save)
	spaceship.galactic_position_changed.connect(func(_position: Vector2) -> void: request_save())
	if progression_system != null:
		progression_system.progression_changed.connect(request_save)
	if quest_system != null:
		quest_system.quest_progress_changed.connect(func(_id: StringName, _step: int) -> void: request_save())
		quest_system.quest_reward_claimed.connect(func(_id: StringName, _kind: StringName, _amount: int) -> void: request_save())
		quest_system.guidance_changed.connect(request_save)
	if needs_schema_upgrade:
		request_save()

func request_save(_first = null, _second = null) -> void:
	if not is_ready or save_timer == null:
		return
	save_timer.start(maxf(0.0, save_delay_seconds))

func save_now() -> bool:
	if not is_ready:
		return false
	if quest_system != null and quest_system.is_reward_claim_in_progress():
		request_save()
		return false
	var temporary_path := save_path + ".tmp"
	var file := FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		save_failed.emit("자동 저장 파일을 쓸 수 없습니다.")
		return false
	file.store_string(JSON.stringify(_build_payload()))
	file.flush()
	file.close()
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary_path), ProjectSettings.globalize_path(save_path)) != OK:
		save_failed.emit("자동 저장 파일을 교체할 수 없습니다.")
		return false
	needs_schema_upgrade = false
	save_completed.emit()
	return true

func _exit_tree() -> void:
	if is_ready:
		save_now()

## 등록된 각 시스템의 export_state()를 모아 저장 JSON을 조립합니다. 새 시스템은 register()로만 추가됩니다.
func _build_payload() -> Dictionary:
	var payload := {
		"schema_version": SCHEMA_VERSION,
		"map_layout_version": MAP_LAYOUT_VERSION,
		"skin_selection": skin_selection.export_state() if skin_selection != null else {},
		# spaceship 좌표는 export_state/import_state 계약이 없는 단일 값이라 예외로 직접 조립합니다.
		"spaceship": {"galactic_position": [spaceship.galactic_position.x, spaceship.galactic_position.y]},
	}
	for entry in _entries:
		payload[entry.key] = entry.node.export_state()
	return payload

## register() 순서(parts→upgrades→lumi→player→essence→memory)를 그대로 따릅니다.
## memory는 spaceship 정지 처리 뒤에 복원해야 하므로 순회에서 건너뛰고 마지막에 별도 호출합니다.
func _apply_payload(payload: Dictionary) -> void:
	if skin_selection != null:
		var saved_skins = payload.get("skin_selection", {})
		skin_selection.import_state(saved_skins if saved_skins is Dictionary else {})
	for entry in _entries:
		if entry.key == "memory" or entry.key == "progression" or entry.key == "quests":
			continue
		entry.node.import_state(payload.get(entry.key, {}))
	var position = payload.get("spaceship", {}).get("galactic_position", [])
	if position is Array and position.size() == 2:
		spaceship.galactic_position = Vector2(float(position[0]), float(position[1]))
	spaceship.stop_travel()
	navigation_system.active_session = null
	memory_system.import_state(payload.get("memory", {}))
	if progression_system != null and payload.get("progression", {}) is Dictionary:
		progression_system.import_state(payload.get("progression", {}))
	if quest_system != null and payload.get("quests", {}) is Dictionary:
		quest_system.import_state(payload.get("quests", {}))
	var legacy_layout := int(payload.get("map_layout_version", 0)) < MAP_LAYOUT_VERSION
	var moved_from_previous := false
	if memory_system.current_planet != null:
		for previous_position in memory_system.current_planet.previous_galactic_positions:
			if spaceship.galactic_position.is_equal_approx(previous_position):
				spaceship.galactic_position = memory_system.current_planet.galactic_position
				needs_schema_upgrade = true
				moved_from_previous = true
				break
		# 옛 지도에서 항해 중 저장한 좌표는 현재 행성으로 되돌려 지도 밖 복원을 막습니다.
		if legacy_layout and not moved_from_previous and not spaceship.galactic_position.is_equal_approx(memory_system.current_planet.galactic_position):
			spaceship.galactic_position = memory_system.current_planet.galactic_position
	if legacy_layout:
		needs_schema_upgrade = true
	player_state.publish_snapshot()

func _backup_invalid_save() -> void:
	if FileAccess.file_exists(save_path):
		DirAccess.copy_absolute(save_path, "%s.invalid" % save_path)
