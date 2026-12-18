extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var essence := EssenceController.new()
	var timer := Timer.new()
	timer.name = "Timer"
	timer.one_shot = true
	essence.add_child(timer)
	root.add_child(essence)
	await process_frame
	_assert(is_equal_approx(essence.collection_duration, 30.0), "현재 수집 시간")
	_assert(essence.cohesion_threshold == 1000, "수집 시작 기준")
	essence.add_cohesion(100)
	_assert(essence.cohesion == 100, "에테르 생산은 응집도 1:1 반영")
	essence.cohesion = 0
	essence.cohesion_progress = 0.0
	essence.cohesion_per_second = 25.0
	essence._process(0.5)
	_assert(essence.cohesion == 12 and is_equal_approx(essence.cohesion_progress, 0.5), "자동 응집도의 소수 생산 누적")

	essence.import_state({"cohesion": 1000, "collection_in_progress": true, "collection_remaining": 0.2})
	_assert(essence.timer.time_left > 29.0, "이전 저장의 짧은 주기를 30초로 이행")

	essence.import_state({"cohesion": 1000, "collection_in_progress": true, "collection_remaining": 0.2, "collection_duration": 30.0})
	_assert(essence.timer.time_left <= 0.2 and essence.timer.time_left > 0.0, "현재 저장의 남은 시간 복원")
	var holder := Control.new()
	root.add_child(holder)
	var bar = load("res://01 script/UI/essence_collect_bar.gd").new()
	bar.material = load("res://05 components/UI/materials/essence_collection_liquid.tres")
	holder.add_child(bar)
	bar.set_timer(essence.timer)
	bar._process(0.0)
	_assert(bar.value > 99.0, "복원된 수집 진행률은 전체 30초를 기준으로 표시")

	essence._on_timer_timeout()
	_assert(is_equal_approx(essence.timer.wait_time, 30.0), "수집 후 기본 주기 복구")
	essence.add_cohesion(1000)
	_assert(essence.timer.time_left > 29.0, "다음 수집도 30초")
	holder.queue_free()
	essence.queue_free()
	quit()

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("응집 수집 타이머 검증 실패: %s" % label)
	quit(1)
