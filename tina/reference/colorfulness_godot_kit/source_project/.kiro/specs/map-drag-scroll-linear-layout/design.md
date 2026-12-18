# Design Document

## Overview

이 설계는 두 개의 독립적인 변경을 다룬다.

**A. 드래그 팬 지도 조작** — `CsvMap`(`01 script/Memory/csv_map.gd`)의 지도 이동 방식을 마우스 휠/Shift+휠/스크롤바에서 좌클릭 드래그(Drag_Pan)로 전환한다. 행성 마커(`CsvPlanetMarker`, Button 파생)의 클릭 선택과 지도 드래그가 같은 영역에서 발생하므로, 8px 이동 임계값(Drag_Threshold)으로 두 제스처를 구분한다. 기존 4px 그리드 스냅(`UI_GRID`), `galactic_to_screen()` 매핑, `center_on_ship()`, 리사이즈 대응은 변경하지 않는다.

**B. 카탈로그 순서 기반 좌표 재배치** — `03 data/planets/*.tres`의 `galactic_position`을 `PlanetCatalog.planets` 순서(테라→…→오르피아)를 따라, 인접한 3개 행성마다 방향 전환이 45도(Turn_Angle_Limit)를 넘지 않는 완만한 경로로 재배치한다. Turn_Angle 제약과 자기교차 없음(Self_Crossing)을 만족해야 하며, 필요 시 `galaxy_bounds`(현재 `DEFAULT_GALAXY_BOUNDS` / `03 data/config/travel.tres`)를 확장한다.

두 변경은 서로 다른 코드 경로(입력 처리 vs 정적 데이터)를 건드리므로 독립적으로 구현·검증할 수 있지만, 재배치된 좌표가 드래그 팬 스모크 테스트의 마커 위치 단언에 영향을 주므로 두 변경을 같은 스펙으로 묶어 한 번에 검증한다.

## Architecture

### A. 드래그 팬 제스처 처리

현재 `CsvMap`은 `Canvas`(mouse_filter=IGNORE)와 `Canvas/Scroll`(ScrollContainer, 마우스 휠 기본 처리) 아래에 `Canvas/Scroll/PlanetMarkers`(마커 컨테이너)를 두고 있다. 행성 마커는 `Button` 파생이라 기본적으로 마우스 이벤트를 소비(`accept_event()`)하므로, 마커 위에서 시작된 프레스가 이후 드래그로 전환되어야 한다는 요구사항(2.2)을 만족하려면 마커의 GUI 이벤트 소비 여부와 무관하게 원시 입력을 관찰해야 한다.

이를 위해 `CsvMap`은 `_input(event)`(GUI 디스패치보다 먼저 실행되며 `accept_event()`의 영향을 받지 않음)에서 원시 마우스 프레스·모션·릴리즈를 관찰하고, 별도의 순수 상태 객체 `MapDragGesture`가 제스처를 분류한다. 마커의 기존 `pressed` 신호 연결(`CsvPlanetMarker.setup()`의 `pressed.connect(...)`)은 그대로 유지하되, 드래그가 확정(armed)되면 눌림이 시작된 마커를 일시적으로 `disabled = true`로 만들어 릴리즈 시 네이티브 `pressed`가 발생하지 않도록 막는다(요구사항 2.2의 "포인터가 되돌아와도 선택 신호를 발행하지 않는다"를 히스테리시스로 보장).

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Tracking: 좌클릭 press\n(위치가 Scroll 가시 영역 내부)
    Idle --> Idle: press 위치가 Scroll 영역 밖\n(Drag_Pan 시작 안 함, 네이티브 버튼 처리에 위임)
    Tracking --> Tracking: motion, distance < 8px
    Tracking --> Dragging: motion, distance >= 8px\n(armed_marker.disabled = true)
    Tracking --> Idle: release, distance < 8px\n(네이티브 Button.pressed가 선택 신호 발행)
    Dragging --> Dragging: motion\n(오프셋 = clamp(raw) 후 4px 스냅)
    Dragging --> Idle: release\n(armed_marker.disabled 복원, 오프셋 유지)
```

`Tracking` 상태에서는 오프셋을 갱신하지 않는다(요구사항 1.1이 "8px 이상 이동해야 Drag_Pan을 시작"이라 명시하므로, 8px 미만에서는 스크롤이 흔들리지 않아야 자연스러운 클릭 판정이 유지된다).

### B. 좌표 재배치 파이프라인

```mermaid
flowchart LR
    A["카탈로그 순서대로\n좌표 초안 배치\n(테라 → … → 오르피아)"] --> B["연속 3점(i-1, i, i+1)마다\nTurn_Angle 계산"]
    B --> C{"모든 Turn_Angle이\nTurn_Angle_Limit(45도) 이하?"}
    C -- 아니오 --> D["초과한 구간의 좌표 조정"]
    D --> B
    C -- 예 --> E["모든 비인접 선분\nSelf_Crossing 독립 검사"]
    E -- 있음 --> D
    E -- 없음 --> F[".tres 파일에 좌표 기록"]
    F --> G{"galaxy_bounds가\n좌표+radius 포함?"}
    G -- 아니오 --> H["DEFAULT_GALAXY_BOUNDS /\ntravel.tres galaxy_bounds 확장"]
    G -- 예 --> I["완료"]
    H --> I
```

이 파이프라인은 런타임에 실행되지 않는다. 좌표는 여전히 `03 data/planets/*.tres`의 정적 데이터이므로(`docs/ARCHITECTURE.md`의 "정적 정의는 저장하지 않는다" 원칙과 동일하게, 이번에는 "정적 정의는 코드로 매 실행 시 계산하지 않는다"), 파이프라인의 각 단계를 구현하는 순수 함수(`PlanetLinearLayout`)를 한 번 실행해 좌표를 산출하고 `.tres`에 값을 기록한다. Turn_Angle 제약과 Self_Crossing 금지는 서로 독립적인 제약이다(전역 단조 투영값을 사용하지 않으므로 하나가 다른 하나를 논리적으로 함의하지 않는다). 두 검사를 각각 수행해 모두 만족하는 좌표만 채택하고, 같은 순수 함수들을 테스트에서 재사용해 결과 데이터가 실제로 제약을 만족하는지 회귀 검증한다.

## Components and Interfaces

### 1. `MapDragGesture` (신규, `01 script/Memory/map_drag_gesture.gd`)

씬 트리에 의존하지 않는 순수 상태 객체. `CsvMap`이 소유하고 `_input()`에서 호출한다.

```gdscript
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
```

`raw_offset`과 `clamp_then_snap`을 별도 정적 함수로 분리한 이유는, 이 두 함수가 Correctness Properties의 대상이 되는 유일하게 "순수한" 계산이기 때문이다(나머지는 Godot `Control`/`Input` 상태에 의존). 최종적으로 `scroll.scroll_horizontal`/`scroll_vertical`에 대입하는 값은 엔진의 `Range` 클램프가 한 번 더 보정하므로(스크롤바가 보이지 않아도 `ScrollContainer`는 내부적으로 유효 범위를 유지한다), snap 이후 발생할 수 있는 4px 미만의 초과분은 엔진이 흡수한다.

### 2. `CsvMap` 변경 (`01 script/Memory/csv_map.gd`)

```gdscript
const DRAG_THRESHOLD := 8.0  # MapDragGesture.DRAG_THRESHOLD와 동일 값 (문서화 목적)

var drag_gesture := MapDragGesture.new()
var drag_armed_marker: CsvPlanetMarker  # armed 시점에 disabled 처리한 마커, release 시 복원

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_pointer_pressed(event.position)
		else:
			_on_pointer_released(event.position)
	elif event is InputEventMouseMotion and drag_gesture.tracking:
		_on_pointer_moved(event.position)
	elif event is InputEventMouseButton and drag_gesture.tracking \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		pass  # 아래 _on_wheel_input에서 처리

func _on_pointer_pressed(pointer: Vector2) -> void:
	if not scroll.get_global_rect().has_point(pointer):
		return
	drag_gesture.begin(pointer, Vector2(scroll.scroll_horizontal, scroll.scroll_vertical))
	drag_armed_marker = _find_marker_at(pointer)

func _on_pointer_moved(pointer: Vector2) -> void:
	if drag_gesture.move(pointer) and drag_armed_marker != null:
		drag_armed_marker.disabled = true  # 요구사항 2.2: armed 이후 되돌아와도 선택 신호 억제
	if drag_gesture.dragging:
		_apply_drag_offset(pointer)

func _apply_drag_offset(pointer: Vector2) -> void:
	var raw := MapDragGesture.raw_offset(drag_gesture.press_scroll_offset, drag_gesture.press_pointer, pointer)
	var max_scroll := Vector2(scroll.get_h_scroll_bar().max_value - scroll.size.x, scroll.get_v_scroll_bar().max_value - scroll.size.y)
	var offset := MapDragGesture.clamp_then_snap(raw, max_scroll, UI_GRID)
	scroll.scroll_horizontal = int(offset.x)
	scroll.scroll_vertical = int(offset.y)

func _on_pointer_released(pointer: Vector2) -> void:
	drag_gesture.end()
	if drag_armed_marker != null:
		drag_armed_marker.set_navigation_unlocked(drag_armed_marker.navigation_unlocked)  # disabled 상태를 원래 잠금 규칙으로 복원
	drag_armed_marker = null

func _find_marker_at(pointer: Vector2) -> CsvPlanetMarker:
	for marker in planet_markers:
		if marker.get_global_rect().has_point(pointer):
			return marker
	return null
```

`_ready()`에는 다음을 추가한다.

```gdscript
scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
```

휠 입력 무시(요구사항 3.1)는 `_input()`에서 `scroll.get_global_rect()` 안에서 발생한 휠 이벤트를 `get_viewport().set_input_as_handled()`로 소비해 `ScrollContainer`의 기본 휠 처리(GUI 디스패치 단계)에 도달하지 못하게 한다. 기존 `scroll.get_h_scroll_bar().value_changed`/`get_v_scroll_bar().value_changed` 연결(`_snap_horizontal_scroll`/`_snap_vertical_scroll`)은 그대로 유지한다. 드래그로 `scroll_horizontal`/`scroll_vertical`을 대입하면 이 신호가 발생해 이미 스냅된 값을 다시 `set_value_no_signal`로 재대입하므로 멱등적이며 무한 루프가 없다.

`center_on_ship()`, `_reposition_planet_markers()`, `galactic_to_screen()`, `get_map_rect()`, `_on_map_resized()`, `_resize_canvas()`는 변경하지 않는다. `center_on_ship()`은 이미 "우주선 화면 위치 - 가시 영역 절반"을 계산해 4px 스냅하는 공식을 만족하고(요구사항 4.1), 유효하지 않은 `spaceship`에 대해 조기 반환하므로(요구사항 4.2) 별도 수정이 필요 없다. 리사이즈 시 `marker_container`(콘텐츠) 크기는 `galaxy_bounds` 기반으로 고정되고 `Scroll`은 앵커로 뷰포트를 채우므로, `ScrollContainer`의 `max_value`(=콘텐츠 크기−가시 영역 크기, 0 이상)는 Godot의 `Range` 로직이 매 리사이즈마다 자동 재계산한다(요구사항 4.3). 이는 새 코드가 아니라 기존 앵커 레이아웃의 기존 동작이며, Correctness Property로 회귀 검증만 추가한다.

`csv_map.tscn`의 `Hint` 라벨 텍스트를 갱신한다(요구사항 3.3):

```
text = "마우스 왼쪽 버튼을 누른 채 이동 · 지도 탐색"
```

### 3. `PlanetLinearLayout` (신규, `01 script/Memory/planet_linear_layout.gd`)

씬/노드에 의존하지 않는 순수 정적 함수 모음. 좌표 재배치 산출과, 산출된 데이터의 회귀 검증(Correctness Properties) 양쪽에서 재사용한다.

```gdscript
class_name PlanetLinearLayout
extends RefCounted

## Requirement 5.1: 연속된 3점(prev, current, next)에 대해 방향 전환 각도(0~180도, 절대값)를 도 단위로 반환한다.
static func turn_angle(prev: Vector2, current: Vector2, next: Vector2) -> float:
	var incoming := (current - prev).normalized()
	var outgoing := (next - current).normalized()
	var angle := rad_to_deg(incoming.angle_to(outgoing))
	return abs(angle)

## Requirement 5.1: points(카탈로그 순서)의 모든 연속 3점에 대해 turn_angle이 limit_degrees 이하인지 확인한다.
static func all_turn_angles_within_limit(points: Array, limit_degrees: float) -> bool:
	for i in range(1, points.size() - 1):
		if turn_angle(points[i - 1], points[i], points[i + 1]) > limit_degrees:
			return false
	return true

## Requirement 5.2: 표준 2D 선분 교차 판정(끝점 공유는 인접 선분에서만 허용되므로 비인접 쌍만 검사한다).
static func segments_intersect(p1: Vector2, p2: Vector2, p3: Vector2, p4: Vector2) -> bool:
	var d1 := _cross(p4 - p3, p1 - p3)
	var d2 := _cross(p4 - p3, p2 - p3)
	var d3 := _cross(p2 - p1, p3 - p1)
	var d4 := _cross(p2 - p1, p4 - p1)
	return ((d1 * d2) < 0) and ((d3 * d4) < 0)

static func _cross(a: Vector2, b: Vector2) -> float:
	return a.x * b.y - a.y * b.x

static func has_self_crossing(points: Array) -> bool:
	var segment_count := points.size() - 1
	for i in range(segment_count):
		for j in range(i + 2, segment_count):
			if segments_intersect(points[i], points[i + 1], points[j], points[j + 1]):
				return true
	return false

## Requirement 5.4: 모든 점을 각자의 radius만큼 확장한 원을 포함하는 최소 Rect.
static func compute_expanded_bounds(points: Array, radii: Array, fallback: Rect2) -> Rect2:
	var bounds := fallback
	for i in range(points.size()):
		var margin := Rect2(points[i] - Vector2.ONE * radii[i], Vector2.ONE * radii[i] * 2.0)
		bounds = bounds.merge(margin)
	return bounds
```

이 클래스는 런타임에 `CsvMap`이 호출하지 않는다(좌표는 정적 데이터이므로). 데이터 산출 시 1회 실행하는 편집기용 스크립트(또는 REPL 성격의 `godot --headless --script` 1회 실행 스크립트)와, 아래 Testing Strategy의 프로퍼티 테스트가 사용한다.

### 4. 좌표 재배치 산출 결과 (제안값)

전역 기준선 대신, 원점을 중심으로 반지름 120 단위의 완만한 원호(약 160도 부채꼴, 반시계 방향으로 시작각 125도에서 인덱스당 약 17.78도씩 감소) 위에 10개 행성을 카탈로그 순서대로 배치한다. 원호 위의 등각 배치는 인접 거리(≈37 단위, 기존 좌표들의 대략적인 스케일과 유사)와 연속 3점의 Turn_Angle을 자동으로 균일하게 만들어 8개 조합 모두가 Turn_Angle_Limit(45도)를 크게 밑돌게 한다(전체 계산은 `PlanetLinearLayout.turn_angle`/`all_turn_angles_within_limit`/`has_self_crossing`으로 재검증됨).

| # | 행성 | 새 galactic_position | Turn_Angle(해당 점 기준) | 이전 행성과의 거리 | 기존 radius |
| - | --- | --- | ---: | ---: | ---: |
| 0 | 테라 | (-69, 98) | - | - | 22 |
| 1 | 네레움 | (-36, 115) | 19.56도 (테라-네레움-코발티스) | 37.12 | 22 |
| 2 | 코발티스 | (1, 120) | 16.91도 (네레움-코발티스-아줄라) | 37.34 | 22 |
| 3 | 아줄라 | (38, 114) | 18.04도 (코발티스-아줄라-펠라지아) | 37.48 | 22 |
| 4 | 펠라지아 | (71, 97) | 17.74도 (아줄라-펠라지아-아우렐리아) | 37.12 | 22 |
| 5 | 아우렐리아 | (97, 71) | 17.74도 (펠라지아-아우렐리아-비올라) | 36.77 | 18 |
| 6 | 비올라 | (114, 38) | 18.04도 (아우렐리아-비올라-이리스) | 37.12 | 18 |
| 7 | 이리스 | (120, 1) | 16.91도 (비올라-이리스-녹티스) | 37.48 | 18 |
| 8 | 녹티스 | (115, -36) | 19.56도 (이리스-녹티스-오르피아) | 37.34 | 18 |
| 9 | 오르피아 | (98, -69) | - | 37.12 | 18 |

검증 결과(수동 계산, 구현 단계에서 `PlanetLinearLayout`으로 재확인):
- 연속 3점 8개 조합의 Turn_Angle은 16.91도~19.56도 범위로, 모두 Turn_Angle_Limit(45도) 이내다.
- 비인접 선분 자기교차 검사(모든 `(i, i+1)`/`(j, j+1)` 비인접 쌍, 총 21개 조합)를 개별적으로 수행한 결과 교차하는 쌍이 없다. Turn_Angle 제약과 달리 이 검사는 별도의 독립적인 기하 판정이다(전역 단조 투영값에 의존하지 않으므로 Turn_Angle 제약이 자기교차 없음을 자동으로 보장하지 않는다).
- 필요한 `galaxy_bounds`: 각 좌표를 `radius`만큼 확장한 원을 모두 포함하려면 x ∈ [-91, 138](네레움: -36-22=-58은 더 안쪽이므로 최소는 테라 -69-22=-91, 최대는 이리스 120+18=138), y ∈ [-87, 142](최소는 오르피아 -69-18=-87, 최대는 코발티스 120+22=142). 현재 `DEFAULT_GALAXY_BOUNDS = Rect2(-115, -80, 230, 160)`(x ∈ [-115, 115], y ∈ [-80, 80])는 x 최대값(138)과 y 최소·최대값(-87, 142) 모두를 포함하지 못하므로, `csv_map.gd`의 `DEFAULT_GALAXY_BOUNDS`와 `03 data/config/travel.tres`의 `galaxy_bounds`를 **`Rect2(-91, -87, 229, 229)`**로 갱신한다(요구사항 5.4).
- `is_valid_definition()`은 `planet_id`, `planet_memory_fragment`, `radius`, `exploration_range`만 검사하므로(좌표는 검사 대상이 아님) 좌표 변경과 무관하게 계속 참이다.

이 표는 구현 단계에서 `PlanetLinearLayout`을 실제로 실행해 재확인 후 `.tres` 파일에 기록될 값의 제안이며, 미세한 반올림 차이가 있을 수 있다.

### 5. 문서 갱신 (`docs/GAME_DESIGN.md`, `docs/ARCHITECTURE.md`)

- `docs/GAME_DESIGN.md`
  - "카탈로그 순서가 해금 순서이며 아우렐리아는 6번째 행성으로 기존 ID와 좌표를 유지한다" → "카탈로그 순서가 해금 순서이며 아우렐리아는 6번째 행성으로 기존 ID를 유지한다. 좌표는 인접 구간 꺾임 각도 제한 규칙(Turn_Angle ≤ 45도, `docs/ARCHITECTURE.md`)에 따라 다른 9개 행성과 동일하게 산정한다."로 갱신. ID 유지 서술만 남기고 좌표 유지 서술은 삭제(요구사항 6.2).
  - "오른쪽 지도는 휠·Shift+휠·스크롤바로 탐색한다" → "오른쪽 지도는 마우스 왼쪽 버튼을 누른 채 포인터를 이동하는 드래그 팬으로 탐색한다."로 갱신(요구사항 6.3).
- `docs/ARCHITECTURE.md`
  - "스크롤 지도와 항해 취소 (2026-09-18)" 절의 "오른쪽 ScrollContainer만 스크롤한다"를 "오른쪽 ScrollContainer는 좌클릭 드래그 팬으로만 이동하며, 마우스 휠·Shift+휠·스크롤바 입력과 스크롤바 표시는 제거한다."로 갱신(요구사항 6.4). 같은 절에 "행성 Resource 좌표와 카탈로그의 궤적·해금 순서는 그대로 사용한다" 문장이 있는데, 이번 작업으로 좌표 값 자체가 바뀌므로 "카탈로그의 해금 순서는 그대로 사용하되, 각 행성의 `galactic_position`은 인접 구간 꺾임 각도 제한 규칙(Turn_Angle ≤ 45도)에 따라 재산정한다."로 함께 수정한다.
  - 새 하위 절 "행성 좌표 인접 구간 재배치 (날짜)"를 추가해 Turn_Angle_Limit(45도)·자기교차 없음(독립 검사) 규칙과 `galaxy_bounds` 확장(`Rect2(-91, -87, 229, 229)`)을 기록한다.

## Data Models

이번 변경은 새로운 영속 데이터 모델을 추가하지 않는다. 기존 모델의 사용 방식만 바뀐다.

| 모델 | 위치 | 이번 변경에서의 역할 |
| --- | --- | --- |
| `CsvPlanetData.galactic_position` | `03 data/planets/*.tres` | 값만 재산정(구조 변경 없음). `radius`, `exploration_range` 등 다른 필드는 그대로 유지. |
| `PlanetCatalog.planets` | `03 data/planets/catalog.tres` | 배열 순서(=해금 순서, =인접 구간 재배치 순서) 불변. |
| `TravelDefinition.galaxy_bounds` | `03 data/config/travel.tres` | 필요 시 `Rect2(-91, -87, 229, 229)`로 확장. |
| `CsvMap.galaxy_bounds` / `DEFAULT_GALAXY_BOUNDS` | `01 script/Memory/csv_map.gd` | `navigation_system` 미바인딩 상태의 기본값도 같은 확장된 Rect로 갱신. |
| `MapDragGesture`(신규, 비영속) | `01 script/Memory/map_drag_gesture.gd` | 런타임 전용 제스처 상태(`RefCounted`). 저장되지 않는다. |

`MapDragGesture`의 인메모리 상태:

| 필드 | 타입 | 의미 |
| --- | --- | --- |
| `tracking` | `bool` | 현재 제스처가 Scroll 영역 내부 press로 시작되어 관찰 중인지 |
| `dragging` | `bool` | 임계값을 넘어 Drag_Pan으로 armed되었는지 |
| `press_pointer` | `Vector2` | press 시점의 전역 포인터 좌표 |
| `press_scroll_offset` | `Vector2` | press 시점의 `(scroll_horizontal, scroll_vertical)` |

## Correctness Properties

*A property is a characteristic or behavior that should hold true across all valid executions of a system-essentially, a formal statement about what the system should do. Properties serve as the bridge between human-readable specifications and machine-verifiable correctness guarantees.*

### Property 1: 드래그와 마커 선택의 배타성과 고착성(hysteresis)

For all press 위치, 이후의 포인터 이동 시퀀스, release 위치의 조합에 대해, 시퀀스 중 press 위치로부터의 이동 거리가 한 번이라도 Drag_Threshold(8px) 이상이 되면 해당 제스처는 release까지 계속 Drag_Pan으로 분류되어 `planet_selected` 신호를 발행하지 않으며, 반대로 이동 거리가 release까지 한 번도 8px에 도달하지 않고 release 위치가 눌린 마커 영역 내부이면 `planet_selected` 신호가 발행된다.

**Validates: Requirements 1.1, 1.4, 2.1, 2.2**

### Property 2: 드래그 오프셋의 clamp-then-snap 불변조건

For all press 시점 스크롤 오프셋, press 포인터 위치, 현재 포인터 위치, 콘텐츠 크기, 가시 영역 크기의 조합에 대해, `raw_offset()`을 계산한 뒤 `clamp_then_snap()`을 적용한 결과는 각 축에서 `[0, max(콘텐츠 크기 - 가시 영역 크기, 0)]` 범위를 4px 이상 벗어나지 않으며 항상 4의 배수다.

**Validates: Requirements 1.2, 1.3**

### Property 3: 현재 위치 중앙 정렬 공식

For all 유효한 우주선의 galactic 좌표와 임의의 Map_Scroll 가시 영역 크기에 대해, `center_on_ship()` 호출 후의 스크롤 오프셋은 `galactic_to_screen(우주선 좌표) - 가시 영역 크기 * 0.5`를 4px 그리드로 스냅한 값과 같다.

**Validates: Requirements 4.1**

### Property 4: 리사이즈에 따른 스크롤 가능 범위 일관성

For all `galaxy_bounds`로부터 도출된 콘텐츠 크기와 임의의 뷰포트(가시 영역) 크기에 대해, `Map_Scroll`이 보고하는 최대 스크롤 값은 항상 `콘텐츠 크기 - 가시 영역 크기`(0 미만이면 0)와 같다.

**Validates: Requirements 4.3**

### Property 5: Turn_Angle 제한 준수

For all 카탈로그 순서를 구성하는 좌표 배열에 대해, 연속된 3점(i-1, i, i+1) 각각의 Turn_Angle은 Turn_Angle_Limit(45도)를 넘지 않는다.

**Validates: Requirements 5.1, 6.1**

### Property 6: 비인접 선분의 자기교차 없음

For all 카탈로그 순서를 구성하는 좌표 배열에 대해, 순서대로 좌표를 이은 경로에서 인접하지 않는 임의의 두 선분은 교차하지 않는다.

Turn_Angle 제약(Property 5)과 자기교차 없음은 서로 독립적인 제약이다. 전역 단조 투영값을 사용하지 않으므로, 모든 연속 3점의 Turn_Angle이 45도 이하라는 사실만으로는 먼 구간끼리의 자기교차를 배제할 수 없다(예: 완만한 회전이 누적되면 경로가 다시 자신과 겹칠 수 있다). 따라서 이 성질은 `has_self_crossing()`을 이용해 별도로, 독립적으로 검증한다.

**Validates: Requirements 5.2, 6.1**

### Property 8: 좌표 재배치는 정의 유효성을 보존한다

For all `CsvPlanetData` 인스턴스와 임의의 `galactic_position` 값에 대해, `galactic_position`만 변경하고 다른 필드(`planet_id`, `planet_memory_fragment`, `radius`, `exploration_range`)를 그대로 두면 `is_valid_definition()`의 결과는 변경 전과 동일하다.

**Validates: Requirements 5.3**

### Property 9: 확장된 galaxy_bounds는 모든 행성을 반경만큼 포함한다

For all 좌표 배열과 그에 대응하는 반경(radius) 배열에 대해, `compute_expanded_bounds()`가 반환하는 Rect는 각 행성의 좌표를 중심으로 해당 반경을 갖는 모든 원을 포함한다.

**Validates: Requirements 5.4**

## Error Handling

- **Scroll 영역 밖에서 시작된 press**: `_on_pointer_pressed()`가 `scroll.get_global_rect().has_point(pointer)`를 만족하지 않으면 `drag_gesture.begin()`을 호출하지 않는다. `tracking`이 `false`로 유지되므로 이후 모션/릴리즈 이벤트는 무시되고, 왼쪽 정보 패널의 버튼(항해 시작·중지 등)은 자신의 기본 GUI 입력 처리로 정상 동작한다(요구사항 2.3).
- **드래그 중 포인터가 콘텐츠 영역을 벗어남**: `_input()`은 뷰포트 전역 좌표를 다루므로 `InputEventMouseMotion`은 포인터가 화면 밖으로 나가지 않는 한 계속 전달된다. `MapDragGesture.tracking`이 `true`인 동안은 좌클릭이 눌려 있다는 뜻이므로(release 이벤트가 오기 전까지) 드래그를 계속 유지한다(요구사항 1.4). 포인터가 실제 화면 경계를 벗어나 이벤트가 끊기는 극단적 상황에서는, 다음 release나 재진입 시 이벤트로 자연히 정리된다.
- **clamp-then-snap의 경계 초과**: snap이 clamp된 값을 4px 미만만큼 범위 밖으로 밀어낼 수 있다(예: max_scroll이 4의 배수가 아닐 때). `scroll.scroll_horizontal`/`scroll_vertical`에 대입되는 시점에 `ScrollContainer`(Range 기반)가 자신의 유효 범위로 재클램프하므로 실제로 관찰되는 값은 항상 유효 범위 내에 있다. 이 재클램프는 기존 `_snap_horizontal_scroll`/`_snap_vertical_scroll`도 이미 의존하는 동작이다.
- **armed 상태에서 마커가 사라지거나 재생성됨**(예: 지도를 닫았다가 다시 여는 사이 드래그 상태가 남는 경우는 없음): `close_map()`은 `visible = false`만 설정하므로, `_input()`의 최상단 `if not visible: return` 가드로 지도가 닫힌 동안의 입력을 모두 무시한다. `drag_armed_marker`가 가리키던 마커가 유효하지 않아졌다면 `is_instance_valid()` 체크 없이 `disabled` 대입이 실패할 수 있으므로, `_on_pointer_released()`에서 `is_instance_valid(drag_armed_marker)`를 확인한 뒤에만 복원한다.
- **재배치 후 `galaxy_bounds`가 좌표를 포함하지 못함**: 데이터 산출 단계에서 `PlanetLinearLayout.compute_expanded_bounds()`로 사전에 계산하므로 런타임에는 이 조건이 발생하지 않는다. 다만 향후 좌표나 반경이 데이터만 수정되어 다시 벗어나는 실수를 방지하기 위해, `tests/csv_data_smoke.gd`에 "모든 행성이 `travel.tres`의 `galaxy_bounds`(+radius 여백) 안에 있는가"를 확인하는 단언을 추가한다(예시 기반 검증이며, 이미 `travel.galaxy_bounds`를 확인하는 기존 코드 근처에 추가한다).
- **행성 카탈로그가 10개가 아니게 확장되는 미래 변경**: `PlanetLinearLayout`의 함수들은 배열 크기에 의존하지 않는 일반 함수이므로, 행성이 추가되어도 같은 검증(연속 3점 Turn_Angle 확인 + 자기교차 확인)을 다시 실행해 좌표를 조정하면 된다. 이번 스펙에서는 10개 고정 케이스만 다룬다.

## Testing Strategy

**PBT 라이브러리에 대한 결정**: 이 저장소는 GDScript/Godot 4 헤드리스 `SceneTree` 스크립트로 스모크 테스트를 구성하며(`tests/*.gd`, `godot --headless --path . --script tests/xxx_smoke.gd`), GDScript용으로 성숙한 범용 property-based testing 라이브러리는 존재하지 않는다. 따라서 이 스펙에서는 프로젝트의 기존 테스트 관례(추가 의존성 없는 `SceneTree` 스크립트, `assert()` 기반)를 유지하면서, `RandomNumberGenerator`를 고정 시드로 초기화해 결정적으로 100회 이상 반복하는 경량 프로퍼티 테스트 하네스를 손으로 구성한다. 각 반복은 위 Correctness Properties 중 하나를 검증하는 순수 함수(`MapDragGesture`, `PlanetLinearLayout`의 정적 함수들)만 호출하므로 노드/씬 인스턴스가 필요 없고 빠르게 실행된다.

**단위 테스트(example-based)**:
- `tests/map_navigation_ui_smoke.gd`(요구사항 7): 기존의 `map.scroll.scroll_horizontal = 400` 직접 대입 대신, `InputEventMouseButton`(press) → `InputEventMouseMotion`(8px 이상 이동) → `InputEventMouseButton`(release) 시퀀스를 `Input.parse_input_event()` 또는 `map._on_pointer_pressed()`/`_on_pointer_moved()`/`_on_pointer_released()` 직접 호출로 주입해 Drag_Pan을 시뮬레이션한다. 포인터 이동 방향과 스크롤 오프셋 변경 방향이 일치하는지, 결과가 4px 배수인지 단언한다. 마커 위치 단언은 재배치된 좌표에 `galactic_to_screen()`을 적용한 값으로 갱신한다. `galactic_to_screen()` 결과가 스크롤 가능 범위 밖이면 Requirement 1의 clamp 규칙이 적용된 후의 가시 위치를 기준으로 단언한다.
- `tests/current_planet_smoke.gd`, `tests/navigation_hud_smoke.gd`, `tests/memory_navigation_smoke.gd`: 하드코딩된 `Vector2(65, -30)`(아우렐리아)을 재산정된 아우렐리아 좌표(예: `Vector2(97, 71)`, 최종 값은 데이터 산출 결과를 따른다)로 교체한다.
- `tests/csv_data_smoke.gd`: `travel.galaxy_bounds == Rect2(-115, -80, 230, 160)` 단언을 갱신된 값(예: `Rect2(-91, -87, 229, 229)`)으로 교체하고, 모든 행성 좌표가 새 bounds(+radius 여백) 안에 있는지 확인하는 단언을 추가한다.
- 마우스 휠 무시(요구사항 3.1)와 스크롤바 비표시(요구사항 3.2)는 값 종류가 유한하므로 대표 예시(수직/수평/Shift 휠 각 1회, `scroll.horizontal_scroll_mode`/`vertical_scroll_mode` 확인) 단위 테스트로 다룬다.
- Hint 라벨 텍스트 갱신(요구사항 3.3)은 문자열 내용을 확인하는 단위 테스트로 다룬다.

**프로퍼티 테스트(신규)**:
- `tests/map_drag_gesture_property.gd`: Property 1, 2를 검증한다. `RandomNumberGenerator(seed=1)`로 임의의 press 위치, 이동 시퀀스(각 스텝의 델타), release 위치, 마커 사각형, 콘텐츠/가시 영역 크기를 100회 이상 생성해 `MapDragGesture`와 `MapDragGesture.raw_offset`/`clamp_then_snap`을 호출하고 위 성질을 단언한다.
- `tests/planet_linear_layout_property.gd`: Property 5, 6, 8, 9를 검증한다. 임의의 좌표 배열(연속된 3점의 Turn_Angle이 45도 이하가 되도록 생성)을 100회 이상 생성해 `PlanetLinearLayout.all_turn_angles_within_limit()`로 Property 5(Turn_Angle 제한)를 확인하고, 같은 배열 또는 별도로 생성한 좌표 배열에 `has_self_crossing()`을 독립적으로 적용해 Property 6(자기교차 없음)을 확인한다. 이어서 `is_valid_definition()` 불변성(Property 8), `compute_expanded_bounds()`의 bounds 포함 관계(Property 9)를 같은 파일에서 검증한다. Turn_Angle 제약을 만족하는 입력이라도 자기교차가 발생할 수 있는 극단적 케이스(누적 회전으로 경로가 되돌아오는 경우)를 생성기에 포함해, 두 성질이 독립적으로 검증되는지 확인한다.
- Property 3, 4는 `CsvMap`이 실제 `Control`/`ScrollContainer` 크기에 의존하므로 순수 함수만으로는 완전히 재현하기 어렵다. `center_on_ship()`의 공식 자체(`galactic_to_screen(pos) - size * 0.5` 후 스냅)는 이미 순수 계산이므로, 이 부분만 별도로 발췌해(또는 `galactic_to_screen()`을 임의의 `galaxy_bounds`/`map_rect`로 직접 호출) 100회 이상 임의의 우주선 좌표·가시 영역 크기 조합으로 검증하고, 나머지(엔진의 `Range` 자동 재계산)는 `map_navigation_ui_smoke.gd`의 기존 리사이즈 단언(예시 기반)으로 계속 커버한다.
- 각 프로퍼티 테스트 파일 상단에는 다음 형식의 태그 주석을 단다: `# Feature: map-drag-scroll-linear-layout, Property N: <속성 요약>`.

**통합/스모크 커버리지**: 드래그 팬으로 실제 지도를 열고 우주선까지 항해를 시작/취소하는 기존 흐름(`map_navigation_ui_smoke.gd`)은 예시 기반 통합 테스트로 유지한다. 이는 입력 조합이 아니라 "지도 열기 → 드래그 → 항해 시작 → HUD 취소"라는 구체적 시나리오이므로 property 테스트로 대체하지 않는다.
