# 프로젝트 구조와 아키텍처

상세 근거는 `docs/ARCHITECTURE.md`, 현재 구현 안내는 `docs/DEPLOYMENT.md`를 따른다.

## 폴더 규칙

숫자 접두 폴더 이름과 공백을 그대로 유지한다. 경로는 `res://01 script/...` 형태다.

```text
00 scene/        main.tscn (기본 씬)
01 script/
  Core/          PlayerState, EtherController, EssenceController, NavigationSystem,
                 TravelSession, SpaceshipUpgradeSystem, SpaceshipPartsSystem, LumiSystem,
                 SaveSystem, Spaceship, Background, EconomyNumber/Format, 정의 Resource
  Data/          CsvReader, CsvGameDataLoader
  Memory/        MemorySystem, MemoryPiece, PlanetCatalog, CsvMap, CurrentPlanet, 기억 정의
  Skins/         SkinCatalog, SkinSelectionState, 선체·모듈·광원·엔진 효과 정의
  UI/            읽기 전용 표시 노드와 업그레이드 dock
02 sprite/       텍스처
03 data/         정적 정의 (planets, memory, config, skins, tables)
04 font/         ui_theme.tres (Mona 픽셀 폰트)
05 components/   재사용 씬 (spaceship/, UI/)
addons/          csv_data_tools 플러그인
tests/           헤드리스 스모크 + GPU 렌더 검증 스크립트
tools/           pixel_planets 생성기 (MIT)
docs/            기획·아키텍처·상태 문서
```

## 메인 씬 구성

```text
Main [bootstrap_memory.gd]   씬 조립자. 게임 규칙을 직접 계산하지 않는다.
├─ Background / CurrentPlanet / Spaceship
├─ PlayerState
│  ├─ EtherController
│  └─ EssenceController
├─ MemorySystem
├─ SpaceshipUpgradeSystem / SpaceshipPartsSystem
├─ NavigationSystem
├─ LumiSystem
├─ SaveSystem
├─ Canvas (재화, 응집, 항해 HUD, 기억·업그레이드 패널, 획득 토스트)
└─ Map [CsvMap]
```

## 도메인 소유권

각 시스템이 자기 상태를 소유하고, 다른 시스템의 필드를 직접 수정하지 않는다.

| 시스템 | 소유 범위 |
| --- | --- |
| `PlayerState` | 에테르·별빛 정수·색채 에너지의 유일한 변경 지점. 용량 제한과 비용 검증 |
| `EtherController` | 클릭·자동 생산 → 정수 에테르 생성 이벤트. UI 클릭을 생산으로 처리하지 않는다 |
| `EssenceController` | 응집도 누적, 수집 타이머, 별빛 정수 생성 |
| `MemorySystem` | 탐사, 드롭, 복원도, 색채 보상, 궤적 기록과 항해 해금 |
| `CsvMap` | 표시와 사용자 의도 signal 발행. 자원·기억 상태를 수정하지 않는다 |
| `NavigationSystem` | 출발 가능 비용 계산, 이동 거리만큼 에테르 차감, 세션과 우주선 연결 |
| `TravelSession` | 출발지·목적지·보호 단계·복귀·누적 이동 거리·연료 청구량. 우주선을 직접 움직이지 않는다 |
| `SpaceshipPartsSystem` | 파츠 진행 상태와 효과. 합성장치 상한 증가는 자신을 제외한 전체 업그레이드에 전달 |
| `LumiSystem` | 관측 가중치, 분석 복원도 보너스, 색채 비용, 100레벨 상한 |
| `SaveSystem` | 자동 저장 예약과 `import_state()` 위임. 정적 정의는 저장하지 않는다 |

## 이벤트 설계

- Godot signal 기반의 명시적 Observer 구조를 쓴다. 발행자는 도메인 소유자이고,
  시스템 간 연결은 `bootstrap_memory.gd`와 각 UI의 `setup()`에서만 한다.
- **전역 Event Bus는 도입하지 않는다.** 여러 독립 씬을 넘는 횡단 이벤트가 실제로 반복될 때만
  이벤트 종류를 제한한 Bus 도입을 검토하고, 입력 command와 상태 변경 event를 같은 Bus에 섞지 않는다.
- UI는 상태 변경 signal을 구독하거나 명령 메서드를 호출할 뿐, 게임 상태를 직접 바꾸지 않는다.
- 재화 변경은 `PlayerState`의 `credit_*` / `try_spend_*` 메서드만 사용한다.
- 에테르 생산량은 항상 응집도와 탐사도로 전달한다. 보유 에테르만 용량 제한을 받는다.

주요 흐름:

```text
EtherController --ether_generated--> PlayerState / EssenceController / MemorySystem
EssenceController --star_essence_generated--> PlayerState
MemorySystem --상태 signal--> Map / MemoryCollectionPanel / AcquisitionToast
CsvMap --항해 요청·취소--> NavigationSystem --TravelSession--> Spaceship
Spaceship --항해 상태--> Background / CsvMap / CurrentPlanet
SaveSystem --export/import--> 각 도메인
```

## 상태 분리

- 정적 정의(Resource/CSV)와 플레이 중 진행 상태(`MemoryPiece`, 행성 상태)를 섞지 않는다.
- 공유 Resource의 속성을 런타임에 직접 변경하지 않는다.
- 저장에는 정의 ID와 선택 키만 담는다.

## UI 트리 제약

- **현재 화면의 UI 레이아웃과 노드 이름·계층은 변경하지 않는다.** 새 표시가 필요하면 기존 패널의
  동적 항목을 우선 사용하고, 트리 변경이 필요하면 먼저 대안을 문서화한다.
- `Main` 아래 `Gameplay`/`Presentation` 컨테이너 분리안은 `NodePath`를 바꾸므로,
  기능 작업과 묶지 않고 별도 마이그레이션으로 진행한다.
- 레거시 파일은 활성 씬·리소스 참조가 없음을 확인한 뒤 별도 변경으로 제거하고,
  삭제 전에 문서의 참조도 함께 갱신한다.

## 코드 품질

- 공개 signal·명령 메서드에는 책임 또는 비자명한 규칙만 한두 줄로 주석 처리한다.
  이름으로 알 수 있는 변수 설명이나 3줄 이상의 장황한 주석은 쓰지 않는다.
- 새 규칙에는 헤드리스 테스트 또는 재현 가능한 수동 확인 절차를 함께 추가한다.
