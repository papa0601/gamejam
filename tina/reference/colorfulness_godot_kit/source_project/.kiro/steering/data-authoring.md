---
inclusion: fileMatch
fileMatchPattern: '03 data/**'
---

# 정적 데이터 작성 규칙

형식별 원본과 책임은 `03 data/README.md`를 따른다. 수치는 각 원본 파일에서만 바꾸고
스크립트에 복사하지 않는다.

| 데이터 | 원본 | 형식 |
| --- | --- | --- |
| 행성 순서·좌표·텍스처·기억 참조 | `03 data/planets/catalog.tres`, `planets/*.tres` | Resource |
| 기억 파편·빛바랜 기억 | `03 data/memory/*.tres` | Resource |
| 탐사·항해·응집 단일 설정 | `03 data/config/*.tres` | Resource |
| 모듈·파츠·루미 레벨 표 | `03 data/tables/*.csv` | CSV |
| 스킨 정의와 카탈로그 | `03 data/skins/*.tres` | Resource |
| 재화·진행·구매·위치 | `user://autosave.json` | JSON (스키마 2) |

Resource는 타입화된 참조와 Inspector 편집이 필요한 데이터에, CSV는 행과 수치가 반복되는 작은
표에 쓴다. 카탈로그 배열 순서가 행성 진행 순서다.

## 새 행성·기억 추가

- 카탈로그 순서, 고유 ID, 빛바랜 기억 1개, 일반 기억 파편 2개를 함께 추가한다.
- 일반 파편의 `base_restoration_requirement`는 `base_level × 150`으로 쓴다.
- 다음 행성군의 새 색은 직전 행성군 마지막 행성에서 먼저 보상해야 진행이 막히지 않는다.
- 정적 ID를 바꾸거나 제거할 때는 저장 복원 규칙을 함께 갱신한다.

## 저장 스키마 2

- 복원 중인 조각만 `[정의 ID, 레벨, 복원도, 상태 비트]`로 개별 기록한다.
- 복원 완료본은 종류·정의 ID·레벨별 개수로 집계한다. 개별 UID는 부여하지 않는다.
- 정적 정의는 저장하지 않고 ID로 다시 찾는다. 알 수 없는 ID는 불러올 때 건너뛴다.
- 버전 1 저장은 읽을 때 버전 2 구조로 이전한다. 형식이 잘못되면 `.invalid`로 복사하고 새 게임을 시작한다.
- `skin_selection`은 선택 키만 담고, 없거나 유효하지 않으면 기본 키로 복원한다.

## CSV 편집과 검증

- `tables/*.csv.import`는 `Keep File (exported as is)`로 둔다. Godot CSV 번역 import는 쓰지 않는다.
- 편집 후 에디터 아래 **CSV 데이터** 패널의 **CSV 표 검증**을 실행한다. `CsvReader`가 헤더 중복과
  열 수를, 전략이 고유 키·구매 수치·선행 항목·루미 연속 레벨을 검사한다.
- 새 CSV 표를 추가하면 `addons/csv_data_tools/plugin.gd`의 `TABLES`와 해당 전략을 확장한다.
- 런타임 확인: `tests/csv_data_smoke.gd`, `tests/save_system_smoke.gd`.

## 업그레이드 수식

- 자동 생산: `production_base`는 1레벨부터 활성화되고, `production_bonus_interval`레벨마다
  `production_bonus_amount`를 기반 생산량에 더한다. 누적치는 `production_bonus_cap`을 넘지 않으며
  그 합계에 레벨별 효과 배율을 곱한다. 0레벨에서는 생산하지 않는다.
- `production_early_growth`와 `production_early_growth_levels`가 있으면 해당 레벨까지 조기 증가율을,
  이후에는 `effect_growth`를 적용한다.
- 추진 엔진·연산장치: `base_effect × (1 + (effect_growth - 1) × 레벨)`. 현재 `effect_growth=1.01`은
  레벨당 1% 가산이다.
- 검증: `tests/economy_balance_smoke.gd`, `tests/economy_large_number_smoke.gd`.
- 큰 수는 `EconomyNumber`가 연산하고 JSON에는 정규화된 지수 문자열로 저장한다. 표시만 `EconomyFormat`이 바꾼다.
