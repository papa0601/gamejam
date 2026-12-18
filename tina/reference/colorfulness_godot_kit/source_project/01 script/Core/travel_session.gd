class_name TravelSession
extends RefCounted

## 한 번의 항해에 필요한 경로·보호 구간·거리 누적 상태를 보유합니다.
## 실제 우주선 이동은 소유하지 않고, NavigationSystem이 Spaceship을 제어합니다.

signal phase_changed(phase: int)

enum Phase {
	IDLE,
	DEPARTURE_GRACE,
	OUTBOUND,
	RETURNING,
	ARRIVED,
	RETURNED,
	STOPPED,
}

enum CancelResult {
	IGNORED,
	RETURN_TO_ORIGIN,
	STOP_IN_SPACE,
}

var origin := Vector2.ZERO
var destination := Vector2.ZERO
var planned_distance := 0.0
var traveled_distance := 0.0
var elapsed_time := 0.0
var grace_duration := 1.5
var phase: Phase = Phase.IDLE
var fuel_rate := 0.0
var accrued_fuel := 0.0
var charged_fuel := 0
var return_distance := 0.0
var return_traveled_distance := 0.0

var _last_position := Vector2.ZERO
var _has_position := false

func begin(from: Vector2, to: Vector2, grace_seconds: float, distance_fuel_rate: float = 0.0) -> void:
	origin = from
	destination = to
	planned_distance = from.distance_to(to)
	traveled_distance = 0.0
	elapsed_time = 0.0
	grace_duration = maxf(0.0, grace_seconds)
	fuel_rate = maxf(0.0, distance_fuel_rate)
	accrued_fuel = 0.0
	charged_fuel = 0
	return_distance = 0.0
	return_traveled_distance = 0.0
	_last_position = from
	_has_position = true
	_set_phase(Phase.DEPARTURE_GRACE if grace_duration > 0.0 else Phase.OUTBOUND)

func tick(delta: float) -> void:
	if not is_active() or delta <= 0.0:
		return
	elapsed_time += delta
	if phase == Phase.DEPARTURE_GRACE and elapsed_time >= grace_duration:
		_set_phase(Phase.OUTBOUND)

## 이미 이동한 거리와 연료 누적은 유지하고, 현재 위치부터 새 목적지까지 항로만 갱신합니다.
func redirect(from: Vector2, to: Vector2) -> void:
	destination = to
	planned_distance = traveled_distance + from.distance_to(to)
	_last_position = from
	_has_position = true

## 우주선의 신호를 받아 실제 이동 거리만 누적하고, 이번 프레임의 이동량을 반환합니다.
func update_position(position: Vector2) -> float:
	if not _has_position:
		_last_position = position
		_has_position = true
		return 0.0
	var moved := position.distance_to(_last_position)
	_last_position = position
	if is_active() and moved > 0.0:
		traveled_distance += moved
		if phase == Phase.RETURNING:
			return_traveled_distance += moved
	return moved

## 이동 거리에서 아직 정수로 청구하지 않은 연료를 계산합니다.
func add_fuel_distance(distance: float) -> int:
	if distance <= 0.0 or fuel_rate <= 0.0:
		return 0
	accrued_fuel += distance * fuel_rate
	var due := maxi(0, floori(accrued_fuel + 0.00001) - charged_fuel)
	charged_fuel += due
	return due

## 항해가 끝날 때 실제 이동량의 올림 비용을 정산합니다.
func settle_fuel() -> int:
	var due := maxi(0, ceili(accrued_fuel - 0.00001) - charged_fuel)
	charged_fuel += due
	return due

func request_cancel() -> CancelResult:
	match phase:
		Phase.DEPARTURE_GRACE:
			return_distance = _last_position.distance_to(origin)
			return_traveled_distance = 0.0
			_set_phase(Phase.RETURNING)
			return CancelResult.RETURN_TO_ORIGIN
		Phase.OUTBOUND:
			_set_phase(Phase.STOPPED)
			return CancelResult.STOP_IN_SPACE
		_:
			return CancelResult.IGNORED

func mark_arrived() -> void:
	if phase == Phase.DEPARTURE_GRACE or phase == Phase.OUTBOUND:
		_set_phase(Phase.ARRIVED)

func mark_returned() -> void:
	if phase == Phase.RETURNING:
		_set_phase(Phase.RETURNED)

func mark_stopped() -> void:
	if is_active():
		_set_phase(Phase.STOPPED)

func is_active() -> bool:
	return phase == Phase.DEPARTURE_GRACE or phase == Phase.OUTBOUND or phase == Phase.RETURNING

func is_grace_active() -> bool:
	return phase == Phase.DEPARTURE_GRACE

func is_returning() -> bool:
	return phase == Phase.RETURNING

func get_progress() -> float:
	if phase == Phase.RETURNING:
		if return_distance <= 0.0:
			return 1.0
		return clampf(return_traveled_distance / return_distance, 0.0, 1.0)
	if planned_distance <= 0.0:
		return 1.0 if phase == Phase.ARRIVED else 0.0
	return clampf(traveled_distance / planned_distance, 0.0, 1.0)

func _set_phase(next_phase: Phase) -> void:
	if phase == next_phase:
		return
	phase = next_phase
	phase_changed.emit(phase)
