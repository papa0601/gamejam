# Requirements Document

## Introduction

이 스펙은 두 가지 독립적인 개선을 다룬다.

- **A. 지도 조작 방식 전환**: `CsvMap`의 지도 스크롤을 마우스 휠·Shift+휠·스크롤바 방식에서 클릭 후 드래그(팬) 방식으로 전환한다. 기존 4px 그리드 스냅 규칙은 유지하고, 행성 마커 클릭(선택)과 드래그 팬 제스처가 서로 충돌하지 않도록 이동 거리 임계값으로 구분한다.
- **B. 행성 좌표 재배치**: `03 data/planets/*.tres`의 `galactic_position` 좌표를, `PlanetCatalog.planets` 배열 순서(해금 순서: 테라 → 네레움 → 코발티스 → 아줄라 → 펠라지아 → 아우렐리아 → 비올라 → 이리스 → 녹티스 → 오르피아)를 따라 이었을 때 인접한 3개 행성씩 방향이 급격히 꺾이지 않고(Turn_Angle ≤ 45도) 자기 교차가 없도록 10개 행성 전체를 재배치한다. 아우렐리아의 기존 좌표 고정 제약도 이번 작업으로 해제하고 문서를 함께 갱신한다.

## Glossary

- **CsvMap**: `01 script/Memory/csv_map.gd`에 정의된 지도 노드. 스크롤·행성 마커·항해 요청 UI를 담당한다.
- **Map_Scroll**: `CsvMap`의 `Canvas/Scroll` 노드(ScrollContainer). 지도 콘텐츠(`PlanetMarkers`)의 가시 영역과 스크롤 오프셋을 관리한다.
- **Planet_Marker**: `CsvPlanetMarker`(Button 파생) 인스턴스. 지도 위에서 행성을 표시하고 클릭으로 선택 신호를 발행한다.
- **Drag_Pan**: 마우스 버튼을 누른 상태로 포인터를 이동해 Map_Scroll의 스크롤 오프셋을 갱신하는 조작이다.
- **Drag_Threshold**: 마우스 버튼을 누른 지점에서 포인터가 이동한 거리가 이 값 이상일 때만 Drag_Pan으로 판정하는 기준값(8px)이다.
- **UI_Grid**: 지도 UI 좌표·스크롤 오프센을 4px 단위로 정렬하는 기존 스냅 단위(`UI_GRID` 상수)다.
- **Planet_Catalog**: `PlanetCatalog` 리소스(`03 data/planets/catalog.tres`). `planets` 배열 순서가 행성 해금 순서다.
- **Galactic_Position**: `CsvPlanetData.galactic_position`. 각 행성의 은하 좌표(Vector2)다.
- **Galaxy_Bounds**: `CsvMap.galaxy_bounds`(기본값 `DEFAULT_GALAXY_BOUNDS`). 은하 좌표를 지도 화면 좌표로 변환할 때 사용하는 사각 영역이다.
- **Catalog_Path**: Planet_Catalog의 `planets` 배열 순서대로 각 행성의 Galactic_Position을 선분으로 이은 경로다.
- **Self_Crossing**: Catalog_Path를 구성하는 임의의 두 선분(인접하지 않는 구간)이 서로 교차하는 상태다.
- **Turn_Angle**: 카탈로그 순서상 연속된 3개 행성(i-1, i, i+1)에 대해, 선분(i-1의 Galactic_Position → i의 Galactic_Position)의 방향과 선분(i의 Galactic_Position → i+1의 Galactic_Position)의 방향 사이의 각도(0도~180도, 절대값)다.
- **Turn_Angle_Limit**: Turn_Angle이 초과할 수 없는 기준값(45도)이다.

## Requirements

### Requirement 1: 드래그 기반 지도 팬

**User Story:** 플레이어로서, 마우스로 지도를 클릭한 뒤 드래그해서 지도를 이동하고 싶다. 그래야 마우스 휠 없이도 직관적으로 지도를 탐색할 수 있다.

#### Acceptance Criteria

1. WHEN 사용자가 Map_Scroll의 콘텐츠 영역에서 왼쪽 마우스 버튼을 누른 채 포인터를 버튼을 누른 시작 위치로부터 Drag_Threshold(8px) 이상 이동시키면, THE CsvMap SHALL Drag_Pan을 시작한다.
2. WHILE Drag_Pan이 진행 중이면, THE CsvMap SHALL 매 포인터 이동 이벤트마다 "드래그 시작 시점의 스크롤 오프셋 − (현재 포인터 위치 − 드래그 시작 시점의 포인터 위치)" 공식에 따라 1:1 픽셀 비율로 스크롤 오프셋을 계산한다.
3. WHILE Drag_Pan이 진행 중이면, THE CsvMap SHALL 매 포인터 이동 이벤트마다 계산된 스크롤 오프셋을 Map_Scroll의 스크롤 가능 범위(최소 0, 최대는 콘텐츠 크기와 가시 영역 크기의 차)로 먼저 제한하고, 그 뒤 제한된 값을 UI_Grid 단위로 스냅하여 Map_Scroll의 스크롤 오프셋에 반영한다.
4. WHILE Drag_Pan이 진행 중이면, THE CsvMap SHALL 포인터 위치가 Map_Scroll의 콘텐츠 영역 경계를 벗어나더라도 왼쪽 마우스 버튼이 놓이기 전까지 Drag_Pan을 계속 유지한다.
5. WHEN 사용자가 Drag_Pan 중 왼쪽 마우스 버튼을 놓으면, THE CsvMap SHALL Drag_Pan을 종료하고 스크롤 오프셋을 마지막으로 계산된 값으로 유지한다.

### Requirement 2: 행성 마커 클릭과 드래그 팬의 제스처 구분

**User Story:** 플레이어로서, 행성 마커를 클릭해 선택하는 동작과 지도를 드래그해서 이동하는 동작이 서로 방해하지 않기를 원한다.

#### Acceptance Criteria

1. WHEN 사용자가 Planet_Marker 위에서 마우스 버튼을 누른 뒤, 누른 시점부터 버튼을 놓는 시점까지 관측된 포인터 이동 거리의 최댓값이 Drag_Threshold 미만이고, 버튼을 놓는 시점의 포인터 위치가 해당 Planet_Marker의 영역 내에 있으면, THE CsvMap SHALL 해당 Planet_Marker의 선택 신호(`planet_selected`)를 발행한다.
2. WHEN 사용자가 Planet_Marker 위에서 마우스 버튼을 누른 뒤 누른 시점의 포인터 위치로부터의 이동 거리가 Drag_Threshold 이상이 되면, THE CsvMap SHALL Drag_Pan을 시작하고, 이후 버튼을 놓을 때까지 이동 거리가 다시 Drag_Threshold 미만으로 줄어들더라도 해당 제스처 동안 Drag_Pan 상태를 유지하며 Planet_Marker의 선택 신호를 발행하지 않는다.
3. IF 마우스 버튼을 누른 시작 위치가 Map_Scroll의 콘텐츠 영역 밖(예: 왼쪽 정보 패널)이면, THEN THE CsvMap SHALL Drag_Pan을 시작하지 않는다.

### Requirement 3: 기존 조작 수단 제거 및 안내 문구 갱신

**User Story:** 플레이어로서, 더 이상 사용하지 않는 조작 안내를 보고 혼란스럽지 않기를 원한다.

#### Acceptance Criteria

1. WHEN 사용자가 Map_Scroll 영역에서 마우스 휠 입력을 발생시키면(Shift 키를 함께 누른 경우를 포함한다), THE CsvMap SHALL Map_Scroll의 스크롤 오프셋을 입력 발생 직전 값으로 유지한다.
2. THE CsvMap SHALL Map_Scroll의 콘텐츠 크기가 가시 영역을 초과하는 경우를 포함해 가로·세로 스크롤바를 표시하지 않는다.
3. WHEN Requirement 1~2에 따라 지도 조작 방식이 클릭 후 드래그(Drag_Pan)로 전환되면, THE CsvMap SHALL 안내 라벨(Hint)의 텍스트에서 마우스 휠·Shift+휠·스크롤바를 언급하는 기존 문구를 제거하고, 마우스 버튼을 누른 채 포인터를 이동해 지도를 이동하는 조작 방법을 설명하는 문구로 대체한다.

### Requirement 4: 드래그 팬 동작의 기존 지도 기능 유지

**User Story:** 플레이어로서, 조작 방식이 바뀌어도 현재 위치 확인·중앙 이동·행성 선택 정보 등 기존 지도 기능이 그대로 동작하기를 원한다.

#### Acceptance Criteria

1. WHEN `center_on_ship()`이 호출되고 유효한 우주선 참조가 존재하면, THE CsvMap SHALL Drag_Pan 조작 방식 변경과 무관하게 우주선 위치가 Map_Scroll 가시 영역의 화면 중심에 오도록 스크롤 오프셋을 계산하고 UI_Grid 단위로 스냅해 이동한다.
2. IF `center_on_ship()`이 호출된 시점에 유효한 우주선 참조가 존재하지 않으면, THEN THE CsvMap SHALL 스크롤 오프셋을 변경하지 않는다.
3. WHILE 지도 창 크기(viewport)가 변경되는 상태이면, THE CsvMap SHALL Map_Scroll의 콘텐츠 크기를 PlanetMarkers 전체를 포함하는 크기로 재계산하고, 스크롤 가능 범위를 최소 0, 최대는 해당 콘텐츠 크기와 가시 영역 크기의 차로 재계산한다.
4. THE CsvMap SHALL Drag_Pan 조작 이후에도 Planet_Marker의 화면 좌표가 `galactic_to_screen()` 매핑 함수의 계산 결과와 동일하게 유지되도록 한다(마커 좌표 계산 로직 자체는 변경하지 않는다).

### Requirement 5: 카탈로그 순서 기준 행성 좌표 인접 구간 직선 재배치

**User Story:** 플레이어로서, 지도에서 행성 해금 순서를 따라갈 때 경로가 스스로 꼬이지 않고 하나의 진행 방향으로 곧게 이어지는 느낌을 원한다.

#### Acceptance Criteria

1. THE Planet_Catalog SHALL 카탈로그 순서상 연속된 3개 행성(테라-네레움-코발티스, 네레움-코발티스-아줄라, ..., 이리스-녹티스-오르피아까지 총 8개의 연속 3행성 조합) 각각에 대해, 해당 조합의 Turn_Angle이 Turn_Angle_Limit(45도) 이하가 되도록 Galactic_Position 값을 정의한다.
2. FOR ALL Catalog_Path를 구성하는 임의의 두 비인접 선분 조합에 대해, THE Catalog_Path SHALL Self_Crossing이 발생하지 않는다(직선성 검증 property).
3. THE Planet_Catalog SHALL 재배치된 Galactic_Position 값을 적용한 후에도 각 행성 Resource의 `is_valid_definition()` 결과가 참(true)을 유지하도록 유효한 정의를 유지한다.
4. IF 재배치된 Galactic_Position 값 중 하나 이상이 기존 Galaxy_Bounds(`DEFAULT_GALAXY_BOUNDS`) 밖에 위치하거나, 각 행성의 `radius` 필드 값만큼 확장된 여백(해당 행성의 Galactic_Position을 중심으로 `radius` 값을 반경으로 하는 영역)이 기존 Galaxy_Bounds를 벗어나면, THEN THE CsvMap SHALL Galaxy_Bounds를 모든 행성의 Galactic_Position과 각 행성의 `radius` 값만큼 확장된 여백을 포함하도록 갱신된 값으로 정의한다.

### Requirement 6: 아우렐리아 좌표 고정 제약 해제 및 문서 갱신

**User Story:** 콘텐츠 기획자로서, 아우렐리아 좌표를 포함해 전체 좌표가 새 직선 배치 규칙을 따르되, 문서가 실제 좌표 배치 규칙과 일치하기를 원한다.

#### Acceptance Criteria

1. THE Planet_Catalog SHALL 아우렐리아의 Galactic_Position을 다른 9개 행성과 동일하게, 기존 좌표(65, -30) 고정 여부와 무관하게 예외 없이 Requirement 5의 인접 구간 꺾임 각도 제한 규칙에 따라 재산정한 값으로 정의한다.
2. WHEN 좌표 재배치가 완료되면, THE 문서(`docs/GAME_DESIGN.md`) SHALL "카탈로그 순서가 해금 순서이며 아우렐리아는 6번째 행성으로 기존 ID와 좌표를 유지한다"는 기존 서술 중 좌표 유지 부분을 예외 없이 삭제하거나 인접 구간 꺾임 각도 제한 규칙을 반영한 서술로 갱신하고, ID(해금 순서 6번째) 유지 서술만 남긴다.
3. WHEN 지도 조작 방식이 변경되면, THE 문서(`docs/GAME_DESIGN.md`) SHALL "오른쪽 지도는 휠·Shift+휠·스크롤바로 탐색한다"는 기존 서술을 클릭-드래그 팬 방식 서술로 갱신한다.
4. WHEN 지도 조작 방식이 변경되면, THE 문서(`docs/ARCHITECTURE.md`) SHALL "오른쪽 ScrollContainer만 스크롤한다"는 기존 서술을 클릭-드래그 팬 방식 서술로 갱신한다.
5. WHEN 좌표 재배치가 완료되면, THE 테스트(`tests/current_planet_smoke.gd`, `tests/navigation_hud_smoke.gd`, `tests/memory_navigation_smoke.gd`) SHALL 아우렐리아 Galactic_Position을 나타내는 하드코딩된 `Vector2(65, -30)` 값을 재산정된 아우렐리아 좌표 값으로 갱신한다.

### Requirement 7: 스모크 테스트 갱신

**User Story:** 개발자로서, 조작 방식과 좌표 배치가 바뀐 뒤에도 기존 스모크 테스트가 실제 동작을 검증하기를 원한다.

#### Acceptance Criteria

1. WHEN `tests/map_navigation_ui_smoke.gd`가 지도 드래그 팬 동작을 검증할 때, THE 테스트 SHALL `scroll_horizontal`/`scroll_vertical` 값을 직접 대입하는 대신 마우스 버튼 누름 → Drag_Threshold를 초과하는 포인터 이동 → 마우스 버튼 놓음 순서의 입력 이벤트 주입 또는 CsvMap의 Drag_Pan 처리 함수에 대한 동등한 직접 호출로 스크롤 오프셋 변경을 검증하도록 갱신된다.
2. WHEN 1번 기준의 드래그 팬 시뮬레이션이 완료되면, THE 테스트(`tests/map_navigation_ui_smoke.gd`) SHALL 포인터 이동 방향과 Map_Scroll 스크롤 오프셋 변경 방향이 일치하는지 단언하고, 변경된 오프셋 값이 UI_Grid(4px) 단위로 스냅되었는지 단언한다.
3. THE 테스트(`tests/map_navigation_ui_smoke.gd`) SHALL Planet_Marker 위치 검증 단언문의 기대값을, 재배치된 Galactic_Position에 `galactic_to_screen()` 매핑을 적용해 도출한 화면 좌표값으로 산정하도록 갱신된 좌표와 일치를 유지한다.
4. IF `galactic_to_screen()`으로 도출한 Planet_Marker의 기대 화면 좌표가 Map_Scroll의 스크롤 가능 범위(경계) 밖에 위치하면, THEN THE 테스트(`tests/map_navigation_ui_smoke.gd`) SHALL Requirement 1의 오프셋 제한 규칙이 적용된 후의 예상 가시 위치를 기준으로 해당 마커 위치를 단언한다.
