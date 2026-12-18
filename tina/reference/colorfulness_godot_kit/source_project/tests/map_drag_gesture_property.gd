# Feature: map-drag-scroll, Property 1/2: 드래그와 마커 선택의 배타성과 고착성 / clamp-then-snap 불변조건
extends SceneTree

const ITERATIONS := 150
const GRID := 4.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_check_property_1()
	_check_property_2()
	print("MapDragGesture hysteresis + clamp-then-snap properties: PASS (%d iterations each)" % ITERATIONS)
	quit()

## Property 1: 드래그와 마커 선택의 배타성과 고착성(hysteresis)
## Validates: Requirements 1.1, 1.4, 2.1, 2.2
func _check_property_1() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in range(ITERATIONS):
		var press_pointer := Vector2(rng.randf_range(-1000.0, 1000.0), rng.randf_range(-1000.0, 1000.0))
		var press_scroll_offset := Vector2(rng.randf_range(0.0, 2000.0), rng.randf_range(0.0, 2000.0))
		# 마커 사각형(선택 배타성 시나리오의 컨텍스트로 함께 생성; MapDragGesture 자체는 마커를 모른다).
		var marker_rect := Rect2(
			press_pointer - Vector2(rng.randf_range(5.0, 40.0), rng.randf_range(5.0, 40.0)),
			Vector2(rng.randf_range(20.0, 80.0), rng.randf_range(20.0, 80.0))
		)

		var gesture := MapDragGesture.new()
		gesture.begin(press_pointer, press_scroll_offset)
		assert(gesture.tracking)
		assert(not gesture.dragging)

		var current_pointer := press_pointer
		var step_count := rng.randi_range(1, 12)
		var ever_armed := false
		var max_distance_seen := 0.0

		for step in range(step_count):
			var delta := Vector2(rng.randf_range(-15.0, 15.0), rng.randf_range(-15.0, 15.0))
			current_pointer += delta
			max_distance_seen = max(max_distance_seen, current_pointer.distance_to(press_pointer))
			var newly_armed := gesture.move(current_pointer)
			if ever_armed:
				# 이미 armed된 뒤에는 다시 armed(=true)를 반환할 수 없다 (재armed 방지, 고착성).
				assert(not newly_armed)
				assert(gesture.dragging)
			elif newly_armed:
				ever_armed = true
				assert(gesture.dragging)
				# armed 판정은 실제로 8px 임계값을 넘은 시점에서만 발생해야 한다.
				assert(max_distance_seen >= MapDragGesture.DRAG_THRESHOLD)

		# 독립적으로 계산한 "임계값을 한 번이라도 넘었는가"와 gesture의 내부 armed 상태가 일치해야 한다.
		var expected_armed := max_distance_seen >= MapDragGesture.DRAG_THRESHOLD
		assert(ever_armed == expected_armed)

		var was_click := gesture.end()
		assert(not gesture.tracking)
		assert(not gesture.dragging)

		if ever_armed:
			# 8px 이상 이동한 적이 있으면 드래그였으므로 클릭(선택 신호 허용)이 아니어야 한다.
			assert(not was_click)
		else:
			# 한 번도 임계값에 도달하지 않았으면 클릭으로 판정되어야 한다.
			assert(was_click)
			# 클릭으로 판정된 경우, release 위치가 마커 영역 내부인지는 CsvMap 레벨의 별도 관심사다
			# (여기서는 marker_rect를 생성만 하고, 배타성 판정 자체는 gesture 상태만으로 검증한다).
			assert(marker_rect.size.x > 0.0 and marker_rect.size.y > 0.0)

## Property 2: 드래그 오프셋의 clamp-then-snap 불변조건
## Validates: Requirements 1.2, 1.3
func _check_property_2() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for i in range(ITERATIONS):
		var press_scroll_offset := Vector2(rng.randf_range(0.0, 3000.0), rng.randf_range(0.0, 3000.0))
		var press_pointer := Vector2(rng.randf_range(-2000.0, 2000.0), rng.randf_range(-2000.0, 2000.0))
		var current_pointer := press_pointer + Vector2(rng.randf_range(-600.0, 600.0), rng.randf_range(-600.0, 600.0))
		var content_size := Vector2(rng.randf_range(0.0, 5000.0), rng.randf_range(0.0, 5000.0))
		var viewport_size := Vector2(rng.randf_range(0.0, 5000.0), rng.randf_range(0.0, 5000.0))
		var max_scroll := Vector2(
			max(content_size.x - viewport_size.x, 0.0),
			max(content_size.y - viewport_size.y, 0.0)
		)

		var raw := MapDragGesture.raw_offset(press_scroll_offset, press_pointer, current_pointer)
		var result := MapDragGesture.clamp_then_snap(raw, max_scroll, GRID)

		# clamp를 먼저 하므로 하한은 절대 벗어나지 않는다 (부동소수 오차만 허용).
		assert(result.x >= -0.001)
		assert(result.y >= -0.001)
		# 상한은 clamp 후 round-to-nearest snap으로 인해 최대 GRID/2(2px) 미만만큼만 벗어날 수 있다
		# (design.md Error Handling: "snap이 clamp된 값을 4px 미만만큼 범위 밖으로 밀어낼 수 있다").
		assert(result.x <= max_scroll.x + GRID * 0.5 + 0.001)
		assert(result.y <= max_scroll.y + GRID * 0.5 + 0.001)
		# 항상 UI_Grid(4px)의 배수여야 한다.
		assert(is_equal_approx(result.x, round(result.x / GRID) * GRID))
		assert(is_equal_approx(result.y, round(result.y / GRID) * GRID))
