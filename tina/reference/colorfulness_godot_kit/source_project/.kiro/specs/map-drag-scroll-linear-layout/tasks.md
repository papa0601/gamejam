# Implementation Plan: map-drag-scroll-linear-layout

## Overview

두 독립적인 변경(A. 드래그 팬 지도 조작, B. 카탈로그 순서 기반 직선 좌표 재배치)을 각각 순수 로직 구현 → `CsvMap`/데이터 통합 → 회귀 테스트 순서로 진행한다. 두 흐름은 서로 다른 파일을 건드리므로 초반에는 병행 진행할 수 있지만, 재배치된 좌표가 드래그 팬 스모크 테스트의 마커 위치 단언에 영향을 주므로 마지막 문서·테스트 갱신 단계에서 합류한다.

## Tasks

- [x] 1. `MapDragGesture` 순수 상태 클래스 구현
  - [x] 1.1 `01 script/Memory/map_drag_gesture.gd` 작성
    - `class_name MapDragGesture extends RefCounted`, `DRAG_THRESHOLD := 8.0`
    - `begin(pointer, scroll_offset)`, `move(pointer) -> bool`(새로 armed 여부 반환), `end() -> bool`(드래그가 아니었는지 반환)
    - 정적 함수 `raw_offset(press_scroll_offset, press_pointer, current_pointer)`과 `clamp_then_snap(raw, max_scroll, grid)`
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 2.1, 2.2_

  - [x]* 1.2 `tests/map_drag_gesture_property.gd` 프로퍼티 테스트 작성
    - `RandomNumberGenerator(seed=1)`로 press 위치·이동 시퀀스·release 위치·마커 사각형을 100회 이상 생성
    - **Property 1: 드래그와 마커 선택의 배타성과 고착성(hysteresis)**
    - **Property 2: 드래그 오프셋의 clamp-then-snap 불변조건**
    - **Validates: Requirements 1.1, 1.2, 1.3, 1.4, 2.1, 2.2**
    - 파일 상단에 `# Feature: map-drag-scroll-linear-layout, Property 1/2: ...` 태그 주석 추가

- [x] 2. `CsvMap`에 드래그 팬 입력 처리 통합
  - [x] 2.1 `01 script/Memory/csv_map.gd`에 원시 입력 처리 추가
    - `drag_gesture: MapDragGesture`, `drag_armed_marker: CsvPlanetMarker` 필드 추가
    - `_input(event)`에서 좌클릭 press/motion/release를 관찰, `_on_pointer_pressed/_moved/_released`, `_apply_drag_offset`, `_find_marker_at` 구현
    - press 위치가 `scroll.get_global_rect()` 밖이면 `drag_gesture.begin()`을 호출하지 않음
    - armed 시점에 눌림이 시작된 마커를 `disabled = true`로 만들어 네이티브 `pressed` 발행을 억제하고, release 시 `is_instance_valid()` 확인 후 `set_navigation_unlocked()`로 복원
    - `center_on_ship()`, `_reposition_planet_markers()`, `galactic_to_screen()`, `get_map_rect()`, `_on_map_resized()`, `_resize_canvas()`는 변경하지 않음
    - _Requirements: 1.1, 1.2, 1.3, 1.4, 1.5, 2.1, 2.2, 2.3, 4.4_

  - [x] 2.2 마우스 휠 무시, 스크롤바 숨김, Hint 문구 갱신
    - `_ready()`에 `scroll.horizontal_scroll_mode = SCROLL_MODE_SHOW_NEVER`, `scroll.vertical_scroll_mode = SCROLL_MODE_SHOW_NEVER` 추가
    - `_input()`에서 `scroll.get_global_rect()` 내부 휠 이벤트(Shift+휠 포함)를 `get_viewport().set_input_as_handled()`로 소비해 `ScrollContainer` 기본 처리에 도달하지 못하게 함
    - `05 components/UI/csv_map.tscn`의 `Hint` 라벨 텍스트를 "마우스 왼쪽 버튼을 누른 채 이동 · 지도 탐색"으로 갱신
    - _Requirements: 3.1, 3.2, 3.3_

  - [x]* 2.3 `center_on_ship()` 공식에 대한 프로퍼티 테스트 작성
    - 신규 `tests/csv_map_center_on_ship_property.gd`: `galactic_to_screen(pos) - 가시 영역 크기 * 0.5`를 4px로 스냅한 공식을 임의의 우주선 좌표·가시 영역 크기·galaxy_bounds 조합 100회 이상으로 검증
    - **Property 3: 현재 위치 중앙 정렬 공식**
    - **Validates: Requirements 4.1**
    - _Requirements: 4.1_

- [x] 3. Checkpoint - 드래그 팬 관련 테스트 통과 확인
  - Ensure all tests pass, ask the user if questions arise.

- [x] 4. `PlanetLinearLayout` 순수 함수 라이브러리 구현
  - [x] 4.1 `01 script/Memory/planet_linear_layout.gd` 작성
    - `class_name PlanetLinearLayout extends RefCounted`
    - `turn_angle(prev, current, next)`, `all_turn_angles_within_limit(points, limit_degrees)`, `segments_intersect`, `_cross`, `has_self_crossing`, `compute_expanded_bounds` 정적 함수 구현
    - _Requirements: 5.1, 5.2, 5.4_

  - [x]* 4.2 Property 5 프로퍼티 테스트 작성 (`tests/planet_linear_layout_property.gd`)
    - 임의의 좌표 배열(연속된 3점의 Turn_Angle이 45도 이하가 되도록 생성) 100회 이상으로 `turn_angle()`과 `all_turn_angles_within_limit()` 검증
    - **Property 5: Turn_Angle 제한 준수**
    - **Validates: Requirements 5.1, 6.1**

  - [x]* 4.3 Property 6 프로퍼티 테스트 작성 (같은 파일에 추가)
    - 카탈로그 순서를 구성하는 임의의 좌표 배열 100회 이상으로 `has_self_crossing()`을 독립적으로 적용해 비인접 선분 자기교차 없음을 검증
    - Turn_Angle 제약을 만족하는 입력이라도 자기교차가 발생할 수 있는 극단적 케이스(누적 회전으로 경로가 되돌아오는 경우)를 생성기에 포함
    - **Property 6: 비인접 선분의 자기교차 없음**
    - **Validates: Requirements 5.2, 6.1**

  - [x]* 4.4 Property 8 프로퍼티 테스트 작성 (같은 파일에 추가)
    - 임의의 `CsvPlanetData` 유사 필드 조합에서 `galactic_position`만 바꿔 `is_valid_definition()` 결과 불변성을 100회 이상 검증
    - **Property 8: 좌표 재배치는 정의 유효성을 보존한다**
    - **Validates: Requirements 5.3**

  - [x]* 4.5 Property 9 프로퍼티 테스트 작성 (같은 파일에 추가)
    - 임의의 좌표·반경 배열 100회 이상으로 `compute_expanded_bounds()`가 반환한 Rect가 모든 원을 포함하는지 검증
    - **Property 9: 확장된 galaxy_bounds는 모든 행성을 반경만큼 포함한다**
    - **Validates: Requirements 5.4**
    - 파일 상단에 `# Feature: map-drag-scroll-linear-layout, Property 5, 6, 8, 9: ...` 태그 주석 추가

- [x] 5. 카탈로그 좌표 재산정 및 `galaxy_bounds` 확장
  - [x] 5.1 10개 행성 `galactic_position` 재산정 및 적용
    - 원점을 중심으로 반지름 120 단위의 원호 위에 10개 행성을 카탈로그 순서대로 등각 배치: 테라 `(-69, 98)`, 네레움 `(-36, 115)`, 코발티스 `(1, 120)`, 아줄라 `(38, 114)`, 펠라지아 `(71, 97)`, 아우렐리아 `(97, 71)`, 비올라 `(114, 38)`, 이리스 `(120, 1)`, 녹티스 `(115, -36)`, 오르피아 `(98, -69)`
    - `PlanetLinearLayout.turn_angle`/`all_turn_angles_within_limit`/`has_self_crossing`을 실행해 Turn_Angle_Limit(45도)과 자기교차 없음 제약을 재확인
    - 확인된 값을 `03 data/planets/{terra,nereum,cobaltis,azula,pelagia,aurelia,viola,irys,noctis,orphia}.tres`의 `galactic_position`에 기록(다른 필드는 변경하지 않음)
    - 아우렐리아를 포함해 예외 없이 동일한 규칙 적용
    - _Requirements: 5.1, 5.2, 5.3, 6.1_

  - [x] 5.2 `galaxy_bounds` 확장 적용
    - `PlanetLinearLayout.compute_expanded_bounds()`로 재산정된 좌표+radius를 포함하는 최소 Rect를 계산해 확인
    - `01 script/Memory/csv_map.gd`의 `DEFAULT_GALAXY_BOUNDS`를 `Rect2(-91, -87, 229, 229)`(계산 결과와 일치하는 값)로 갱신
    - `03 data/config/travel.tres`의 `galaxy_bounds`를 동일한 값으로 갱신
    - _Requirements: 5.4_

- [x] 6. Checkpoint - 좌표 재배치 테스트 통과 확인
  - Ensure all tests pass, ask the user if questions arise.

- [x] 7. 문서 갱신
  - [x] 7.1 `docs/GAME_DESIGN.md` 갱신
    - "카탈로그 순서가 해금 순서이며 아우렐리아는 6번째 행성으로 기존 ID와 좌표를 유지한다"에서 좌표 유지 서술 삭제, ID(해금 순서) 유지 서술만 남기고 좌표는 직선 배치 규칙을 따른다는 문장 추가
    - "오른쪽 지도는 휠·Shift+휠·스크롤바로 탐색한다"를 좌클릭 드래그 팬 방식 서술로 교체
    - _Requirements: 6.2, 6.3_

  - [x] 7.2 `docs/ARCHITECTURE.md` 갱신
    - "오른쪽 ScrollContainer만 스크롤한다"를 "좌클릭 드래그 팬으로만 이동하며 휠·Shift+휠·스크롤바 입력과 스크롤바 표시를 제거한다"로 교체
    - "행성 Resource 좌표와 카탈로그의 궤적·해금 순서는 그대로 사용한다"를 해금 순서는 유지하되 좌표는 인접 구간 꺾임 각도 제한 규칙(Turn_Angle ≤ 45도)으로 재산정한다는 서술로 수정
    - 새 하위 절 "행성 좌표 인접 구간 재배치"를 추가해 Turn_Angle_Limit(45도)·자기교차 없음(독립 검사)·`galaxy_bounds` 확장(`Rect2(-91, -87, 229, 229)`) 규칙 기록
    - _Requirements: 6.4_

- [x] 8. 기존 스모크 테스트를 새 조작 방식·좌표에 맞게 갱신
  - [x]* 8.1 `tests/csv_data_smoke.gd` 갱신
    - `travel.galaxy_bounds == Rect2(-115, -80, 230, 160)` 단언을 `Rect2(-91, -87, 229, 229)`로 교체
    - 모든 행성 좌표가 새 `galaxy_bounds`(+`radius` 여백) 안에 있는지 확인하는 단언 추가
    - _Requirements: 5.4_

  - [x]* 8.2 아우렐리아 좌표 하드코딩 참조 갱신
    - `tests/current_planet_smoke.gd`, `tests/navigation_hud_smoke.gd`, `tests/memory_navigation_smoke.gd`의 `Vector2(65, -30)`을 재산정된 아우렐리아 `galactic_position` 값(`Vector2(97, 71)`, 실제 값은 5.1의 산출 결과를 따른다)으로 교체
    - _Requirements: 6.5_

  - [x]* 8.3 `tests/map_navigation_ui_smoke.gd` 드래그 팬 시뮬레이션으로 전환
    - `map.scroll.scroll_horizontal = 400` 등 직접 대입 대신 `map._on_pointer_pressed()` → `map._on_pointer_moved()`(8px 이상 이동) → `map._on_pointer_released()` 직접 호출 또는 `InputEventMouseButton`/`InputEventMouseMotion` 주입으로 Drag_Pan 시뮬레이션
    - 포인터 이동 방향과 스크롤 오프셋 변경 방향 일치, 결과값이 4px 배수인지 단언(**Property 4 관련 기존 리사이즈 단언은 예시 기반으로 유지**)
    - 마커 위치 단언을 재산정된 좌표에 `galactic_to_screen()`을 적용한 값으로 갱신, 스크롤 가능 범위를 벗어나는 경우 clamp 이후 가시 위치 기준으로 단언
    - _Requirements: 7.1, 7.2, 7.3, 7.4_

- [x] 9. Final checkpoint - 전체 테스트 통과 확인
  - Ensure all tests pass, ask the user if questions arise.

## Notes

- `*`로 표시된 하위 작업(테스트)은 선택적이며, MVP를 위해 건너뛸 수 있다.
- 각 작업은 특정 요구사항 조항을 참조해 추적성을 보장한다.
- 체크포인트는 두 독립 변경(드래그 팬, 좌표 재배치)이 각각 안정화된 지점과 최종 통합 지점에 배치했다.
- Property 5, 6, 8, 9 테스트는 모두 `tests/planet_linear_layout_property.gd`라는 같은 파일에 추가되므로, 병렬 실행 스케줄러 관점에서는 서로 다른 wave로 분리했다(실제 내용은 독립적인 assertion 블록이다).
- Turn_Angle 제약(Property 5)과 자기교차 없음(Property 6)은 서로 독립적인 제약이다. 이전 설계의 "단조 투영값" 기반 접근에서는 자기교차 없음이 단조성의 논리적 귀결이었으나(옛 Property 7), 현재 Turn_Angle 기반 접근에서는 그렇지 않으므로 Property 6이 이를 별도로, 독립적으로 검증한다.
- Property 4(리사이즈에 따른 스크롤 가능 범위 일관성)는 `Control`/`ScrollContainer` 크기에 의존해 순수 함수로 재현하기 어려워, 신규 프로퍼티 테스트 대신 8.3의 기존 예시 기반 리사이즈 단언으로 계속 커버한다.

## Task Dependency Graph

```json
{
  "waves": [
    { "id": 0, "tasks": ["1.1", "4.1"] },
    { "id": 1, "tasks": ["1.2", "2.1", "2.3", "4.2", "5.1"] },
    { "id": 2, "tasks": ["2.2", "4.3", "8.2"] },
    { "id": 3, "tasks": ["4.4", "5.2"] },
    { "id": 4, "tasks": ["4.5", "7.1", "7.2", "8.1", "8.3"] }
  ]
}
```
