class_name MapDragGesture
extends RefCounted

const DRAG_THRESHOLD := 8.0

var tracking := false      # press가 Scroll 영역 안에서 시작됨
var dragging := false      # 임계값을 넘어 armed된 상태
var press_pointer := Vector2.ZERO
var press_scroll_offset := Vector2.ZERO

func begin(pointer: Vector2, scroll_offset: Vector2) -> void:
	tracking = true
	dragging = false
	press_pointer = pointer
	press_scroll_offset = scroll_offset

## 이동 거리를 반영하고, 이번 호출에서 새로 armed되었는지 여부를 반환한다.
func move(pointer: Vector2) -> bool:
	if not tracking or dragging:
		return false
	if pointer.distance_to(press_pointer) < DRAG_THRESHOLD:
		return false
	dragging = true
	return true

## 종료하고, 종료 시점에 선택 신호를 네이티브 버튼에 맡겨도 되는지(=드래그가 아니었는지) 반환한다.
func end() -> bool:
	var was_dragging := dragging
	tracking = false
	dragging = false
	return not was_dragging

## 현재 포인터 위치 기준 원시(비클램프) 오프셋. 순수 함수로 분리해 프로퍼티 테스트가 직접 호출한다.
static func raw_offset(press_scroll_offset: Vector2, press_pointer: Vector2, current_pointer: Vector2) -> Vector2:
	return press_scroll_offset - (current_pointer - press_pointer)

## Requirement 1.3: 먼저 [0, max_scroll]로 clamp, 그 뒤 UI_GRID(4px)로 snap.
static func clamp_then_snap(raw: Vector2, max_scroll: Vector2, grid: float) -> Vector2:
	var clamped := raw.clamp(Vector2.ZERO, max_scroll.max(Vector2.ZERO))
	return clamped.snapped(Vector2.ONE * grid)
