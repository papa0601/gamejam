class_name MemorySystem
extends Node

## 기억 도메인의 진행 상태와 규칙을 소유합니다.
## UI와 지도는 상태를 직접 수정하지 않고 신호를 구독하거나 공개 명령을 호출합니다.
signal current_planet_changed(planet: CsvPlanetData)
signal exploration_changed(planet: CsvPlanetData, value, minimum, maximum)
signal memory_piece_dropped(piece: MemoryPiece, planet: CsvPlanetData)
signal fragment_respawn_accelerated(planet: CsvPlanetData, remaining_seconds: float)
signal memory_detection_changed(planet: CsvPlanetData, detected_kind: String)
signal restoration_updated(piece: MemoryPiece, current: int, required: int)
signal memory_restored(piece: MemoryPiece)
signal color_energy_rewarded(piece: MemoryPiece, reward: Dictionary)
signal trajectory_recorded(from_planet: CsvPlanetData, next_planet: CsvPlanetData)
signal planet_navigation_changed(planet: CsvPlanetData, unlocked: bool)

@export var exploration_grade_values: PackedFloat32Array = PackedFloat32Array([0.5, 1.0, 2.0, 4.0])
@export var exploration_variance_range: Vector2 = Vector2(0.85, 1.15)
@export_range(1, 999, 1) var star_essence_cost_base: int = 1
@export_range(0, 999, 1) var star_essence_cost_per_level: int = 1
@export var balance_config: MemorySystemConfig = preload("res://03 data/config/memory_system.tres")
@export var fragment_respawn_interval_range: Vector2 = Vector2(60.0, 120.0)

var current_planet: CsvPlanetData
var player_state: PlayerState
var lumi_system: LumiSystem
var planet_order: Array[CsvPlanetData] = []
var planet_states: Dictionary = {}
var navigation_unlocks: Dictionary = {}
var inventory: Array[MemoryPiece] = []
var restored_archive: Dictionary = {}
var elapsed_time := 0.0
var starter_color_energy_granted := false

func _ready() -> void:
	_apply_balance_config(balance_config)

func _process(delta: float) -> void:
	elapsed_time += delta
	for planet in planet_order:
		var state := _ensure_planet_state(planet)
		if not bool(state.faded_memory_restored) or bool(state.fragment_detected) or float(state.next_fragment_respawn_time) < 0.0 or float(state.next_fragment_respawn_time) > elapsed_time:
			continue
		state.fragment_detected = true
		state.next_fragment_respawn_time = -1.0
		memory_detection_changed.emit(planet, "fragment")

## 정적 행성 정의와 지갑을 연결하고 시작 좌표에서 가장 가까운 행성을 해금합니다.
func initialize(planets: Array[CsvPlanetData], state: PlayerState, starting_position: Vector2) -> void:
	player_state = state
	planet_order.assign(planets)
	for planet in planet_order:
		_ensure_planet_state(planet)
		navigation_unlocks[planet.planet_id] = false
	if planet_order.is_empty():
		return
	set_current_planet(_closest_planet(starting_position))
	_set_navigation_unlocked(current_planet, true)

func bind_lumi_system(system: LumiSystem) -> void:
	lumi_system = system

func set_current_planet(planet: CsvPlanetData) -> void:
	if planet == null:
		return
	current_planet = planet
	var state := _ensure_planet_state(planet)
	current_planet_changed.emit(planet)
	exploration_changed.emit(planet, state.exploration, 0, planet.get_exploration_target())

func record_ether_generated(amount) -> void:
	if current_planet == null or EconomyNumber.compare(amount, 0) <= 0:
		return
	# 생성 이벤트 한 번에 등급을 한 번 뽑고 생성된 에테르 전량에 적용합니다.
	var state := _ensure_planet_state(current_planet)
	var maximum = current_planet.get_exploration_target()
	var gain = EconomyNumber.multiply(amount, _roll_exploration_gain(), false)
	state.exploration = EconomyNumber.minimum(maximum, EconomyNumber.add(state.exploration, gain, false))
	exploration_changed.emit(current_planet, state.exploration, 0, maximum)
	if EconomyNumber.compare(state.exploration, maximum) >= 0:
		_complete_exploration(current_planet, state)

## 현재 행성의 탐사를 완료해 정상 드롭을 처리합니다.
func debug_complete_exploration() -> bool:
	if not OS.is_debug_build() or current_planet == null or get_detected_memory_kind(current_planet).is_empty():
		return false
	_debug_finish_exploration(current_planet)
	return true

## 앞선 빛바랜 기억을 순서대로 복원해 대상 행성까지의 항로를 엽니다.
func debug_open_route(target: CsvPlanetData) -> bool:
	if not OS.is_debug_build() or not planet_order.has(target):
		return false
	if is_planet_navigation_unlocked(target):
		return true
	for index in range(1, planet_order.find(target) + 1):
		if is_planet_navigation_unlocked(planet_order[index]):
			continue
		var previous := planet_order[index - 1]
		if not is_planet_navigation_unlocked(previous):
			return false
		if get_detected_memory_kind(previous) == "faded":
			_debug_finish_exploration(previous)
		var faded: MemoryPiece
		for piece in inventory:
			if piece.is_faded and piece.source == previous.planet_memory_fragment:
				faded = piece
				break
		if not debug_restore_memory(faded):
			return false
	return is_planet_navigation_unlocked(target)

## 보유한 기억의 비용만 생략하고 보상과 복원 완료 처리를 공유합니다.
func debug_restore_memory(piece: MemoryPiece) -> bool:
	if not OS.is_debug_build() or piece == null or piece.restored or not inventory.has(piece):
		return false
	_update_restoration(piece, maxi(0, piece.restoration_requirement - piece.restoration))
	return true

func attempt_restoration(piece: MemoryPiece) -> bool:
	if piece == null or piece.restored or player_state == null:
		return false
	if piece.is_faded:
		if not piece.color_energy_paid and not player_state.try_spend_color_energy(piece.color_energy_cost):
			return false
		piece.color_energy_paid = true
	else:
		if not player_state.try_spend_star_essence(piece.star_essence_cost_per_attempt):
			return false
	var gain := 1 if piece.is_faded else lumi_system.get_restoration_gain() if lumi_system != null else randi_range(10, 50)
	_update_restoration(piece, gain)
	return true

func _update_restoration(piece: MemoryPiece, gain: int) -> void:
	piece.restoration += gain
	var required := piece.restoration_requirement
	restoration_updated.emit(piece, piece.restoration, required)
	if piece.restoration < required:
		return
	piece.restored = true
	if piece.is_faded:
		_mark_faded_memory_restored(piece)
	else:
		_grant_color_energy(piece)
	if inventory.has(piece):
		inventory.erase(piece)
		_increment_archive(restored_archive, String(piece.source.fragment_id), piece.level, piece.is_faded, 1)
	memory_restored.emit(piece)

func get_detected_memory_kind(planet: CsvPlanetData) -> String:
	# 잠긴 행성은 아직 방문·탐사할 수 없으므로 지도 탐지 배지를 표시하지 않습니다.
	if not is_planet_navigation_unlocked(planet):
		return ""
	var state := _ensure_planet_state(planet)
	if not bool(state.faded_memory_dropped):
		return "faded"
	return "fragment" if bool(state.fragment_detected) else ""

func is_planet_navigation_unlocked(planet: CsvPlanetData) -> bool:
	return bool(navigation_unlocks.get(planet.planet_id, false))

func get_exploration(planet: CsvPlanetData):
	return _ensure_planet_state(planet).exploration

func get_planet_state(planet: CsvPlanetData) -> Dictionary:
	return _ensure_planet_state(planet).duplicate()

## 도감은 정적 정의와 실제 획득 기록을 비교하며, 복원 완료본도 레벨별로 유지합니다.
func get_discovered_levels(source_id: StringName, faded: bool) -> PackedInt32Array:
	var levels := {}
	for piece in inventory:
		if piece.source != null and piece.source.fragment_id == source_id and piece.is_faded == faded:
			levels[piece.level] = true
	var group: Dictionary = restored_archive.get("faded" if faded else "fragment", {})
	var archived: Dictionary = group.get(String(source_id), {})
	for level_text in archived:
		levels[int(level_text)] = true
	var result := PackedInt32Array()
	for level in levels:
		result.append(int(level))
	result.sort()
	return result

func get_restored_count(source_id: StringName, level: int, faded: bool) -> int:
	var group: Dictionary = restored_archive.get("faded" if faded else "fragment", {})
	var archived: Dictionary = group.get(String(source_id), {})
	var count := int(archived.get(str(level), 0))
	for piece in inventory:
		if piece.restored and piece.source != null and piece.source.fragment_id == source_id and piece.level == level and piece.is_faded == faded:
			count += 1
	return count

func get_restored_entries(faded: bool) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for planet in planet_order:
		if faded:
			_append_restored_entries(entries, planet.planet_memory_fragment, true)
		else:
			for fragment in planet.memory_fragment_drops:
				_append_restored_entries(entries, fragment, false)
	return entries

func make_restored_preview(source: MemoryFragmentData, level: int, faded: bool) -> MemoryPiece:
	var piece := MemoryPiece.from_faded(source as FadedMemoryData) if faded else MemoryPiece.from_fragment(source, level)
	_configure_piece(piece)
	piece.restoration = piece.restoration_requirement
	piece.color_energy_paid = faded
	piece.color_energy_rewarded = not faded
	piece.restored = true
	return piece

func export_state() -> Dictionary:
	var saved_planets := {}
	for planet in planet_order:
		var state := _ensure_planet_state(planet).duplicate()
		var next_time := float(state.get("next_fragment_respawn_time", -1.0))
		state.next_fragment_respawn_remaining = maxf(0.0, next_time - elapsed_time) if next_time >= 0.0 else -1.0
		state.erase("next_fragment_respawn_time")
		saved_planets[planet.planet_id] = state
	var saved_active: Array[Array] = []
	var saved_restored := restored_archive.duplicate(true)
	for piece in inventory:
		if piece.source == null:
			continue
		if piece.restored:
			_increment_archive(saved_restored, String(piece.source.fragment_id), piece.level, piece.is_faded, 1)
			continue
		var flags := int(piece.is_faded) | (int(piece.color_energy_paid) << 1) | (int(piece.color_energy_rewarded) << 2)
		saved_active.append([String(piece.source.fragment_id), piece.level, piece.restoration, flags])
	return {
		"planets": saved_planets,
		"active": saved_active,
		"restored": saved_restored,
		"navigation_unlocks": navigation_unlocks.duplicate(),
		"starter_color_energy_granted": starter_color_energy_granted,
		"current_planet_id": current_planet.planet_id if current_planet != null else &"",
	}

func import_state(state: Dictionary) -> void:
	var saved_planets: Dictionary = state.get("planets", {})
	for index in planet_order.size():
		var planet := planet_order[index]
		var saved: Dictionary = saved_planets.get(planet.planet_id, {})
		if saved.is_empty():
			continue
		var target := _ensure_planet_state(planet)
		target.exploration = EconomyNumber.minimum(planet.get_exploration_target(), EconomyNumber.from_save(saved.get("exploration", target.exploration), false))
		target.faded_memory_dropped = bool(saved.get("faded_memory_dropped", false))
		target.faded_memory_restored = bool(saved.get("faded_memory_restored", false))
		target.fragment_detected = bool(saved.get("fragment_detected", false))
		# The old save tracked acceleration for the starting planet at the root.
		var legacy_used := index == 0 and bool(state.get("first_return_respawn_shortened", false))
		target.fragment_respawn_acceleration_used = bool(saved.get("fragment_respawn_acceleration_used", legacy_used))
		var remaining := float(saved.get("next_fragment_respawn_remaining", -1.0))
		target.next_fragment_respawn_time = elapsed_time + minf(remaining, _fragment_respawn_interval(planet).y) if remaining >= 0.0 else -1.0
	var saved_unlocks: Dictionary = state.get("navigation_unlocks", {})
	for planet in planet_order:
		navigation_unlocks[planet.planet_id] = bool(saved_unlocks.get(planet.planet_id, navigation_unlocks.get(planet.planet_id, false)))
	starter_color_energy_granted = bool(state.get("starter_color_energy_granted", starter_color_energy_granted))
	inventory.clear()
	restored_archive.clear()
	if state.has("inventory"):
		_import_legacy_inventory(state.get("inventory", []))
	else:
		_import_active(state.get("active", []))
		_import_restored(state.get("restored", {}))
	var saved_current_planet := _find_planet(StringName(state.get("current_planet_id", "")))
	if saved_current_planet != null:
		set_current_planet(saved_current_planet)
	elif current_planet != null:
		set_current_planet(current_planet)
	for planet in planet_order:
		planet_navigation_changed.emit(planet, is_planet_navigation_unlocked(planet))

func _append_restored_entries(entries: Array[Dictionary], source: MemoryFragmentData, faded: bool) -> void:
	if source == null:
		return
	for level in get_discovered_levels(source.fragment_id, faded):
		var count := get_restored_count(source.fragment_id, level, faded)
		if count > 0:
			entries.append({"source": source, "level": level, "count": count})

func _increment_archive(target: Dictionary, source_id: String, level: int, faded: bool, count: int) -> void:
	if source_id.is_empty() or level < 1 or count < 1:
		return
	var kind := "faded" if faded else "fragment"
	var group: Dictionary = target.get(kind, {})
	var levels: Dictionary = group.get(source_id, {})
	levels[str(level)] = int(levels.get(str(level), 0)) + count
	group[source_id] = levels
	target[kind] = group

func _import_legacy_inventory(value: Variant) -> void:
	if not value is Array:
		return
	for saved_piece in value:
		if not saved_piece is Dictionary:
			continue
		var faded := bool(saved_piece.get("is_faded", false))
		var source := _find_piece_source(StringName(saved_piece.get("source_id", "")), faded)
		if source == null:
			continue
		var piece := MemoryPiece.from_faded(source as FadedMemoryData) if faded else MemoryPiece.from_fragment(source, maxi(1, int(saved_piece.get("level", 1))))
		_configure_piece(piece)
		if bool(saved_piece.get("restored", false)):
			_increment_archive(restored_archive, String(source.fragment_id), piece.level, faded, 1)
			continue
		piece.restoration = maxi(0, int(saved_piece.get("restoration", 0)))
		piece.color_energy_paid = bool(saved_piece.get("color_energy_paid", false))
		piece.color_energy_rewarded = bool(saved_piece.get("color_energy_rewarded", false))
		inventory.append(piece)

func _import_active(value: Variant) -> void:
	if not value is Array:
		return
	for row in value:
		if not row is Array or row.size() < 4:
			continue
		var flags := int(row[3])
		var faded := (flags & 1) != 0
		var source := _find_piece_source(StringName(row[0]), faded)
		if source == null:
			continue
		var piece := MemoryPiece.from_faded(source as FadedMemoryData) if faded else MemoryPiece.from_fragment(source, maxi(1, int(row[1])))
		_configure_piece(piece)
		piece.restoration = maxi(0, int(row[2]))
		piece.color_energy_paid = (flags & 2) != 0
		piece.color_energy_rewarded = (flags & 4) != 0
		inventory.append(piece)

func _import_restored(value: Variant) -> void:
	if not value is Dictionary:
		return
	for kind in ["faded", "fragment"]:
		var group = value.get(kind, {})
		if not group is Dictionary:
			continue
		for source_id in group:
			var source := _find_piece_source(StringName(source_id), kind == "faded")
			var levels = group[source_id]
			if source == null or not levels is Dictionary:
				continue
			for level_text in levels:
				_increment_archive(restored_archive, String(source_id), int(level_text), kind == "faded", int(levels[level_text]))

func _debug_finish_exploration(planet: CsvPlanetData) -> void:
	var state := _ensure_planet_state(planet)
	var maximum = planet.get_exploration_target()
	state.exploration = maximum
	exploration_changed.emit(planet, maximum, 0, maximum)
	_complete_exploration(planet, state)

func _complete_exploration(planet: CsvPlanetData, state: Dictionary) -> void:
	_drop_for_completed_exploration(planet, state)
	state.exploration = 0
	exploration_changed.emit(planet, 0, 0, planet.get_exploration_target())

func _drop_for_completed_exploration(planet: CsvPlanetData, state: Dictionary) -> void:
	var piece: MemoryPiece
	var accelerated_planet: CsvPlanetData
	if not bool(state.faded_memory_dropped) and planet.planet_memory_fragment:
		piece = MemoryPiece.from_faded(planet.planet_memory_fragment)
		state.faded_memory_dropped = true
		memory_detection_changed.emit(planet, "")
	elif bool(state.fragment_detected):
		piece = _create_regular_fragment(planet)
		if piece == null:
			return
		state.fragment_detected = false
		if _schedule_fragment_respawn(state, planet):
			accelerated_planet = planet
		memory_detection_changed.emit(planet, "")
	else:
		return
	_configure_piece(piece)
	inventory.append(piece)
	if piece.is_faded:
		var index := planet_order.find(planet)
		if index > 0 and _shorten_pending_fragment_respawn(planet_order[index - 1]):
			accelerated_planet = planet_order[index - 1]
	memory_piece_dropped.emit(piece, planet)
	if accelerated_planet != null:
		fragment_respawn_accelerated.emit(accelerated_planet, maxf(0.0, float(_ensure_planet_state(accelerated_planet).next_fragment_respawn_time) - elapsed_time))

func _create_regular_fragment(planet: CsvPlanetData) -> MemoryPiece:
	if planet.memory_fragment_drops.is_empty():
		return null
	var definition: MemoryFragmentData = planet.memory_fragment_drops.pick_random()
	return MemoryPiece.from_fragment(definition, _roll_memory_fragment_level(planet))

func _configure_piece(piece: MemoryPiece) -> void:
	piece.restoration_requirement = 1 if piece.is_faded else maxi(1, roundi(float(piece.source.base_restoration_requirement) * piece.level / piece.source.base_level))
	piece.star_essence_cost_per_attempt = 0 if piece.is_faded else star_essence_cost_base + max(0, piece.level - 1) * star_essence_cost_per_level

func _grant_color_energy(piece: MemoryPiece) -> void:
	if piece.color_energy_rewarded:
		return
	piece.color_energy_rewarded = true
	if player_state.credit_color_energy(piece.color_energy_reward):
		color_energy_rewarded.emit(piece, piece.color_energy_reward.duplicate())

func _mark_faded_memory_restored(piece: MemoryPiece) -> void:
	for planet in planet_order:
		if planet.planet_memory_fragment != piece.source:
			continue
		var state := _ensure_planet_state(planet)
		state.faded_memory_restored = true
		if _schedule_fragment_respawn(state, planet):
			fragment_respawn_accelerated.emit(planet, maxf(0.0, float(state.next_fragment_respawn_time) - elapsed_time))
		var next_planet := _next_planet(planet)
		if next_planet != null:
			_set_navigation_unlocked(next_planet, true)
			trajectory_recorded.emit(planet, next_planet)
		return

## 유효한 저장이 없는 새 게임에서만 조립자가 호출합니다.
func grant_starter_color_energy() -> void:
	if starter_color_energy_granted or player_state == null or current_planet == null:
		return
	var has_energy := false
	for amount in player_state.color_energy.values():
		if int(amount) > 0:
			has_energy = true
			break
	if has_energy or current_planet.planet_memory_fragment == null:
		return
	player_state.credit_color_energy(current_planet.planet_memory_fragment.restoration_color_energy_cost)
	starter_color_energy_granted = true

func _set_navigation_unlocked(planet: CsvPlanetData, unlocked: bool) -> void:
	if planet == null or bool(navigation_unlocks.get(planet.planet_id, false)) == unlocked:
		return
	navigation_unlocks[planet.planet_id] = unlocked
	planet_navigation_changed.emit(planet, unlocked)

func _roll_exploration_gain() -> float:
	if exploration_grade_values.is_empty():
		return 1.0
	var grade_index := lumi_system.get_grade_index() if lumi_system != null else randi() % exploration_grade_values.size()
	var grade := exploration_grade_values[mini(grade_index, exploration_grade_values.size() - 1)]
	var lower := minf(exploration_variance_range.x, exploration_variance_range.y)
	var upper := maxf(exploration_variance_range.x, exploration_variance_range.y)
	return maxf(0.0, float(grade) * randf_range(lower, upper))

func _roll_memory_fragment_level(planet: CsvPlanetData) -> int:
	var current_level := planet.planet_memory_fragment.fixed_level if planet.planet_memory_fragment else 1
	var previous := _previous_planet(planet)
	var previous_level := previous.planet_memory_fragment.fixed_level if previous and previous.planet_memory_fragment else current_level
	return randi_range(mini(previous_level, current_level), maxi(previous_level, current_level))

func _previous_planet(planet: CsvPlanetData) -> CsvPlanetData:
	var index := planet_order.find(planet)
	return planet_order[index - 1] if index > 0 else planet

func _next_planet(planet: CsvPlanetData) -> CsvPlanetData:
	var index := planet_order.find(planet)
	return planet_order[index + 1] if index >= 0 and index + 1 < planet_order.size() else null

func _closest_planet(position: Vector2) -> CsvPlanetData:
	var closest := planet_order[0]
	for planet in planet_order:
		if position.distance_squared_to(planet.galactic_position) < position.distance_squared_to(closest.galactic_position):
			closest = planet
	return closest

func _find_planet(planet_id: StringName) -> CsvPlanetData:
	for planet in planet_order:
		if planet.planet_id == planet_id:
			return planet
	return null

func _find_piece_source(source_id: StringName, is_faded: bool) -> MemoryFragmentData:
	for planet in planet_order:
		if is_faded and planet.planet_memory_fragment != null and planet.planet_memory_fragment.fragment_id == source_id:
			return planet.planet_memory_fragment
		for fragment in planet.memory_fragment_drops:
			if not is_faded and fragment.fragment_id == source_id:
				return fragment
	return null

func _ensure_planet_state(planet: CsvPlanetData) -> Dictionary:
	var planet_id := planet.planet_id
	if not planet_states.has(planet_id):
		planet_states[planet_id] = {
			"exploration": 0,
			"faded_memory_dropped": false,
			"faded_memory_restored": false,
			"fragment_detected": false,
			"next_fragment_respawn_time": -1.0,
			"fragment_respawn_acceleration_used": false,
		}
	return planet_states[planet_id]

func _schedule_fragment_respawn(state: Dictionary, planet: CsvPlanetData) -> bool:
	var interval := _fragment_respawn_interval(planet)
	var next_planet := _next_planet(planet)
	var shortened := _can_accelerate_fragment_respawn(planet, state) and (next_planet == null or bool(_ensure_planet_state(next_planet).faded_memory_dropped))
	if shortened:
		interval = balance_config.accelerated_fragment_respawn_interval_range
		state.fragment_respawn_acceleration_used = true
	var minimum := minf(interval.x, interval.y)
	var maximum := maxf(interval.x, interval.y)
	state.next_fragment_respawn_time = elapsed_time + randf_range(maxf(0.1, minimum), maxf(0.1, maximum))
	return shortened

func _fragment_respawn_interval(planet: CsvPlanetData) -> Vector2:
	return planet.fragment_respawn_interval_range if planet.fragment_respawn_interval_range != Vector2.ZERO else fragment_respawn_interval_range

func _can_accelerate_fragment_respawn(planet: CsvPlanetData, state: Dictionary) -> bool:
	return planet.fragment_respawn_acceleration_enabled and not bool(state.fragment_respawn_acceleration_used) and balance_config != null

## 다음 행성의 첫 빛바랜 기억을 획득하면 앞 행성의 대기 중인 재탐지를 앞당깁니다.
func _shorten_pending_fragment_respawn(planet: CsvPlanetData) -> bool:
	var state := _ensure_planet_state(planet)
	if not _can_accelerate_fragment_respawn(planet, state) or not bool(state.faded_memory_restored) or bool(state.fragment_detected):
		return false
	var due := float(state.next_fragment_respawn_time)
	if due <= elapsed_time:
		return false
	var interval := balance_config.accelerated_fragment_respawn_interval_range
	var shortened_due := elapsed_time + randf_range(minf(interval.x, interval.y), maxf(interval.x, interval.y))
	if shortened_due >= due:
		return false
	state.next_fragment_respawn_time = shortened_due
	state.fragment_respawn_acceleration_used = true
	return true

func _apply_balance_config(config: MemorySystemConfig) -> void:
	if config == null or not config.is_valid_definition():
		push_error("기억 시스템 설정이 유효하지 않습니다.")
		return
	exploration_grade_values = config.exploration_grade_values
	exploration_variance_range = config.exploration_variance_range
	star_essence_cost_base = config.star_essence_cost_base
	star_essence_cost_per_level = config.star_essence_cost_per_level
	fragment_respawn_interval_range = config.fragment_respawn_interval_range
