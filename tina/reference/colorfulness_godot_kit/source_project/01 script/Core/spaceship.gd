class_name Spaceship
extends Node2D

signal galactic_position_changed(value: Vector2)
signal travel_state_changed(value: bool)

@export var galactic_position: Vector2 = Vector2.ZERO
@export var travel_speed: float = 5.0
@export var arrival_distance: float = 1.0

var target_position: Variant = null
var is_travelling: bool = false

func start_travel(destination: Vector2) -> void:
	target_position = destination
	is_travelling = true
	travel_state_changed.emit(true)

func _process(delta: float) -> void:
	if not is_travelling or target_position == null:
		return
	if not target_position is Vector2:
		stop_travel()
		return
	var target: Vector2 = target_position
	galactic_position = galactic_position.move_toward(target, travel_speed * delta)
	galactic_position_changed.emit(galactic_position)
	# 위치 신호의 수신자가 이 프레임 안에서 항해를 중지할 수 있습니다.
	if not is_travelling or target_position == null or not target_position is Vector2:
		return
	target = target_position
	if galactic_position.distance_to(target) <= arrival_distance:
		galactic_position = target
		galactic_position_changed.emit(galactic_position)
		stop_travel()

func stop_travel() -> void:
	if not is_travelling:
		return
	is_travelling = false
	target_position = null
	travel_state_changed.emit(false)
