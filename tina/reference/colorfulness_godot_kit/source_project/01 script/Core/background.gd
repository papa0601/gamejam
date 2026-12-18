extends Node2D

signal warp_motion_changed(visual_progress: float, scroll_distance: float)

@export var star_field : Node2D
@export var nebula : ColorRect
@export var acceleration_seconds := 3.0
@export var deceleration_seconds := 4.0

@export var is_travelling : bool = false:
	set(value):
		is_travelling = value
		target_warp_progress = 1.0 if value else 0.0

const NORMAL_SPEED : float = 10.0
const WARP_SPEED : float = 1000.0

var scroll_offset : float = 0
var warp_progress : float = 0
var target_warp_progress : float = 0

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	var transition_seconds := acceleration_seconds if target_warp_progress > warp_progress else deceleration_seconds
	warp_progress = move_toward(warp_progress, target_warp_progress, delta / maxf(0.01, transition_seconds))
	var visual_progress := _smoothstep(warp_progress)
	var speed = lerp(NORMAL_SPEED, WARP_SPEED, visual_progress)

	scroll_offset += speed * delta
	warp_motion_changed.emit(visual_progress, speed * delta)

	if star_field != null:
		star_field.set_scroll_offset(scroll_offset)
		star_field.set_warp_progress(visual_progress)
	if nebula != null:
		nebula.set_scroll_offset(scroll_offset)

func start_travel() -> void:
	is_travelling = true

func stop_travel() -> void:
	is_travelling = false

func configure_warp(acceleration: float, deceleration: float) -> void:
	acceleration_seconds = maxf(0.01, acceleration)
	deceleration_seconds = maxf(0.01, deceleration)

func _smoothstep(value: float) -> float:
	var clamped := clampf(value, 0.0, 1.0)
	return clamped * clamped * (3.0 - 2.0 * clamped)

func _on_player_state_ready() -> void:
	pass # Replace with function body.
