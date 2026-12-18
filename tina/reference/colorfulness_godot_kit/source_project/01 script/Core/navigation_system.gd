class_name NavigationSystem
extends Node

## 항해 경로와 실제 우주선 이동을 연결합니다.
## 전체 예상 연료는 출발 가능 여부만 확인하고, 연료는 이동 거리만큼 누적 차감합니다.

signal travel_started(destination: Vector2, fuel_cost: int)
signal travel_destination_changed(destination: Vector2, fuel_cost: int)
signal travel_rejected(destination: Vector2, fuel_cost: int)
signal travel_phase_changed(phase: int)
signal travel_progress_changed(progress: float, traveled_distance: float, planned_distance: float)
signal travel_cancelled(returned_to_origin: bool)
signal travel_completed(destination: Vector2)
signal travel_fuel_consumed(amount: int, remaining)
signal travel_fuel_depleted

@export var travel_config: TravelDefinition = preload("res://03 data/config/travel.tres")

var definition: TravelDefinition
var player_state: PlayerState
var spaceship: Spaceship
var parts_system: SpaceshipPartsSystem
var active_session: TravelSession
var reserved_fuel := 0
var _consuming_fuel := false

func initialize(state: PlayerState, travelling_spaceship: Spaceship, parts: SpaceshipPartsSystem) -> void:
	player_state = state
	spaceship = travelling_spaceship
	parts_system = parts
	definition = travel_config if travel_config != null and travel_config.is_valid_definition() else null
	if definition != null and spaceship != null:
		spaceship.travel_speed = definition.base_travel_speed
	if spaceship != null:
		if not spaceship.galactic_position_changed.is_connected(_on_spaceship_position_changed):
			spaceship.galactic_position_changed.connect(_on_spaceship_position_changed)
		if not spaceship.travel_state_changed.is_connected(_on_spaceship_travel_state_changed):
			spaceship.travel_state_changed.connect(_on_spaceship_travel_state_changed)
	if player_state != null and not player_state.ether_changed.is_connected(_on_player_ether_changed):
		player_state.ether_changed.connect(_on_player_ether_changed)

func get_fuel_cost(origin: Vector2, destination: Vector2) -> int:
	if definition == null:
		return 0
	return ceili(origin.distance_to(destination) * _fuel_rate())

func can_start_travel(destination: Vector2) -> bool:
	if definition == null or spaceship == null or player_state == null:
		return false
	if spaceship.is_travelling or is_travelling():
		return false
	return player_state.has_ether(get_fuel_cost(spaceship.galactic_position, destination))

func try_start_travel(destination: Vector2) -> bool:
	var origin := spaceship.galactic_position if spaceship != null else Vector2.ZERO
	var fuel_cost := get_fuel_cost(origin, destination)
	if not can_start_travel(destination):
		travel_rejected.emit(destination, fuel_cost)
		return false

	active_session = TravelSession.new()
	active_session.phase_changed.connect(_on_session_phase_changed)
	active_session.begin(origin, destination, definition.departure_grace_seconds, _fuel_rate())
	reserved_fuel = fuel_cost
	spaceship.start_travel(destination)
	travel_started.emit(destination, fuel_cost)
	return true

## 진행 중인 항해의 실제 이동·연료 누적은 유지하고 새 목적지까지의 남은 경로만 바꿉니다.
func try_change_destination(destination: Vector2) -> bool:
	var origin := spaceship.galactic_position if spaceship != null else Vector2.ZERO
	var fuel_cost := get_fuel_cost(origin, destination)
	if not can_change_destination(destination):
		travel_rejected.emit(destination, fuel_cost)
		return false
	active_session.redirect(origin, destination)
	reserved_fuel = fuel_cost
	spaceship.start_travel(destination)
	travel_destination_changed.emit(destination, fuel_cost)
	travel_progress_changed.emit(active_session.get_progress(), active_session.traveled_distance, active_session.planned_distance)
	return true

## 현재 항해를 취소합니다. 보호 구간 안이면 원래 행성으로 복귀합니다.
func request_cancel_travel() -> bool:
	if active_session == null or not active_session.is_active() or spaceship == null:
		return false
	var result := active_session.request_cancel()
	match result:
		TravelSession.CancelResult.RETURN_TO_ORIGIN:
			spaceship.start_travel(active_session.origin)
			return true
		TravelSession.CancelResult.STOP_IN_SPACE:
			spaceship.stop_travel()
			_finalize_cancel(false)
			return true
		_:
			return false

func is_travelling() -> bool:
	return active_session != null and active_session.is_active()

func can_cancel_travel() -> bool:
	return active_session != null and active_session.phase != TravelSession.Phase.RETURNING and active_session.is_active()

func can_change_destination(destination: Vector2) -> bool:
	if active_session == null or not active_session.is_active() or active_session.phase == TravelSession.Phase.RETURNING or spaceship == null or player_state == null:
		return false
	if spaceship.galactic_position.distance_to(destination) <= spaceship.arrival_distance or active_session.destination.distance_to(destination) <= 0.01:
		return false
	return player_state.has_ether(get_fuel_cost(spaceship.galactic_position, destination))

func get_current_phase() -> int:
	return active_session.phase if active_session != null else TravelSession.Phase.IDLE

func get_active_session() -> TravelSession:
	return active_session

func get_reserved_fuel() -> int:
	return reserved_fuel

func get_galaxy_bounds() -> Rect2:
	return definition.galaxy_bounds if definition != null else Rect2(-115.0, -80.0, 230.0, 160.0)

func get_warp_acceleration_seconds() -> float:
	return definition.warp_acceleration_seconds if definition != null else 3.0

func get_warp_deceleration_seconds() -> float:
	return definition.warp_deceleration_seconds if definition != null else 4.0

func _process(delta: float) -> void:
	if active_session != null and active_session.is_active():
		if (player_state == null or not player_state.has_ether(1)) and not _is_at_current_leg_target():
			_stop_for_fuel_depletion()
			return
		active_session.tick(delta)

func _on_session_phase_changed(phase: int) -> void:
	travel_phase_changed.emit(phase)
	if active_session != null:
		travel_progress_changed.emit(active_session.get_progress(), active_session.traveled_distance, active_session.planned_distance)

func _on_spaceship_position_changed(position: Vector2) -> void:
	if active_session == null:
		return
	var moved := active_session.update_position(position)
	if moved <= 0.0:
		return
	if player_state == null or not player_state.has_ether(1):
		_stop_for_fuel_depletion()
		return
	var charge := active_session.add_fuel_distance(moved)
	if charge > 0 and not _try_consume_fuel(charge):
		_stop_for_fuel_depletion()
		return
	travel_progress_changed.emit(active_session.get_progress(), active_session.traveled_distance, active_session.planned_distance)
	if charge > 0:
		travel_fuel_consumed.emit(charge, player_state.ether)
	if not player_state.has_ether(1) and not _is_at_current_leg_target():
		_stop_for_fuel_depletion()

func _on_spaceship_travel_state_changed(travelling: bool) -> void:
	if travelling or active_session == null:
		return
	if active_session.phase == TravelSession.Phase.RETURNING:
		if spaceship.galactic_position.distance_to(active_session.origin) <= spaceship.arrival_distance:
			active_session.mark_returned()
			_finalize_cancel(true)
		return
	if active_session.phase == TravelSession.Phase.DEPARTURE_GRACE or active_session.phase == TravelSession.Phase.OUTBOUND:
		if spaceship.galactic_position.distance_to(active_session.destination) <= spaceship.arrival_distance:
			active_session.mark_arrived()
			_finalize_arrival()
		else:
			active_session.mark_stopped()
			_finalize_cancel(false)

func _finalize_arrival() -> void:
	_settle_fuel()
	reserved_fuel = 0
	travel_completed.emit(active_session.destination)

func _finalize_cancel(returned_to_origin: bool) -> void:
	_settle_fuel()
	reserved_fuel = 0
	travel_cancelled.emit(returned_to_origin)

func _settle_fuel() -> void:
	if active_session == null or player_state == null:
		return
	var final_charge := active_session.settle_fuel()
	if final_charge <= 0:
		return
	if not _try_consume_fuel(final_charge):
		travel_fuel_depleted.emit()
		return
	travel_fuel_consumed.emit(final_charge, player_state.ether)

func _try_consume_fuel(amount: int) -> bool:
	if player_state == null:
		return false
	_consuming_fuel = true
	var result := player_state.try_spend_ether(amount)
	_consuming_fuel = false
	return result

func _on_player_ether_changed(current, _capacity) -> void:
	if _consuming_fuel or EconomyNumber.compare(current, 0) > 0 or active_session == null or not active_session.is_active():
		return
	if not _is_at_current_leg_target():
		_stop_for_fuel_depletion()

## 에테르가 완전히 소진되면 현재 좌표에서만 정지합니다. 재시도나 자동 복귀는 하지 않습니다.
func _stop_for_fuel_depletion() -> void:
	if active_session == null or not active_session.is_active():
		return
	active_session.mark_stopped()
	if spaceship != null and spaceship.is_travelling:
		spaceship.stop_travel()
	reserved_fuel = 0
	travel_fuel_depleted.emit()

func _is_at_current_leg_target() -> bool:
	if active_session == null or spaceship == null:
		return false
	var target := active_session.origin if active_session.phase == TravelSession.Phase.RETURNING else active_session.destination
	return spaceship.galactic_position.distance_to(target) <= spaceship.arrival_distance

func _fuel_rate() -> float:
	if definition == null:
		return 0.0
	var efficiency := parts_system.get_fuel_efficiency() if parts_system != null else 1.0
	return definition.base_fuel_cost_per_distance / maxf(0.01, efficiency)
