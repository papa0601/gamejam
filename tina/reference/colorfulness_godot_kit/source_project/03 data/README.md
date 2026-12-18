# 데이터 형식과 책임

| 데이터 | 원본 위치 | 형식 | 선택 이유 |
| --- | --- | --- | --- |
| 행성 순서·좌표·텍스처·기억 참조 | `planets/catalog.tres`, `planets/*.tres` | Resource | Texture2D와 기억 정의를 타입화된 참조로 연결하고 Inspector에서 편집한다. 카탈로그 배열 순서가 행성 진행 순서다. |
| 행성 월드 표현 | 행성의 `world_scene`, `05 components/planets/<행성군>/*.tscn` | PackedScene | 공통 씬을 상속해 지형·장식·광원·NPC를 원본 좌표로 편집한다. 지도 texture/radius와 분리한다. |
| 대사 문장 | `tables/dialogue.csv` | CSV | 공통 CsvReader가 읽고 DialogueCatalog가 화자·순서·참조를 검증한다. |
| 화자·사건 연결·말풍선 설정 | `dialogue/*.tres`, `config/dialogue.tres` | Resource | 이미지·대사 ID·발화 사건·재생 시간·StyleBox를 정적으로 참조한다. 대화 진행은 저장하지 않는다. |
| 기억 파편·빛바랜 기억 | `memory/*.tres` | Resource | 행성이 동일 정의를 참조한다. 플레이 중 레벨·복원도는 `MemoryPiece`와 `MemorySystem`에만 둔다. |
| 탐사·항해·응집 단일 설정 | `config/*.tres` | Resource | key/value CSV보다 필드 타입과 유효성 검사를 바로 확인할 수 있다. 게임 시작 때 한 번 로드한다. 응집 시작 기준 1,000과 수집 시간 30초는 `config/economy.tres`에서 관리한다. |
| 모듈·파츠·루미 레벨 표 | `tables/*.csv` | CSV | 행과 수치가 반복되는 작은 표로, 일괄 조정과 비교가 쉽다. `CsvReader`가 파싱하고 `CsvGameDataLoader`가 타입화한다. |
| 항해 탐지기·별빛 정수 시설 | `config/encounters.tres`, `config/essence_facility.tres`, `tables/essence_facility_parts.csv` | Resource·CSV | 해금 행성 ID, 탐지기 소비율, 시설 좌표와 주기는 Resource에 두고 파츠별 재료·효과·비용 증가량은 CSV에 둔다. |
| 진행 개방·튜토리얼 퀘스트 | `tables/progression_unlocks.csv`, `tables/tutorial_quests.csv` | CSV | 행성 도착·기억 조건, 루미 색상 구간, 목표 단계와 일회성 보상을 검증한다. 현재 계약은 `docs/PROGRESSION_QUEST_PLAN.md` 앞부분을 따른다. |
| 선택 스킨과 그래픽 정의 | `skins/*.tres` | Resource | 텍스처·광원·접촉점 참조가 필요하다. 저장에는 선택 키만 넣는다. |
| 스킨 NPC 교환·보유 효과 (계획) | `tables/skin_offers.csv` | CSV | 스킨 ID별 NPC·행성군·가격·효과 대상을 비교하고 행성군당 3종·총 2% 규칙을 검증한다. 구현 전 계약은 `docs/SKIN_ECONOMY_PLAN.md`를 따른다. |
| 재화·진행·구매·위치 | `user://autosave.json` | JSON | 사용자의 가변 상태다. `SaveSystem`이 버전 3 스키마로 기록하고 각 도메인의 `import_state()`로 복원한다. 정적 정의는 저장하지 않는다. |

작은 정적 표는 시작 시에만 CSV를 읽으므로 실행 중 반복 파싱 비용이 없다. Resource는 Godot의 참조·타입 검사를 활용한다. JSON은 설치 후 쓰기가 가능한 `user://`에 저장하며 버전과 ID를 통해 정적 정의를 다시 찾는다. 수치는 각 원본 파일에서만 변경하고 스크립트에 복사하지 않는다.

행성군 순서와 현재 36개 행성의 탐사·기억·색채 에너지 기준선은 `docs/GAME_DESIGN.md`의 「행성군과 색채 성장 기준」을 따른다. 새 행성은 카탈로그 순서, 고유 ID, `group_id`, 빛바랜 기억 1개, 일반 기억 파편 2개를 함께 추가한다. 일반 파편의 `base_restoration_requirement`는 현재 `base_level × 150`으로 작성하며, 실제 드롭 레벨에는 이 비율을 적용한다. 다음 행성군의 새 색을 직전 행성군 마지막 행성에서 먼저 보상해야 진행이 막히지 않는다. 탐사 목표는 `exploration_target` 문자열로 저장하며 큰 값은 정규화된 지수 표기를 사용한다.

기본 재탐지 간격(180~300초)과 일회성 가속 간격(20~40초)은 `config/memory_system.tres`에서 관리한다. 행성 Resource의 `fragment_respawn_acceleration_enabled`는 기본값이 true이며, 가속 사용 여부는 행성별 진행 상태에 저장한다.

`schema_version=3`의 기억 데이터는 복원 중인 조각만 `[정의 ID, 레벨, 복원도, 상태 비트]`로 기록한다. 복원 완료본은 `restored`의 종류·정의 ID·레벨별 개수로 합쳐서 기록한다. 개별 복원 완료본에는 더 이상 변경할 진행 상태가 없으므로 저장 길이와 런타임 객체 수가 중복 획득량에 비례해 늘지 않는다. 도감은 정적 정의 전체와 복원 중 목록·완료 개수를 비교해 획득한 레벨만 공개한다. 버전 1·2 저장은 읽을 때 새 구조로 이전하고 다음 자동 저장에 버전 3으로 기록한다. 앞으로 정적 ID를 바꾸거나 제거할 때는 저장 복원 규칙을 함께 갱신한다.

개별 기억 조각을 거래·장착·선택해서 영속적으로 참조하는 기능은 현재 없다. 따라서 복원 완료본에 개별 UID를 부여하면 ID와 객체 저장 비용만 늘어난다. 그런 기능이 생기면 진행 중인 개체에만 UID를 도입하고, 완료본의 집계가 필요한지 다시 판단한다.

큰 경제 수치는 `EconomyNumber`가 연산하고 JSON에는 정규화된 지수 문자열로 저장한다. 표시만 `EconomyFormat`이 SI 접두 또는 지수 표기로 바꾼다. 레벨별 수치와 10,000레벨 평가는 `docs/BALANCE_EVALUATION.md`를 참고한다.
자동 생산 모듈의 `production_base`는 1레벨부터 활성화되며, `production_bonus_interval`레벨마다 `production_bonus_amount`가 기반 생산량에 더해진다. 누적치는 `production_bonus_cap`을 넘지 않으며, 그 합계에 레벨별 효과 배율을 곱한다. 0레벨에서는 생산하지 않는다.
`production_early_growth`와 `production_early_growth_levels`가 설정되면 해당 레벨까지는 조기 증가율을, 이후에는 `effect_growth`를 적용한다. 생산·저장 증가율이 전환 이후 같아지는지와 에테르 비용이 저장 한도 안에 드는지는 `tests/economy_balance_smoke.gd`와 `tests/economy_large_number_smoke.gd`로 확인한다.
추진 엔진과 연산장치의 효과는 `base_effect × (1 + (effect_growth - 1) × 레벨)`로 계산한다. 두 파츠의 현재 `effect_growth=1.01`은 레벨당 1% 가산을 뜻한다.

## CSV 편집과 검증

행성 씬과 대사 작성법·신호 계약·스킨 교체는 `docs/PLANETS_AND_DIALOGUE.md`를 따른다.
대사 CSV도 Keep File을 유지하며 에디터의 대사 검증 전략과 `tests/dialogue_csv_smoke.gd`로 검사한다.

`tables/*.csv.import`는 `Keep File (exported as is)`로 설정해 원본 CSV가 내보내기에 포함되도록 한다. Godot CSV 번역 import는 사용하지 않는다.

`project.godot`에서 켠 `CSV Data Validator` 플러그인의 아래쪽 **CSV 데이터** 패널에서 **CSV 표 검증**을 누른다. 공통 `CsvReader`가 헤더 중복과 열 수를 검사한다. 검증 전략은 공통 고유 키 검사를 거쳐 구매 표의 수치·선행 항목 또는 루미 표의 연속 레벨을 검사한다. 새 CSV 표를 추가할 때는 `addons/csv_data_tools/plugin.gd`의 `TABLES`와 해당 전략을 확장한다.

런타임 확인: `tests/csv_data_smoke.gd`, `tests/save_system_smoke.gd`.
