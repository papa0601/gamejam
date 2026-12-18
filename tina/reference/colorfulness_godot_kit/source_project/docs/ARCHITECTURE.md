# Colorfulness 리팩토링 아키텍처

## 행성 씬·대사 계층 변경 근거 (2026-09-21)

행성별 장식·광원·NPC의 수명을 함께 관리하기 위해 CurrentPlanet/Surface를
공통 PlanetView의 Surface로 이전하고 행성별 상속 씬을 사용한다. 단일 Sprite2D에
모든 요소를 붙이는 대안은 행성별 에디터 편집과 교체 시 구독 해제가 어려워 사용하지 않는다.
기존 UI 노드와 배치는 유지하고 Canvas 아래 DialoguePresentation을 추가한다.
기존 패널의 동적 항목만 사용하는 대안은 우측 루미와 월드 NPC에 연결된 말풍선을
표현할 수 없어 사용하지 않는다. 이 변경은 사용자 승인된 행성·대사 계획에 따른다.
현재 픽셀 기준은 4px이며 이전 문서의 8px 설명보다 실제 구현과 이 기준이 우선한다.

## 현재 구조

### 표시 순서와 퀘스트 가시성 (2026-09-30)

복원 목록·도감의 공유 카드는 memory_card.tscn에서 레이아웃·폰트·이미지 영역을
미리 구성한다. 스크립트만으로 같은 Control을 생성하는 대안은 에디터 미리보기와
레이아웃 변경 확인이 어려우므로 씬을 인스턴스화한다. memory_card.gd는 표시 데이터
주입과 빈 이미지 영역의 그리기만 담당하며 클릭 연결·복원 상태는 패널이 소유한다.
기존 동적 카드의 Content/SpriteSlot·Name·Status 경로와 4px 배치를 유지한다.

2026-10-07 빈 기억 목록의 첫 진입 수정: GridContainer의 빈 상태 Label도
SIZE_EXPAND_FILL을 사용한다. 자동 줄바꿈 Label의 최소 폭만으로 열을 배치하면
폭 1px가 되어 안내 문구가 세로로 늘어난다. 카드가 있는 경우뿐 아니라 새 게임의
빈 조각·파편 탭과 1배·2배 첫 진입을 tests/memory_grid_smoke.gd로 검증한다.

2026-10-07: 도감도 하단 조각·파편 탭으로 종류를 분리한다. 탭은 현재 목록 또는
도감 모드를 유지하며, 도감 상세에서 탭을 누르면 해당 종류의 도감으로 이동한다.
도감 상세의 이전·도감으로 버튼은 선택 종류의 도감으로 복귀한다. 도감의 기존
Footer/CategoryButton은 복원 목록으로 돌아가는 버튼으로 재사용한다. 각 종류의
미획득 정보 숨김·2열 카드·읽기 전용 상세·복원 완료 집계는 유지한다.

기억 패널 진입 간소화: 패널을 열면 빛바랜 기억 조각 목록을 바로 표시하며,
목록의 닫기는 패널을 닫고 상세의 이전은 선택한 종류의 목록으로 돌아간다.
기존 CategoryView/CategoryButtons의 버튼은 경로를 보존해 하단 상시 탭으로
재사용한다. 별도 종류 선택 화면을 유지하는 대안은 진입 클릭을 줄이지 못하므로
사용하지 않는다. 기존 Description·Fill은 숨기고 CategoryView를 VBox의 마지막
형제로 정렬한다. ItemList는 동일 경로의 GridContainer로 바꾸어 목록을 2열로
표시한다. 패널은 중앙 기준을 유지해 640×704px로 확장한다. 256px 카드 두 행과
8px 간격을 위한 스크롤 최소 높이는 520px다. 카드에는 128px 이미지 공간·이름·레벨·복원도를 두며 클릭하면 기존 상세를 연다.
정의의 texture가 없으면 빈 이미지 영역을 표시한다. 도감은 기존 목록 영역의
2열 카드와 Footer/CategoryButton(전체 도감)을 재사용한다. 미획득 카드의
이름·이미지·레벨은 숨기고 행성명도 기존 발견 조건을 따른다. 도감 카드 클릭은
읽기 전용 상세를 열어 설명과 레벨별 복원 완료 개수를 표시하며 이전은 도감으로
돌아간다. 도감 미리보기에서 조사·복원을 실행하지 않는다. 새 정적 노드를
추가하거나 기억 데이터·조사·복원 규칙을 변경하지 않는다.

기존 이름·부모 경로·좌표를 유지하고 형제 순서와 z_index만 정리한다.
월드는 레이어 0, 기존 CanvasLayer는 명시적으로 레이어 1이다. 월드 순서는
Nebula(-100), StarField(-90), 행성 Surface(0), 장식·NPC(10), 불꽃(20),
선체(30), 모듈(선체 상대 +1), 응집도 파이프(40)다. 파이프는 UI 계기 장식이나
기존 Background/Sprite2D 경로와 월드 조명 동작을 보존한다.

UI는 상시 HUD(0), 색채 상세(10), 대화 버튼(20), 말풍선(상대 +1),
작업 패널·지도(40), 획득·개방 알림(60), 퀘스트 입력 차단 영역(80),
퀘스트 안내·건너뛰기(81) 순이다. TutorialPresenter는 DialoguePresentation의
상대 +60, 안내 HBoxContainer는 Presenter의 상대 +1이다. 퀘스트 안내에는
불투명 배경과 1px 테두리를 그려 기존 패널·지도 위에서도 읽을 수 있게 한다.
위치·크기·글꼴·픽셀 배율은 유지한다. 지도 고정 정보 패널은 지도 상대 +10으로
행성 선택 표시(+1)와 현재 우주선 마커(+2)보다 앞에 둔다.

z_index는 입력 순서를 바꾸지 않는다. CanvasLayer의 형제 순서를 Map → Canvas로
두고 Canvas 루트의 mouse_filter는 IGNORE로 설정한다. main_canvas.gd는 지도 표시 중
가려진 HUD와 작업 패널 하위 Control의 mouse_filter를 임시 IGNORE로 바꾸고 닫을 때
원래 값으로 복원한다. 대사 표시와 알림은 제외하여 지도 위 안내 입력을 유지한다.
NPC 재연결 시 말풍선을 정렬한 뒤 TutorialPresenter를 마지막 자식으로 다시 정렬한다.
기존 목표 버튼·대사·뒤로가기의 입력 구멍과 패널 개방 시 대사 중단 정책은 유지한다.

검증: tests/presentation_order_smoke.gd는 지도와 기억 패널 위 안내 표시 우선순위,
건너뛰기와 지도 닫기 버튼의 실제 hover, 가려진 HUD 입력 복구, NPC 재연결 뒤
정렬 및 지도 정보 패널·불꽃의 순서를 확인한다. tests/tutorial_ui_smoke.gd로
1배·2배 안내 대상 클릭과 입력 차단 회귀를 확인한다.
tests/presentation_order_render.gd는 기억 패널·지도 위의 1배 안내와 지도 위의
2배 안내를 PNG로 저장하고, 안내 배경 픽셀이 하위 UI에 가려지지 않았는지 검사한다.

행성 월드 표현은 `CsvPlanetData.world_scene`의 개별 상속 씬을 사용한다.
`CurrentPlanet`은 교체·항해 연출과 상호작용 가능 상태를, `PlanetView`는 지형·장식·광원·NPC 기준점을 소유한다.
대사는 `CsvReader → DialogueCatalog → DialogueDirector → DialoguePresentation/DialogueBubble`로 전달한다.
조립자는 도메인 사건, 사용자 의도, 패널 가림과 교환 결과 계약을 명시적으로 연결한다.
대사 상태는 저장하지 않으며 루미 업그레이드 도메인과 분리한다. 상세 계약과 편집법은 `PLANETS_AND_DIALOGUE.md`를 따른다.

응집도와 정수 추출은 기존 ProgressBar 노드에 fill_liquid.gdshader를 적용한다.
정수 추출은 응집도 오른쪽에 세로로 배치하며 사용자가 조정한 (208,8)~(268,108) 좌표를 유지한다.
진행 값·용량은 기존 Range와 도메인 signal을 유지하고 노드별 ShaderMaterial로 분리한다.
셰이더는 실제 Control 크기를 4px로 양자화하며 아래에서 위로 채운다.
외형은 05 components/UI/materials의 두 ShaderMaterial Resource와 main 씬의 스타일에 저장한다.
@tool 스크립트가 에디터 미리보기 진행률을 제공하며 실행 중에는 재질을 복제하고 진행률·크기만 동기화한다.
편집 절차는 docs/LIQUID_UI.md를 따른다.
light_gradient는 채워진 영역과 그 주변 기본 16px에 발광을 합성한다. UI PointLight를 추가하지 않는다.
셰이더의 정점 확장으로 발광 공간을 확보하므로 UI 노드 계층·배치·입력 영역은 바뀌지 않는다.
에디터에서는 Local To Scene을 끈 원본 재질을 연결하고 재질 교체·변경 시 미리보기를 갱신한다.

월드 그래픽과 광원은 캔버스 레이어 0, UI·맵은 기존 CanvasLayer의 레이어 1을 사용한다.
모듈·엔진 PointLight2D의 range_layer_min/max는 모두 0으로 제한한다.
광원 범위를 확대해도 UI·맵은 조명을 받지 않는다. 레이어 분리는 노드 경로와 UI 배치를 변경하지 않는다.

### 항해 엔진 효과

Spaceship/Fire 경로와 AnimatedSprite2D 타입은 유지하며 광원 자식을 포함하는
재사용 fire.tscn으로 추출한다. 직접 main에 광원을 흩어 놓는 대신 효과 씬이
애니메이션과 광원의 수명을 함께 관리한다. 조립자가 항해 상태와 선체 스킨 변경을 연결한다.

### 스킨과 모듈 씬 확장

스킨은 키 기반 카탈로그의 정적 Resource와 저장되는 선택 상태를 분리한다.
모듈의 직접 draw 명령은 개별 광원과 접촉점을 소유할 수 없으므로 기존
Spaceship/Sprite2D 아래에 공통 모듈 씬을 인스턴스화한다. 기존 독립 광원 두 개는
모듈 씬의 광원 정의로 이전해 중복 조명을 막는다. UI 계층과 항해 스크립트는 유지한다.

`Main`은 씬 조립자이며, 게임 규칙을 직접 계산하지 않는다. `bootstrap_memory.gd`가 도메인 signal을 연결하고 UI는 읽기 전용 observer로 동작한다.
활성 `main.tscn`은 행성·기억을 `03 data/planets`, `03 data/memory`의 Resource에서 읽고, 단일 밸런스 설정은 `03 data/config`에서 읽는다. 반복되는 모듈·파츠·루미 표는 `03 data/tables`의 CSV를 사용한다. 형식별 책임은 `03 data/README.md`를 따른다.

```text
EtherController --ether_generated(amount)--> PlayerState (보유량만 용량 제한)
                                       ├--> EssenceController (응집도)
                                       └--> MemorySystem (현재 행성 탐사도)
EssenceController --star_essence_generated--> PlayerState
MemorySystem --상태 signal--> Map / MemoryCollectionPanel / AcquisitionToast
CsvMap --항해 요청/취소 signal--> NavigationSystem --TravelSession·거리 연료--> Spaceship
SpaceshipPartsSystem --파츠 효과--> PlayerState / Spaceship / SpaceshipUpgradeSystem
LumiSystem --관측/분석 보정--> MemorySystem
SaveSystem --상태 export/import--> PlayerState / MemorySystem / 업그레이드·파츠·루미 / Spaceship
Spaceship --항해 상태 signal--> Background / CsvMap
CurrentPlanet / MemorySystem / LumiSystem --도착·복원·구매 사건--> DialogueDirector --> DialoguePresentation
도착·기억·구매 signal --> ProgressionSystem (개방) / QuestSystem (목표·보상) --> TutorialPresenter
MemorySystem --항로 해금 signal--> EncounterSystem / EssenceFacility (조립자 경유)
CsvMap --탐지기·시설 요청 signal--> EncounterSystem / EssenceFacility (조립자 경유)
EncounterSystem --회수--> PlayerState (항해 소재) <--시설 파츠 비용-- EssenceFacility
```

- `PlayerState`: 에테르, 별빛 정수, 색채 에너지의 변경 지점. 용량 제한과 비용 검증을 담당한다.
- `EtherController`: 클릭·자동 생산을 정수 에테르 생성 이벤트로 바꾼다. UI 클릭은 생산으로 처리하지 않는다.
- `EssenceController`: 생성량 전체를 응집도로 누적하고, 기준 도달 시 수집 타이머 후 별빛 정수를 생성한다.
- `MemorySystem`: 탐사, 드롭, 복원도, 색채 보상, 기억 복원 뒤의 항해 해금을 소유한다.
- `CsvMap`: 표시와 사용자 의도를 signal로 발행한다. 자원이나 기억 상태를 수정하지 않는다. 항해 중 목적지를 선택하면 조립자가 `NavigationSystem.try_change_destination()`으로 전달하고, 정지 중 선택은 `try_start_travel()`로 전달한다.
- `NavigationSystem`: 거리·연료 효율로 전체 출발 가능 비용을 계산하고, `TravelSession`의 보호 구간·복귀·실제 이동량을 관리하면서 이동 거리만큼 에테르를 차감한다. 항해 중 에테르가 0이면 현재 위치에서 즉시 정지한다.
- `TravelSession`: 한 번의 항해에 대한 출발지·목적지·보호 단계·복귀 상태·누적 이동 거리와 연료 청구량을 소유한다. 우주선 객체를 직접 움직이지 않는다.
- `SpaceshipPartsSystem`: 파츠 진행 상태와 효과를 소유한다. 합성장치의 상한 증가는 자신을 제외한 모든 우주선 업그레이드에 전달한다.
- `LumiSystem`: 관측 알고리즘의 탐사 등급 가중치와 분석 알고리즘의 조사 복원도 보너스, 색채 에너지 비용과 레벨을 소유한다.
- `ProgressionSystem`: 행성 도착·첫 일반 파편·빛바랜 기억 복원을 근거로 모듈·파츠·루미와 공통 루미 레벨 상한의 개방만 판정한다. 구매 레벨과 보상은 소유하지 않는다.
- `QuestSystem`: 튜토리얼의 단계·근거·보상 수령·안내 숨김 상태를 소유한다. 보상 적용은 `QuestRewardService`를 거쳐 `PlayerState`의 공개 명령으로만 수행한다.
- `EncounterSystem`: 해금된 행성과 시설을 주박점으로 등록하고, 항로 사이의 신호 생성·탐지기 에테르 소비·항해 중 회수 기회를 소유한다. 회수한 종류별 항해 소재는 `PlayerState`에 적립한다.
- `EssenceFacility`: 해금·파츠 레벨·별빛 정수 생산량과 저장량을 소유한다. 주박 중 재료를 소비해 파츠를 강화하거나 저장된 정수를 `PlayerState`에 수령한다. 시설 위치·주기·해금 조건은 Resource, 파츠별 비용·효과는 CSV에서 읽는다.
- `SaveSystem`: 도메인 상태 변경 signal을 구독해 한 개의 JSON 자동 저장을 예약하고, 시작 시 각 도메인의 `import_state()`에 복원을 위임한다. 버전 3은 진행도·퀘스트 상태를 함께 기록하며, 복원 중 기억만 개별 저장하고 완료본은 정의·레벨별 개수로 집계한다. 버전 1·2는 읽어서 이전한다. 임시 파일을 쓴 뒤 교체해 저장 중단으로 인한 부분 파일을 피한다. 정적 정의는 저장하지 않는다.

## 조립자 확장 패턴 (2026-09-23)

작업 5~7(밸런스 확장, NPC 교환, 특수 시설)을 진행할수록 `SaveSystem`과 `bootstrap_memory.gd`가 신규 시스템마다 기존 코드를 고쳐야 하는 문제가 반복될 것을 예상해, 두 조립 지점을 확장 시 기존 코드를 수정하지 않는 구조로 먼저 바꿨다.

### SaveSystem 레지스트리

`SaveSystem`은 각 도메인 시스템을 `register(key, node)`로 등록받는 표를 갖는다. `node`는 `export_state() -> Dictionary`와 `import_state(state: Dictionary) -> void`를 구현해야 하며, `register()`가 덕타이핑으로 이 계약을 검사한다. `_build_payload()`/`_apply_payload()`는 이 표를 순회한다. 현재 기본 도메인의 등록은 `SaveSystem.initialize()`가 맡는다. 조립자는 새 시스템을 `load_from_disk()` 전에 등록하며, 실제로 탐지기·시설은 기본 도메인 초기화 전에, 진행도·퀘스트는 그 뒤에 등록한다. 저장 페이로드 순회와 복원 코드는 수정하지 않는다.

등록 순서는 여전히 조립자가 결정한다. 조립자는 `encounters → essence_facility`를 먼저 등록하고, `SaveSystem.initialize()`가 `parts → upgrades → lumi → player → essence → memory`를 등록한 뒤 조립자가 `progression → quests`를 추가한다. `parts`가 `upgrades`보다 앞서는 이유는 합성장치의 레벨 상한 보너스를 먼저 반영하기 위해서다. `spaceship`의 좌표처럼 export/import 계약이 없는 단일 값은 레지스트리에 넣지 않고 `_build_payload`/`_apply_payload`에 예외로 남긴다. 스키마 버전과 버전 1→3 같은 전역 마이그레이션은 계속 `SaveSystem`이 소유한다.

### bootstrap_memory.gd의 `_setup_*()` 분리

`bootstrap_memory.gd`의 `_ready()`는 관심사별 조립 메서드 호출로 구성된다. 핵심 시스템 다음에 `_setup_encounters()`와 `_create_essence_facility()`가 런타임 노드를 만들고 저장 대상으로 등록한다. 저장 복원과 지도·항해 연결 뒤 `_bind_essence_facility()`가 지도 요청, 항로 해금, 시설 도착 표시를 연결한다. `_setup_dialogue()`는 `_setup_map_and_navigation()`에서 호출한다. 조립자는 항해 중 목적지 변경의 전달과 대사 표시 가능 여부 같은 화면 조정 정책도 소유한다.

God object로 커지는 것을 막기 위한 기준:

- 이 파일이 400줄을 넘거나 `_setup_*()`가 10개를 넘으면 별도 조립자 분리(Feature 모듈 등)를 재검토한다.
- 한 `_setup_*()`가 30줄을 넘으면 관심사가 섞였다는 신호이므로 더 세분화한다.
- 새 `_setup_*()` 추가 전에 다음을 확인한다: 연결이 "누가 누구를 구독하는가"만 표현하는가(값 계산·조건 판단이면 도메인 시스템으로 옮긴다), 로직이 두 개 이상의 신규 기능에서 반복되는가(반복되면 공통 기반으로 뽑는다), 다른 `_setup_*()`의 내부 변수·순서에 암묵적으로 의존하는가(의존하면 인자나 반환값으로 명시한다).

작업 6(NPC 교환)은 `_setup_exchange()`를 추가해 `SKIN_ECONOMY_PLAN.md`의 `SkinExchangeSystem`/`SkinEffectSystem`을 조립하고 `save_system.register()`로 등록하는 방식을 따른다. 현재 조립자에는 대사 완료 뒤 `exchange_entry_requested`를 발행하고, 외부 교환 도메인의 성공·실패 signal을 재바인딩할 `bind_exchange_source()` 계약만 있다. 실제 교환 시스템과 UI는 아직 없다. 별빛 정수 시설과 항해 탐지기는 현재 `_create_essence_facility()`·`_bind_essence_facility()`·`_setup_encounters()`로 조립된다.

## 이벤트 설계 결정

Godot signal을 활용한 명시적 Observer 구조를 사용한다. 발행자와 수신자의 연결은 `bootstrap_memory.gd`와 각 UI의 `setup()`에서 확인 가능하므로, 현재 단일 메인 씬 규모에서는 전역 Bus보다 흐름을 추적하기 쉽다.

전역 Bus는 씬 간 직접 참조를 줄이고 독립 기능을 빠르게 붙일 수 있지만, 이벤트 이름 충돌·순서 의존·숨은 구독자를 만들기 쉽다. 따라서 저장 완료, 분석 이벤트처럼 여러 독립 씬이 실제로 공유하는 횡단 관심사가 반복되기 전까지는 도입하지 않는다. 도입 시에도 입력 command와 상태 변경 event를 같은 Bus에 섞지 않는다.

## 플레이테스트 디버그 씬

Godot 에디터에서 `00 scene/debug_playtest.tscn`을 열어 **F6**으로 실행한다. 시작 시 패널이 표시된다. 게임 화면에 포커스가 있을 때 **F4**로 전환하거나, **플레이 재개**로 닫고 오른쪽 아래 **디버그**로 다시 연다. 에디터에 게임을 임베드한 경우 Game 도구 모음의 상호작용 모드를 **Input**으로 둔다. 패널이 열려 있는 동안 게임 진행과 하위 입력을 멈추고 자동 저장은 계속한다. 디버그 씬의 저장 파일은 `user://debug_autosave.json`이다.

- **여기까지 개방**은 선택한 행성 앞의 빛바랜 기억을 순서대로 획득·복원한다. 궤적, 탐지기, 시설 및 복원 기반 효과는 기존 신호로 갱신된다. 도착 기반 기능을 확인하려면 개방된 항로로 이동한다.
- **탐사 즉시 완료**는 현재 정박한 행성에서 탐지 중인 기억을 획득한다. **즉시 복원**은 보유 목록에서 선택한 기억의 비용을 생략하고 복원 완료 처리와 보상을 공유한다. 같은 기억의 보상은 한 번 지급된다.
- **정수 지급**은 기본 선택이며 별빛 정수를 지갑에 바로 넣는다. 재화 메뉴에서 에테르, 색상별 색채 에너지, 종류별 항해 소재도 선택할 수 있다. 에테르와 별빛 정수는 `1e18` 같은 입력을 지원하며 에테르는 보유 용량까지만 지급된다.
- **파츠 레벨 설정**은 디버그 패널에서 우주선과 별빛 정수 시설 파츠의 레벨을 지정한다. 상한과 선행 파츠, 진행에 따른 개방 조건을 적용하며 비용과 구매 퀘스트 처리는 생략한다. 기존 파츠·모듈 레벨이나 보유 에테르·시설 정수가 새 상한을 넘게 되는 하향 설정은 거부한다.

검증은 `godot --headless --path . --script res://tests/debug_playtest_smoke.gd`로 실행한다. 실제 창에서는 오른쪽 아래 **디버그** 버튼으로 패널을 열고, 드롭다운 선택과 수량 입력 뒤 지도·도감·HUD의 갱신을 확인한다.

## 진행도 기반 개방과 튜토리얼 퀘스트

행성 진행에 따른 모듈·파츠·루미 개방과 튜토리얼 퀘스트는 별도 `ProgressionSystem`과 `QuestSystem`으로 구현되어 있다. `ProgressionSystem`은 기능 가용성과 두 루미 알고리즘에 공통인 레벨 상한을 소유하고, 기존 업그레이드 시스템은 구매·레벨·효과와 합성장치 상한을 유지한다. `QuestSystem`은 활성·진행·완료·보상 수령·안내 숨김 상태를 소유하며 `QuestRewardService`가 `PlayerState` 공개 명령으로 일회성 보상을 적용한다.

`bootstrap_memory.gd`가 실제 플레이에서 발생한 도메인 signal만 두 시스템의 명시적인 명령 메서드에 연결한다. 행성 도착, 기억 획득·복원, 수동·자동 에테르 생성, 정수 수집, 모듈·파츠·루미 구매가 그 입력이며 저장 복원 중 snapshot은 진행 근거로 쓰지 않는다. `feature_unlocked`는 연결된 퀘스트를 활성화하고, `TutorialPresenter`는 현재 목표를 읽어 안내·입력 제한·건너뛰기만 표시한다. UI는 진행 상태를 직접 수정하지 않고 대사 재생 완료를 보상 조건으로 사용하지 않는다. 정적 개방·퀘스트 정의와 저장 마이그레이션은 [PROGRESSION_QUEST_PLAN.md](PROGRESSION_QUEST_PLAN.md)의 「현재 구현 계약」을 따른다.

## UI·트리 제약과 대안

### 스크롤 지도와 항해 취소 (2026-09-18)

2026-09-21 추가: 지도 요소는 1.5배(4px 반올림), 정보 패널은 좌측 하단의 짧은 패널로 바꾼다.
기존 정적 노드 경로는 유지하고 각 동적 행성 버튼에 selection.tscn을 한 번만 인스턴스화한다.
직접 선택 테두리를 그리는 대안 대신 제공된 애니메이션을 재사용하며 선택 전환 때만 재생/정지한다.
맵 닫기는 선택·드래그를 초기화하되 진행 중 항해 목적지는 유지한다.
우주선 표시는 위치 신호의 변위로 회전하고 정지 시 마지막 방향을 유지한다. 회전 중 픽셀 방향은 보간되지만 배치 기준점은 4px를 유지한다.

지도 스프라이트 개선: 기존 노드 계층을 유지하고 Scroll의 draw로 반복 격자를 그린다.
격자 원본의 장식 가장자리는 제외한 반복 영역을 셰이더에서 순환시켜 스크롤 경계에 빈틈이 없게 한다.
탐색 범위는 기존 은하 경계를 유지한다. 새 배경 노드를 추가하는 대안 대신 기존 그리기 영역을 사용한다.
지도 간격·UI 크기는 기존의 3/4를 4px에 반올림한다. 행성 이미지는 기존 120×76 버튼 영역의
90%에 종횡비를 유지해 맞춘 뒤 1.5배 확대한 104×104px이며, 버튼 배경은 모든 상태에서 제거하고 이름은 아래에 배치한다.
반복 격자는 288px 타일(한 칸 72px), 불투명도 0.24로 표시하고 지도 스크롤과 같은 거리로 이동한다.
우주선 마커는 72px이며 기존 동적 현재 위치 표시를 TextureRect로 대체한다.
우주선 표시 오프셋은 행성 텍스처의 불투명 외곽 원을 기준으로 우측 하단 45도 방향에 약 8px 여유를 두도록 계산한다.
텍스처 경계는 마커 생성 시 한 번만 검사한다. 이동·정박 모두 같은 오프셋과 4px 격자 스냅을 사용하며, 도착 시 표시 위치를 바꾸는 분기는 없다.
Spaceship의 실제 항해 좌표는 기존처럼 도착 시 목적지로 확정한다. 지도 표시 오프셋과 게임 좌표는 분리한다.
행성 이미지 알파는 0.85이며 이름·선택 애니메이션의 알파는 유지한다.
미해금 행성은 마커·이름·배지·입력을 함께 숨기고 선택도 해제한다.

사용자 요청에 따라 지도 내부 계층과 레이아웃을 변경한다. 기존 전체 화면에
행성을 축소 배치하는 대안은 넓어진 분포를 탐색하기 어렵기 때문에,
`Map/Canvas/Scroll/PlanetMarkers`를 큰 지도 콘텐츠로 사용한다. 왼쪽 `Canvas/Panel`은
고정 정보·출발·현재 위치·닫기·재중심 패널로 유지한다. 오른쪽 ScrollContainer는
좌클릭 드래그 팬으로만 이동하며 휠·Shift+휠·스크롤바 입력과 스크롤바 표시를 제거한다.
`현재 위치로` 버튼과 지도 열기 직후의 지연 호출은 우주선
좌표를 콘텐츠 중앙으로 재중심한다.
지도 좌표는 콘텐츠 로컬 좌표로 계산하며, 드래그 오프셋은 먼저 유효 범위로 제한한 뒤
여백과 함께 4px 격자로 스냅한다. 마커와 현재 위치 라벨도 같은 격자로 배치한다.
항해 시작 성공 신호에만 맵을 닫는다. NavigationHUD의 작은 취소 버튼은 요청 signal을
발행하고 조립자가 NavigationSystem에 연결한다. 보호 구간에는 복귀, 이후에는
현재 우주 좌표에서 정지하며 복귀 중에는 취소 버튼을 비활성화한다.
카탈로그의 해금 순서는 그대로 사용한다. 각 행성의 `galactic_position`은 Resource에 저장된 고정 좌표다.

이번 변경은 기존 UI 노드, 이름, 계층과 좌표를 유지했다. 신호 연결만 씬 파일에서 조립자로 옮겼다.

### 행성군 지도 배치 (2026-09-23)

36개 행성을 5·5·6·6·7·7개씩 여섯 군으로 묶는다. 군 중심은 불규칙한 육각형 둘레에 배치하고, 군 안의 행성은 일부를 중앙에 두어 고른 원형 윤곽을 깨고 흩어진 고정 좌표에 놓는다. 내부 인접 거리는 약 49~94, 군 경계는 약 165·180·242·498·686 단위다. 카탈로그 순서를 직선 경로로 해석하거나 전역 꺾임 각도를 제한하지 않는다. 좌표와 경계 연료의 검증은 `tests/six_groups_static.py`와 `tests/csv_data_smoke.gd`가 담당한다.

각 행성 반경을 포함하도록 `csv_map.gd`와 `03 data/config/travel.tres`의 `galaxy_bounds`를 `Rect2(-520, -348, 1056, 912)`로 맞춘다. 지도 축척은 거리당 4.5픽셀이며, 고정 크기 마커 사이에 최소 약 203픽셀의 간격을 둔다. 이동 전 정박 좌표는 각 `CsvPlanetData.previous_galactic_positions`에 기록한다. 저장의 `map_layout_version`이 이전 버전이면 옛 정박 좌표를 새 좌표로 옮기고, 옛 지도에서 항해 중 저장한 좌표는 저장된 현재 행성의 새 중심으로 복원한다. 새 지도 버전의 우주 좌표는 그대로 유지한다.

향후 트리 개선이 필요하면 `Main` 아래에 `Gameplay`와 `Presentation` 컨테이너를 추가해 상태 노드와 Canvas/Map을 분리하는 안이 있다. 이는 인스펙터 탐색성은 좋아지지만 기존 `NodePath`와 씬 구조를 바꾸므로, UI 확장 작업과 묶지 않고 별도 마이그레이션으로 진행한다.

## 후속 TODO

- 저장 슬롯과 수동 저장 UI는 장기 진행 요구가 확인될 때만 추가한다.
- 정적 정의의 ID 변경에 따른 저장 마이그레이션은 실제 호환성 요구가 생길 때 스키마 버전을 올려 별도 작업으로 처리한다.

## 우주선 스킨과 모듈 표시 (2026-09-16)

`Spaceship/Sprite2D`는 스킨 표시 관리자다. 공통 `05 components/spaceship/spaceship_module.tscn`의
Sprite2D와 PointLight2D를 모듈별로 한 번 생성한다. 모듈의 첫 구매부터 이미지와 광원이 함께 표시된다.
정적 정의는 `03 data/skins/catalog.tres`로 조회하며 선택 상태와 저장 데이터에는 키만 담는다.
스킨 선택 및 구매 신호는 조립자가 연결한다. 자유 조합은 동일한 모듈 종류 안에서 허용한다.
장착점은 (60,56), (103,48), (152,50), (192,54)를 보존하며 화면 왼쪽부터
집광 렌즈·광전 패널·전파 망원경·응집 모듈이다. 원본 1픽셀=화면 4픽셀을 고정한다.
집광 렌즈와 응집 모듈의 광원은 해당 스킨 정의가 소유하며 광원 중심도 화면의 4px 격자에 맞춘다.
Resource 작성법과 선택 API는 [SKINS.md](SKINS.md)를 따른다.

향후 유료 스킨은 외형 Resource, `SkinInventoryState`의 소유 키, `SkinSelectionState`의 장착 키, `SkinExchangeSystem`의 거래, `SkinEffectSystem`의 보유 효과를 분리한다. 선택 변경은 표시만 갱신하고 소유권 변경이 경제 효과 재계산을 요청한다. 반복 가격·효과는 CSV에 두며 `PlayerState` 공개 메서드로만 색채 에너지를 지불한다. 세부 계약과 저장 이전은 [SKIN_ECONOMY_PLAN.md](SKIN_ECONOMY_PLAN.md)를 따른다. 이 계획은 아직 런타임에 구현되지 않았다.

## 하단 행성 연출 상세

`CurrentPlanet`은 `Spaceship.travel_state_changed`와 위치 신호를 구독하고,
`bootstrap_memory.gd`가 `Background.warp_motion_changed`를 연결한다.
출발은 배경과 같은 스크롤 거리로 왼쪽으로 빠지고, 도착은 오른쪽 화면 밖에서
배경 warp의 감속 곡선에 맞춰 중앙으로 진입한다. 항해 취소 시 실제 좌표가
행성과 일치할 때만 행성을 복구한다. 게임 연료·항해 속도·도착 판정은 변경하지 않는다.

`CurrentPlanet`이 생성한 `PlanetView/LandingAnchor`는 선체 스킨의 landing_anchor 아래에 32px 간격을 둔다.
기본 스킨은 원본 (128,104)이며 1920×1080에서 선체 하단 y=812, 행성 윗면 y=844,
행성 중심 y=2892다. setup 및 선체 스킨 선택 변경 시에만 기준점을 갱신해
이동 애니메이션이 행성을 끌고 내려가지 않게 한다. 이미지 알파 검사는 수행하지 않는다.
`get_landing_position()`은 행성 이동량을 포함하는 착륙 연출용 씬 좌표다.
착륙 애니메이션은 `motion == REST` 및 유효한 행성이 있을 때 연결한다.

현재 편집기의 4×4 격자에 맞춰 PNG 1픽셀=씬 4픽셀, nearest 필터, 좌표 4px 스냅을 사용한다.
이는 기준 씬 좌표의 픽셀 규칙이다. 전체 UI는 `canvas_items`, `expand`, 정수 배율을 사용해 비정수 축소로 인한 픽셀 열 누락과 중복을 막는다.

검증:
- `godot --headless --path . --script tests/current_planet_smoke.gd`
- `godot --path . --script tests/planet_pixels_render.gd` (GPU 필요)

행성 원본은 1024×1024, 씬 지름은 4096px로 확대했다. 기준 화면에서 하단 양쪽까지
이어지는 지평선을 만들며, 우주선과 윗면의 간격은 유지한다. 퇴장 판정은 화면에 노출된
원의 너비를 기준으로 하여 화면 밖의 거대한 반구 때문에 연출이 지연되지 않게 한다.
성운은 씬 좌표에서 4px 단위로 샘플링하고 스크롤도 4px씩 이동한다. 별과 항해 궤적은
위치·크기가 모두 4의 배수인 사각형으로 그리며 좌우 경계에서 이어진다. 성운 영역은
뷰포트 크기 변경을 따라가 화면 확장 시에도 빈 영역이 생기지 않는다.

배경 픽셀 및 하단 전체 너비 검증: `godot --path . --script tests/background_pixels_render.gd` (GPU 필요).
