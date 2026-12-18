extends Node

signal changed
signal opened

const ID := &"essence_facility"
const DISPLAY_NAME := "별빛 정수 시설"
const Config = preload("res://01 script/Core/essence_facility_config.gd")
var config: Config = preload("res://03 data/config/essence_facility.tres")
var parts: Array[Dictionary] = []
var levels: Dictionary = {}
var unlocked := false
var stored := 0
var _elapsed := 0.0
var _player: PlayerState
var _ship: Spaceship
var _tutorials: Array[String] = []

func initialize(player: PlayerState, ship: Spaceship) -> void:
	_player = player
	_ship = ship
	parts = CsvReader.read_rows(config.parts_table)

## 첫 개방 때 네 파츠의 1레벨을 지급합니다.
func unlock() -> void:
	if unlocked:
		return
	unlocked = true
	for part in parts:
		levels[part.id] = maxi(1, level(part))
	changed.emit()
	opened.emit()

func is_docked() -> bool:
	return unlocked and not _ship.is_travelling and _ship.galactic_position.is_equal_approx(config.position)

func level(part: Dictionary) -> int:
	return int(levels.get(part.id, 0))

func upgrade_cost(part: Dictionary) -> int:
	return int(part.cost_step) * level(part)

func capacity() -> int:
	return _total_effect("storage")

func production() -> int:
	return _total_effect("production")

func _total_effect(effect: String) -> int:
	var total := 0
	for part in parts:
		if part.effect == effect:
			total += _part_effect(part, level(part))
	return total

func _part_effect(part: Dictionary, part_level: int) -> int:
	return int(part.base_amount) + int(part.amount_per_level) * (part_level - 1) if part_level > 0 else 0

## 주박 중에 해당 파츠에 지정된 재료로 한 단계 올립니다.
func try_upgrade(index: int) -> bool:
	if not is_docked() or index < 0 or index >= parts.size():
		return false
	var part := parts[index]
	if level(part) >= int(part.max_level) or not _player.try_spend_encounter_material(part.material, upgrade_cost(part)):
		return false
	levels[part.id] = level(part) + 1
	changed.emit()
	return true

## 개방된 시설 파츠의 레벨을 설정합니다. 변경할 수 없으면 사유를 반환합니다.
func debug_set_part_level(part_id: StringName, new_level: int) -> String:
	if not OS.is_debug_build() or not unlocked:
		return "별빛 정수 시설의 항로를 먼저 개방하세요."
	for part in parts:
		if part.id != String(part_id):
			continue
		if new_level < 1 or new_level > int(part.max_level):
			return "1~%d 사이의 레벨을 입력하세요." % int(part.max_level)
		if part.effect == "storage" and stored > capacity() - _part_effect(part, level(part)) + _part_effect(part, new_level):
			return "시설의 별빛 정수를 먼저 수령하세요."
		if new_level != level(part):
			levels[part.id] = new_level
			changed.emit()
		return ""
	return "설정할 수 없는 시설 파츠입니다."

## 시설 저장고의 정수를 우주선으로 옮깁니다.
func collect() -> int:
	if not is_docked() or stored <= 0:
		return 0
	var amount := stored
	stored = 0
	_player.credit_star_essence(amount)
	changed.emit()
	return amount

func _process(delta: float) -> void:
	if not unlocked:
		return
	_elapsed += delta
	var cycles := floori(_elapsed / config.production_period)
	if cycles > 0:
		_elapsed = fmod(_elapsed, config.production_period)
		stored = mini(capacity(), stored + cycles * production())
		changed.emit()

func tutorial_completed(id: StringName) -> bool:
	return _tutorials.has(String(id))

func complete_tutorial(id: StringName) -> void:
	if not tutorial_completed(id):
		_tutorials.append(String(id))
		changed.emit()

func export_state() -> Dictionary:
	return {"levels": levels.duplicate(), "stored": stored, "elapsed": _elapsed, "tutorials": _tutorials.duplicate()}

func import_state(state: Dictionary) -> void:
	var saved_levels: Dictionary = state.get("levels", {})
	for part in parts:
		levels[part.id] = clampi(int(saved_levels.get(part.id, 0)), 0, int(part.max_level))
	stored = clampi(int(state.get("stored", 0)), 0, capacity())
	_elapsed = clampf(float(state.get("elapsed", 0)), 0.0, config.production_period)
	_tutorials.assign(state.get("tutorials", []))
