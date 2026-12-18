@tool
extends "res://01 script/UI/liquid_progress_bar.gd"

var timer: Timer
var collection_duration := 0.0

func set_timer(collection_timer: Timer) -> void:
	timer = collection_timer
	var controller := timer.get_parent() as EssenceController
	collection_duration = controller.collection_duration if controller != null else timer.wait_time

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		_sync_editor_preview()
		return
	var collecting := is_instance_valid(timer) and not timer.is_stopped()
	value = 100.0 * (1.0 - timer.time_left / maxf(collection_duration, 0.001)) if collecting else 0.0
	var status := get_parent().get_node_or_null("CollectionStatus") as Label
	if status != null:
		status.text = "수집 중 · %d초 남음" % ceili(timer.time_left) if collecting else "응집도 충전 대기"

func _on_essence_collection_started(collection_timer: Timer) -> void:
	set_timer(collection_timer)
