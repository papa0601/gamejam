extends Node

signal signals_changed
signal pickup_changed(encounter_id: int)
signal material_recovered(id: String, amount: int)
signal detector_changed

const Config = preload("res://01 script/Core/encounter_config.gd")
var config: Config = preload("res://03 data/config/encounters.tres")
var _ports: Dictionary = {}
var _segments: Array[PackedVector2Array] = []
var _signals: Dictionary = {}
var _materials: Dictionary = {}
var detector_unlocked := false
var detector_active := false
var _detector_elapsed := 0.0
var _next_id := 1
var _next_spawn := 0.0
var _pickup_id := 0
var _pickup_remaining := 0.0
var _encounter_offered := false
var _player: PlayerState

func initialize(player: PlayerState) -> void:
	_player = player
	_schedule_spawn()

## 기존 주박점과 연결되는 배치 가능 선분을 추가합니다.
func add_port(id: StringName, point: Vector2) -> void:
	if _ports.has(id):
		return
	for other: Vector2 in _ports.values():
		if point.distance_to(other) > config.port_clearance * 2.0:
			var inset := (other - point).normalized() * config.port_clearance
			_segments.append(PackedVector2Array([point + inset, other - inset]))
	_ports[id] = point
	if config.seed_first_signal and _next_id == 1 and not _segments.is_empty():
		_spawn_signal()

func detected_positions(origin: Vector2) -> Array[Vector2]:
	var result: Array[Vector2] = []
	if not detector_active:
		return result
	for point: Vector2 in _signals.values():
		if origin.distance_squared_to(point) <= config.detector_radius * config.detector_radius:
			result.append(point)
	return result

func unlock_detector() -> void:
	if not detector_unlocked:
		detector_unlocked = true
		detector_changed.emit()

func toggle_detector() -> void:
	if not detector_unlocked:
		return
	if detector_active:
		_disable_detector()
	elif _player.try_spend_ether(config.detector_ether_per_second):
		detector_active = true
		detector_changed.emit()

func _disable_detector() -> void:
	detector_active = false
	_detector_elapsed = 0.0
	detector_changed.emit()

func begin_travel() -> void:
	_encounter_offered = false
	_close_pickup()

## 이번 이동 선분과 교차한 신호 중 먼저 접근하는 신호를 표시합니다.
func check_passage(from: Vector2, to: Vector2) -> void:
	if _encounter_offered or from.is_equal_approx(to):
		return
	var nearest_id := 0
	var nearest_distance := INF
	for id: int in _signals:
		var point: Vector2 = _signals[id]
		var hit := Geometry2D.segment_intersects_circle(from, to, point, config.encounter_radius)
		if from.distance_to(point) > config.encounter_radius and hit < 0.0:
			continue
		var along := maxf(0.0, hit)
		if along < nearest_distance:
			nearest_id = id
			nearest_distance = along
	if nearest_id != 0:
		_encounter_offered = true
		_pickup_id = nearest_id
		_pickup_remaining = config.pickup_seconds
		pickup_changed.emit(_pickup_id)

## 현재 표시 중인 물체만 회수할 수 있습니다.
func try_collect(encounter_id: int) -> void:
	if encounter_id == 0 or encounter_id != _pickup_id or not _signals.erase(encounter_id):
		return
	_close_pickup()
	var material: String = _materials[encounter_id]
	_materials.erase(encounter_id)
	_player.credit_encounter_material(config.material_reward, material)
	signals_changed.emit()
	material_recovered.emit(material, config.material_reward)

func _process(delta: float) -> void:
	if detector_active:
		_detector_elapsed += delta
		var seconds := floori(_detector_elapsed)
		if seconds > 0:
			_detector_elapsed -= seconds
			if not _player.try_spend_ether(seconds * config.detector_ether_per_second):
				_disable_detector()
	if not _segments.is_empty():
		_next_spawn -= delta
		if _next_spawn <= 0.0:
			_schedule_spawn()
			_spawn_signal()
	if _pickup_id != 0:
		_pickup_remaining -= delta
		if _pickup_remaining <= 0.0:
			_close_pickup()

func _close_pickup() -> void:
	if _pickup_id != 0:
		_pickup_id = 0
		pickup_changed.emit(0)

func _schedule_spawn() -> void:
	_next_spawn = randf_range(config.spawn_interval.x, config.spawn_interval.y)

func _spawn_signal() -> void:
	if _segments.is_empty() or _signals.size() >= config.max_signals:
		return
	for attempt in 24:
		var segment: PackedVector2Array = _segments.pick_random()
		var point := segment[0].lerp(segment[1], randf())
		if _can_place(point):
			_signals[_next_id] = point
			_materials[_next_id] = PlayerState.MATERIAL_IDS.pick_random()
			_next_id += 1
			signals_changed.emit()
			return

func _can_place(point: Vector2) -> bool:
	for port: Vector2 in _ports.values():
		if point.distance_to(port) < config.port_clearance:
			return false
	for existing: Vector2 in _signals.values():
		if point.distance_to(existing) < config.encounter_radius * 2.0:
			return false
	return true

func export_state() -> Dictionary:
	var signals: Array = []
	for id: int in _signals:
		var point: Vector2 = _signals[id]
		signals.append([id, point.x, point.y, _materials[id]])
	return {"signals": signals, "next_id": _next_id, "spawn_remaining": _next_spawn}

func import_state(state: Dictionary) -> void:
	_signals.clear()
	_materials.clear()
	_next_id = maxi(1, int(state.get("next_id", 1)))
	_next_spawn = clampf(float(state.get("spawn_remaining", _next_spawn)), 0.0, config.spawn_interval.y)
	for row in state.get("signals", []):
		if row is Array and row.size() >= 3 and _signals.size() < config.max_signals:
			var id := int(row[0])
			if id > 0:
				_signals[id] = Vector2(float(row[1]), float(row[2]))
				_materials[id] = str(row[3]) if row.size() >= 4 and PlayerState.MATERIAL_IDS.has(str(row[3])) else PlayerState.MATERIAL_IDS[(id - 1) % PlayerState.MATERIAL_IDS.size()]
				_next_id = maxi(_next_id, id + 1)
