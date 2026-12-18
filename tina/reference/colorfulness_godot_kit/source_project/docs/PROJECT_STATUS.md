# Colorfulness 프로젝트 상태

> 기준일: 2026-09-11
> 기준 커밋: `695409e` (`main`, `origin/main`과 동일)

## 요약

현재 저장소는 핵심 프로토타입 순환을 한 번 끝까지 플레이할 수 있는 단계다. 에테르 생산에서 응집도·탐사로 이어지는 흐름, 기억 획득과 조사, 행성 해금과 항해, 모듈·파츠·루미 업그레이드, 단일 자동 저장이 메인 씬에 연결되어 있다.

현재 구현 계획의 작업 1~3은 완료되어 있으며, 다음 기능 작업은 기존 상태 신호를 이용한 **탐사도·궤적 피드백**이다. NPC 교환과 특수 시설은 경제 규칙과 UI 진입점을 먼저 기획해야 하므로 그 뒤에 둔다.

## 구현 완료

| 영역 | 현재 동작 | 근거 |
| --- | --- | --- |
| 핵심 경제 | 클릭·자동 에테르 생산, 보유 한도, 응집도 누적과 별빛 정수 수집, 6종 색채 에너지 | `PlayerState`, `EtherController`, `EssenceController` |
| 기억·탐사 | Resource 기반 6개 행성군·36개 행성/기억 정의, 4등급 탐사, 빛바랜 기억과 일반 파편 드롭, 조사·복원도·복원 완료, 색채 보상 | `MemorySystem`, `PlanetCatalog` |
| 진행 해금 | 빛바랜 기억 복원 후 다음 행성 궤적 기록 및 항해 해금 | `MemorySystem.trajectory_recorded`, `planet_navigation_changed` |
| 항해 | 예상 연료 확인, 실제 이동 거리별 차감, 출발 보호 구간 복귀, 우주 정지, 연료 소진 정지 | `NavigationSystem`, `TravelSession` |
| 우주선 성장 | 메인 모듈 4종과 파츠 4종, 선행 조건, CSV 비용/효과/상한, 합성장치의 전역 상한 보너스 | `SpaceshipUpgradeSystem`, `SpaceshipPartsSystem` |
| 루미 성장 | 관측 가중치와 분석 복원도 보너스, 색채 에너지 구매, 각 100레벨 상한 | `LumiSystem` |
| 저장 | 재화, 응집 수집, 행성/기억 진행, 업그레이드, 퀘스트, 현재 위치를 `user://autosave.json` 스키마 3에 자동 저장·복원. 복원 완료 기억은 정의·레벨별 개수로 집계 | `SaveSystem` |
| 표시 | 지도, 미획득 항목을 `???`로 가린 기억 도감, 획득 토스트, 업그레이드 패널, 항해 HUD, 하단 현재 행성, 픽셀 배경 | `main.tscn` 및 UI 스크립트 |

## 아직 구현하지 않은 범위

- 선택 행성의 탐사도와 궤적 기록을 명확히 보여 주는 전용 피드백
- 첫 색채 에너지의 추가 시각 연출과 초반 실제 플레이 시간 검증
- NPC 교환과 특수 시설 건설
- 테스트 행성별 고유 그래픽, 이후 행성군 콘텐츠 확장과 장기 밸런스 검증
- 다국어 전환, 저장 슬롯/수동 저장

## 2026-09-28 진행·튜토리얼 구현

- 행성 도착과 일반 파편 획득에 따라 모듈·파츠·루미 기능을 개방한다. 루미의 색상별 상한은 40·100·150·200·250·300으로 확장하며 모듈·파츠 상한은 합성장치 규칙을 따른다.
- 첫 클릭부터 두 번째 행성 도착까지 목표 안내·짧은 조작 유도·건너뛰기를 연결했다. 첫 응집 수집 +2정수와 첫 일반 파편 +4정수는 한 번만 지급한다.
- 저장 스키마 3으로 진행·퀘스트·안내 건너뛰기를 기록하고 버전 1·2를 이전한다. 구버전 저장에는 새 보상을 소급 지급하지 않는다.
- 초당 2회 클릭·렌즈 즉시 구매의 재현 경로에서 첫 기억 314.5초, UI 10초를 포함한 두 번째 행성 예상 도착 368.6초다. 실제 입력 속도·확률 편차를 포함한 화면 검증은 남아 있다.

## 확인된 문서·운영 이슈

- 이전 `DEPLOYMENT.md`는 저장·업그레이드·루미 구현 전 상태와 옛 signal 이름을 담고 있어 현재 코드 기준으로 갱신했다.
- 헤드리스 테스트는 모두 같은 `user://autosave.json`을 사용하므로 한 사용자 데이터 폴더에서 연속 실행하면 서로 상태를 오염시킬 수 있다. 테스트별 사용자 데이터 디렉터리 격리가 필요하다.
- **(2026-09-23 확인)** Windows에서는 `XDG_DATA_HOME` 환경 변수가 무시되고 헤드리스 실행이 항상 `%APPDATA%/Godot/app_userdata/Colorfulness/autosave.json`을 공유한다. Linux 기준 격리 지침(`agents.md`)은 Windows에서 재현되지 않으므로, Windows에서 저장 관련 테스트를 연속 실행하기 전에는 이 경로의 `autosave.json`/`autosave.json.invalid`를 수동으로 정리해야 한다.
- `_upgrade_smoke.gd.uid`는 대응하는 스크립트와 활성 참조가 없는 것으로 보인다. 삭제는 레거시 정리 작업에서 다시 확인한다.

## 2026-09-23 조립자·저장 구조 개선

작업 5~7(밸런스 확장, NPC 교환, 특수 시설) 착수 전에 반복될 조립 지점의 OCP 위반을 먼저 해소했다. 상세 설계는 `docs/ARCHITECTURE.md`의 "조립자 확장 패턴"을 따른다.

- `SaveSystem`이 `register(key, node)` 레지스트리를 갖는다. `_build_payload()`/`_apply_payload()`는 등록 표를 순회하므로 새 시스템 추가 시 `SaveSystem.gd` 자체는 수정하지 않는다.
- `bootstrap_memory.gd`의 `_ready()`가 `_setup_core_systems()`, `_setup_save_system()`, `_setup_spaceship_visuals()`, `_setup_map_and_navigation()`, `_setup_hud_bindings()`, `_setup_upgrade_panels()`, `_setup_dialogue()` 관심사별 메서드로 나뉘었다. 실행 순서와 초기화 의존성은 리팩터 전과 동일하다(단순 코드 이동).
- `tests/save_system_smoke.gd`, `tests/core_loop_smoke.gd`, `tests/navigation_session_smoke.gd`, `tests/navigation_parts_smoke.gd`와 8초 런타임 스모크로 리팩터 전후 동작 동일성을 확인했다.

## 2026-09-11 검증 결과

- Godot 4.7.2 편집기 헤드리스 로드: 통과
- 메인 씬 헤드리스 런타임 스모크: 10초 동안 스크립트/씬 오류 없음
- 테스트별 사용자 데이터 폴더를 격리한 헤드리스 스모크 10개: 모두 통과
  - CSV, 핵심 루프, 기억·항해 초기화, 항해 세션, 항해·파츠
  - 루미, 저장, 현재 행성, 항해 HUD, 우주선 모듈
- 미실행: GPU가 필요한 `planet_pixels_render.gd`, `background_pixels_render.gd`의 시각 캡처 검증

Windows 샌드박스에서 시스템 인증서 저장소를 읽지 못한다는 Godot 경고가 있었지만 프로젝트 리소스나 런타임 스크립트 오류는 발생하지 않았다.

## 다음 작업의 기준

세부 순서와 완료 조건은 `docs/IMPLEMENTATION_PLAN.md`를 따른다. 바로 다음 구현은 작업 4의 기획 결정을 먼저 확정한 뒤 진행한다.
