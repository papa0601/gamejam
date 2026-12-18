class_name EssenceController
extends Node2D

## 응집도는 에테르 생성 이벤트를 소비하고, 별빛 정수 생성 이벤트를 발행합니다.
signal cohesion_changed(current, capacity)
signal essence_collection_started(timer: Timer)
signal star_essence_generated(amount)

@export var economy_config: EconomyConfig = preload("res://03 data/config/economy.tres")
var cohesion_threshold: int = 1000
var cohesion_capacity = 2000
var cohesion_per_second = 0.0

var cohesion = 0
# 소수점 단위의 초당 응집도를 누적했다가 정수만 실제 응집도로 반영합니다.
var cohesion_progress := 0.0
var collection_duration := 30.0

@onready var timer: Timer = $Timer

func _ready() -> void:
	if economy_config != null and economy_config.is_valid_definition():
		cohesion_threshold = economy_config.cohesion_threshold
		collection_duration = economy_config.cohesion_collection_seconds
	timer.wait_time = collection_duration
	timer.timeout.connect(_on_timer_timeout)

func _process(delta: float) -> void:
	if EconomyNumber.compare(cohesion_per_second, 0) <= 0:
		return
	var produced = EconomyNumber.multiply(cohesion_per_second, delta, false)
	if produced is String:
		add_cohesion(produced)
		return
	cohesion_progress += produced
	var generated := floori(cohesion_progress)
	if generated <= 0:
		return
	cohesion_progress -= generated
	add_cohesion(generated)

func add_cohesion(amount) -> void:
	if EconomyNumber.compare(amount, 0) <= 0:
		return
	cohesion = EconomyNumber.minimum(EconomyNumber.add(cohesion, amount), cohesion_capacity)
	cohesion_changed.emit(cohesion, cohesion_capacity)
	if EconomyNumber.compare(cohesion, cohesion_threshold) >= 0 and timer.is_stopped():
		timer.start()
		essence_collection_started.emit(timer)

func publish_snapshot() -> void:
	cohesion_changed.emit(cohesion, cohesion_capacity)

func export_state() -> Dictionary:
	return {
		"cohesion": cohesion,
		"cohesion_progress": cohesion_progress,
		"collection_in_progress": not timer.is_stopped(),
		"collection_remaining": timer.time_left if not timer.is_stopped() else 0.0,
		"collection_duration": collection_duration,
	}

func import_state(state: Dictionary) -> void:
	cohesion = EconomyNumber.minimum(EconomyNumber.from_save(state.get("cohesion", cohesion)), cohesion_capacity)
	cohesion_progress = maxf(0.0, float(state.get("cohesion_progress", 0.0)))
	timer.stop()
	timer.wait_time = collection_duration
	if EconomyNumber.compare(cohesion, cohesion_threshold) >= 0:
		var collecting := bool(state.get("collection_in_progress", false))
		var saved_duration := float(state.get("collection_duration", 0.0))
		var remaining := float(state.get("collection_remaining", collection_duration))
		if saved_duration <= 0.0 or not is_equal_approx(saved_duration, collection_duration):
			remaining = collection_duration
		else:
			remaining = clampf(remaining, 0.0, collection_duration)
		if collecting and remaining <= 0.0:
			call_deferred("_on_timer_timeout")
		else:
			timer.start(remaining if collecting else collection_duration)
			essence_collection_started.emit(timer)
	cohesion_changed.emit(cohesion, cohesion_capacity)

## 최대 용량이 줄어도 현재 응집도는 새 한도를 넘지 않게 정리합니다.
func set_cohesion_capacity(value) -> void:
	cohesion_capacity = value if EconomyNumber.compare(value, 1) >= 0 else 1
	cohesion = EconomyNumber.minimum(cohesion, cohesion_capacity)
	if EconomyNumber.compare(cohesion, cohesion_threshold) < 0:
		timer.stop()
		timer.wait_time = collection_duration
	cohesion_changed.emit(cohesion, cohesion_capacity)

func _on_timer_timeout() -> void:
	timer.stop()
	timer.wait_time = collection_duration
	var generated = EconomyNumber.divide_floor(cohesion, cohesion_threshold)
	cohesion = 0
	cohesion_changed.emit(cohesion, cohesion_capacity)
	if EconomyNumber.compare(generated, 0) > 0:
		star_essence_generated.emit(generated)
