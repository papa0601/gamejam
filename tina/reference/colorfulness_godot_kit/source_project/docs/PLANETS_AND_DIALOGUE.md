# 행성 씬과 대사 작성 안내

## 행성 편집

행성 Resource의 `world_scene`은 `05 components/planets/<행성군>/<행성 ID>.tscn`을 참조한다.
기존 `texture`와 `radius`는 지도용이며 월드 크기를 결정하지 않는다.
각 행성 씬은 `planet_view.tscn`을 상속한다. `Surface`, `Decorations`, `Lights`,
`NPCs`, `LandingAnchor`를 유지하고 개별 지형·장식·광원·NPC를 편집한다.

씬은 원본 1px 단위로 작성한다. `CurrentPlanet`이 루트에 4배 배율을 적용하므로
개별 행성의 루트 배율을 변경하지 않는다. 기본 지형은 1024×1024이며 중심은 (0,512),
착륙 기준점은 (0,0)이다. 다른 크기는 원본 지형과 중심·착륙 기준점으로 지정한다.
공유 Resource에 탐사도·구매 여부 등 플레이 상태를 넣지 않는다.

원형 지형은 화면 높이에 노출된 원호의 경계만 퇴장 계산에 사용한다.
비원형 지형은 `circle_surface=false`로 설정한다. Sprite2D 장식과 NPC 경계는
자동 합산하며 셰이더 확장·직접 그리기 등은 `extra_visual_bounds`로 지정한다.
행성 광원은 씬 진입 시 레이어 0으로 제한되어 UI를 비추지 않는다.

`PlanetNPC`를 `NPCs` 아래에 추가하고 화자 Resource, 원본 좌표, `bubble_anchor`,
`visual_bounds`를 지정한다. 테라에는 `terra_trader` 임시 교환원이 있다.
현재 NPC는 이름 버튼으로 표현하며 장식 Sprite2D나 화자 이미지를 추가할 수 있다.
기존 UI를 옮기지 않도록 테라 교환원은 하단 모듈 오른쪽에 배치했다.

## 대사 데이터

`03 data/config/dialogue.tres`가 CSV 경로·화자 목록·사건 연결·표시 설정을 소유한다.
화자 Resource에는 `speaker_id`, 이름, 선택적 이미지, 기본 대사 ID와 NPC의 `npc_id`를 둔다.
화자와 NPC ID는 각각 고유해야 하며 루미의 화자 ID는 `lumi`다.

`03 data/tables/dialogue.csv`는 공통 `CsvReader.read_document()`로 시작할 때 한 번 읽는다.

| 열 | 의미 |
| --- | --- |
| `line_id` | 발화의 전역 고유 ID |
| `dialogue_id` | 여러 발화를 묶는 대화 ID |
| `order` | 대화 내 중복 없는 0 이상의 정수 순서 |
| `speaker_id` | 화자 Resource ID |
| `text` | 표시할 일반 텍스트. BBCode를 실행하지 않는다. |

쉼표·따옴표·여러 줄은 표준 CSV 인용 규칙을 사용한다. 공통 리더 정책에 따라 필드 양끝
공백은 제거된다. 텍스트에는 보상 지급이나 교환 실행 명령을 넣지 않는다.
`CSV 데이터` 에디터 패널은 헤더·ID·순서·문장·화자·기본 대사·사건 참조를 검사한다.
오류가 있으면 전체 대사 카탈로그를 비활성화하고 원인을 출력한다. CSV import는
`Keep File`로 유지해 원본을 내보내기에 포함한다.

사건 Resource의 `event`는 `planet_arrived`, `memory_restored`, `algorithm_purchased`,
`exchange_succeeded`, `exchange_failed`다. `target_id`는 각각 행성·기억 정의·알고리즘·NPC ID다.
대상이 일치하는 연결이 우선하며 대상이 빈 연결은 그 사건의 기본 대사다.
동일 사건·대상의 연결은 하나만 허용한다. NPC별 교환 결과는 해당 NPC 화자의 대사로 연결한다.

`lumi_auto_dialogues`는 `progress_key`와 `dialogue_id`를 연결하는 Resource 배열이다.
같은 키에는 여러 대사를 둘 수 있으며, `DialogueCatalog.find_lumi_auto_dialogue()`는 그 후보 중
하나를 무작위로 고른다. 일치 키가 없으면 `default` 후보군에서 무작위로 선택한다.
`bootstrap_memory.gd`의 `_get_lumi_auto_progress_key()`가 미래의 행성·탐사도·복원 완료 수를
키로 변환하는 유일한 연결점이며, 현재는 진행 규칙을 바꾸지 않도록 `default`만 반환한다.
설정 Resource의 `lumi_auto_interval_range_seconds`(현재 48~72초)에서 다음 간격도 무작위로
선택해 자동 발화를 요청하며, 기존 Director의
자동 대사 중복 제거·대기열·사용자 대화 우선순위를 그대로 적용한다.

## 상태와 signal

`bootstrap_memory.gd`가 모든 시스템 간 신호를 연결한다. 전역 Event Bus는 없다.
`LumiSystem`은 알고리즘 상태만, `DialogueDirector`는 임시 대화 상태만 소유한다.

```text
Spaceship 상태·위치 + Background warp → CurrentPlanet → PlanetView 이동·교체
NavigationSystem.travel_completed + 행성 REST → arrival_presented → Director
MemorySystem.memory_restored / LumiSystem.algorithm_purchased → Director
루미 talk_requested / NPC interaction_requested → 조립자 검증 → Director
Director.line_started(line, context, token) → DialoguePresentation → DialogueBubble
Bubble.advance_requested / line_finished(token) → Director.advance(token)
NPC 인사 정상 완료 → 조립자 유효성 확인 → exchange_entry_requested(npc_id)
```

게임은 대화 중에도 진행된다. 사용자 대화가 자동 대사보다 우선하며 진행 중 자동 대사는
사용자 대화로 교체된다. 사용자 대화 중 다른 사용자 요청은 무시한다.
자동 대사는 사건·대상별 중복을 합치고 최대 8개를 대기시킨다. 초과 시 가장 오래된
자동 요청부터 제거한다. 완료 토큰이 다르면 이전 발화의 콜백은 무시한다.

NPC 대화는 실제 행성 위치와 연출 REST가 일치할 때만 시작한다. 출항·씬 교체 시
해당 NPC의 현재 대화와 대기 요청을 취소한다. 취소는 교환 진입을 발생시키지 않는다.
정상 항해 완료 후 진입 연출이 끝날 때만 도착 대사를 발행한다. 초기 로드·취소 복귀는 제외한다.
지도·기억·업그레이드 패널이 열리면 화자와 말풍선을 숨기고 재생 시간을 보류한다.
대화·대기열·노출 시간은 저장하지 않으며 기존 저장 스키마는 변경하지 않는다.

미래 교환 도메인은 다음 signal을 제공하고 `Main.bind_exchange_source(source)`로 연결한다.
동일 소스 재연결은 중복 구독하지 않으며 `null`로 해제한다.

```gdscript
signal exchange_succeeded(npc_id: StringName, offer_id: StringName)
signal exchange_failed(npc_id: StringName, offer_id: StringName, reason: StringName)
```

교환 결과는 대사만 선택한다. 재화 변경과 실제 교환 UI는 구현하지 않았으며,
테스트의 `ExchangeStub`만 이 계약을 발행한다. 현재 교환원 인사는 준비 중임을 안내한다.

## 표시와 스킨

말풍선은 전체 문장을 측정한 뒤 글자만 순서대로 공개한다. 최대 너비 480px,
패딩 16px, Mona 24px, 초당 30자이며 모두 설정 Resource에서 변경한다.
완료 후 `max(1.5초, 문자 수 × 0.06초)` 대기하고 다음 페이지·발화로 진행한다.
첫 클릭은 현재 페이지를 완성하고 다음 클릭은 대기를 건너뛴다.

화면 안전 여백은 왼쪽 16·위 128·오른쪽 16·아래 176px이다. 긴 대사는 이 영역의
높이에 맞게 페이지를 나누고, NPC 기준점도 같은 영역 안으로 보정한다.
창 크기가 바뀌면 아직 읽는 페이지부터 다시 배치한다. 재배치된 페이지는 처음부터 공개한다.
텍스트 최소 크기는 말풍선이 계산하므로 RichTextLabel의 자동 fit_content는 사용하지 않는다.
4px 격자·nearest 필터·Mona Theme·정수 화면 배율을 유지한다.

`panel_style`을 `StyleBoxTexture`로 교체하면 테두리를 보존한 패널 이미지를 사용할 수 있다.
패딩은 MarginContainer가 소유한다. 원본 StyleBox는 복제하고 콘텐츠 여백만 0으로 맞춰
스킨 테두리와 레이아웃 패딩이 중복되지 않게 한다. 루미·NPC·말풍선 입력은 에테르 생산에서 제외한다.

## 재현 가능한 검증

헤드리스: `tests/dialogue_csv_smoke.gd`, `tests/dialogue_smoke.gd`,
`tests/planet_scene_smoke.gd`, `tests/current_planet_smoke.gd`를 실행한다.
실제 렌더러에서는 `tests/dialogue_render.gd`가 `.godot_test_data/dialogue_*.png`를 저장한다.
테스트는 별도 `user://`로 실행하여 실제 자동 저장을 덮어쓰지 않는다.
Windows에서는 `APPDATA`·`LOCALAPPDATA`를 작업용 폴더로 지정한다.

2026-09-22 검증: 위 헤드리스 4종, 항해 세션·파츠·저장·스킨·지도 회귀 검사,
CSV 에디터 검사, 에디터 초기화와 8초 런타임 스모크를 통과했다.
OpenGL 실제 렌더러에서 1배·2배·확장 화면, 긴 문장 페이지와 행성 4×4 픽셀 블록을 확인했다.
임시 Windows Desktop export preset의 별도 include_filter 없이 PCK를 내보낸 뒤
그 패키지에서 대사 CSV 스모크를 실행해 Keep File 포함을 확인했다.
실행 환경에서는 Windows 인증서 저장소 접근 경고가 발생했으며 게임 스크립트 검증 오류는 없었다.

수동 확인:

1. 새 게임에서 오른쪽 루미를 누른다. 자동 타이핑, 첫 클릭 전체 공개, 다음 클릭 진행을 확인한다.
2. 대화 중 지도·기억·업그레이드 패널을 열고 닫아 재생 시간이 보류되는지 확인한다.
3. 테라 오른쪽 하단의 교환원을 눌러 인사를 읽고, 인사 중 출항하면 말풍선이 닫히는지 확인한다.
4. 정상 도착에만 루미 대사가 나오며 보호 구간 취소 복귀와 저장 로드에는 나오지 않는지 확인한다.
5. 1920×1080, 3840×2160 및 넓어진 1배 화면에서 말풍선·NPC 위치와
   `에테르`, `응집도`, `복원 완료`의 획·여백·잘림을 확인한다.
