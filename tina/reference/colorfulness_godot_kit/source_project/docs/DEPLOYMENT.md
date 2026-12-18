# Colorfulness 현재 구현 안내서

> 정적 분석 및 실행 확인 기준: 2026-09-11. 기획 기준은 `GAME_DESIGN.md`, 상세 진행 상태는 `PROJECT_STATUS.md`, 다음 작업은 `IMPLEMENTATION_PLAN.md`를 따른다.

## 실행 기준

| 항목 | 현재 상태 |
| --- | --- |
| 엔진 | Godot 4.7, Forward Plus |
| 기본 씬 | `res://00 scene/main.tscn` |
| 화면 | 1920×1080 기준, `canvas_items`, `expand`, 정수 배율 |
| 입력 | `EtherClick` = 마우스 왼쪽 버튼 |
| 정적 데이터 | `03 data/{planets,memory,config,skins}/*.tres`, `03 data/tables/*.csv` |
| 저장 | `user://autosave.json`, 스키마 2, 0.5초 디바운스 자동 저장 |

## 현재 플레이 흐름

```mermaid
flowchart LR
    A["좌클릭 / 자동 생산"] --> B["EtherController"]
    B -->|"ether_generated"| C["PlayerState 에테르"]
    B --> D["EssenceController 응집도"]
    B --> E["MemorySystem 탐사"]
    D --> F["별빛 정수"]
    E --> G["기억 조각·파편"]
    G --> H["조사·복원"]
    H --> I["색채 에너지 / 다음 행성 해금"]
    I --> J["항해·성장"]
```

- 보유 에테르만 용량 제한을 받는다. 생성량 전체는 응집도와 탐사에 전달된다.
- 탐사는 Resource의 4개 등급 값과 CSV의 루미 관측 가중치를 사용한다.
- 기억 파편은 별빛 정수를 사용해 `조사`하고 `복원도`를 올린다. `복원 완료` 시 색채 에너지를 한 번 지급한다.
- 빛바랜 기억 복원은 다음 행성 궤적과 항해를 해금한다.
- 항해는 전체 예상 연료로 출발 가능 여부를 판단하고 실제 이동 거리만큼 에테르를 차감한다.
- 모듈, 파츠, 루미 레벨과 모든 핵심 진행은 자동 저장 후 복원된다. 진행 중 항해는 재개하지 않고 저장 좌표에서 정지한다.

## 메인 씬의 도메인 구성

```text
Main [bootstrap_memory.gd]
├─ Background / CurrentPlanet / Spaceship
├─ PlayerState
│  ├─ EtherController
│  └─ EssenceController
├─ MemorySystem
├─ SpaceshipUpgradeSystem
├─ SpaceshipPartsSystem
├─ NavigationSystem
├─ LumiSystem
├─ SaveSystem
├─ Canvas (자원, 응집, 항해 HUD, 기억·업그레이드 패널, 획득 토스트)
└─ Map [CsvMap]
```

`bootstrap_memory.gd`가 시스템 간 signal을 연결한다. UI는 상태 signal을 구독하거나 명령 메서드를 호출할 뿐 재화나 진행 필드를 직접 수정하지 않는다.

## 핵심 규칙의 데이터 위치

| 데이터 | 파일 |
| --- | --- |
| 행성과 탐사 범위 | `03 data/planets/*.tres` |
| 빛바랜 기억 비용 | `03 data/memory/*_origin.tres` |
| 기억 파편 정의와 보상 | `03 data/memory/*.tres` |
| 탐사 등급·조사 비용·재탐지 시간 | `03 data/config/memory_system.tres` |
| 응집·수집 시간 | `03 data/config/economy.tres` |
| 메인 모듈 | `03 data/tables/spaceship_upgrades.csv` |
| 우주선 파츠 | `03 data/tables/spaceship_parts.csv` |
| 항해 연료·속도·보호 시간 | `03 data/config/travel.tres` |
| 루미 관측·분석 | `03 data/tables/lumi_observation.csv`, `03 data/tables/lumi_analysis.csv` |

현재 콘텐츠는 테라와 아우렐리아 두 행성이다. 형식별 편집과 검증은 `03 data/README.md`를 참조한다.

## 검증

최소 검증과 런타임 스모크는 저장소의 `agents.md` 명령을 따른다. 자동 저장을 사용하는 테스트를 연속 실행할 때는 테스트마다 사용자 데이터 디렉터리를 분리한다.

픽셀 UI는 비정수 화면 배율을 허용하지 않는다. 1920×1080에서는 1배, 3840×2160에서는 2배로 표시하며, 2560×1440처럼 정확한 확대 배율이 나오지 않는 화면에서는 1배 좌표계의 표시 영역을 넓혀 대응한다. 1920×1080보다 작은 창은 현재 기준 레이아웃의 지원 범위 밖이며, 축소가 필요해지면 더 작은 논리 기준 해상도와 전용 레이아웃 검증을 별도 작업으로 도입한다.

핵심 헤드리스 테스트:

- `tests/csv_data_smoke.gd`
- `tests/core_loop_smoke.gd`
- `tests/ui_pixel_scale_smoke.gd`
- `tests/memory_navigation_smoke.gd`
- `tests/navigation_session_smoke.gd`
- `tests/navigation_parts_smoke.gd`
- `tests/lumi_observation_smoke.gd`
- `tests/save_system_smoke.gd`
- `tests/current_planet_smoke.gd`
- `tests/navigation_hud_smoke.gd`
- `tests/spaceship_upgrade_smoke.gd`

GPU 렌더 검증은 `tests/planet_pixels_render.gd`와 `tests/background_pixels_render.gd`를 사용한다.
