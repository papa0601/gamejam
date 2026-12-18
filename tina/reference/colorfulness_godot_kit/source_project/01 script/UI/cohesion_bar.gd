@tool
extends "res://01 script/UI/liquid_progress_bar.gd"

var target_value: float = 0.0

func _on_cohesion_changed(current, capacity) -> void:
	target_value = EconomyNumber.ratio(current, capacity)
	max_value = 1.0

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		_sync_editor_preview()
		return
	value = lerp(value, target_value, 1.0 - exp(-12.0 * delta))
