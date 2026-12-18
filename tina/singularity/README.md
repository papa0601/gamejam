# singularity — Horizon Leap Godot 프로젝트 (Godot 4.7, gl_compatibility)

기준: `tina/docs/GDD.md`, `tina/docs/DEV_RULES.md`. 테스트 실행은 `tests/README.md`.
첫 작업은 [팀원 에이전트 인수인계](../docs/TEAM_HANDOFF.md)의 에셋 설치와 실행 절차부터 시작한다.

## 표시
논리 480×270 → 창 1920×1080(정수 4배). `canvas_items` + `expand` + `integer`, 기본 필터 Nearest, AA·밉맵 끔, 2D 픽셀 스냅. 월드는 `%WorldViewport`(논리 해상도 SubViewport)에서 그려 정수 배율로 확대한다. 물리 60Hz 고정, 프레임당 최대 8스텝, 지터 보정 끔.
렌더러: gl_compatibility — 2D 픽셀 아트에 Forward+ 기능(3D·클러스터 조명)이 필요 없고, 저사양·웹 내보내기까지 가장 넓게 돈다. CanvasItem 셰이더·SubViewport·PointLight2D 모두 지원.

## 구조
| 경로 | 내용 | 담당 |
|---|---|---|
| `scenes/main.tscn` | 메인. World(CanvasLayer 0) / HUD(CanvasLayer 1) | architect |
| `scenes/debug/debug.tscn` | 디버그 플레이테스트(main 재사용, user://debug/) | architect |
| `scenes/player/player.tscn` | 플레이어 자리 표시(우주인 64×64 프레임, 발 기준 (32,48), `set_visual_state`) | architect → physics 교체 |
| `scripts/core/` | EventBus·SaveService 오토로드, bootstrap(조립자), 진행 판정, PolarMath | architect |
| `scripts/data/` | Resource 클래스, CSV 로더·검사기, GameData 오토로드, SpriteSheetLibrary | architect |
| `scripts/ui/` | HUD, 레이더 | architect |
| `data/` | `.tres`·CSV 데이터(스키마 architect, 수치 각 봇). 에셋 크레딧은 `credits.csv`(모든 시트가 크레딧 폴더 아래여야 통과) | architect + 각 봇 |
| `assets/imported/papa0601/` | papa 그림 사본(원본 목록 `tina/assets/imported/papa0601/MANIFEST.md`) | architect(import) |
| `assets/fonts/` | Mona10x12 + Theme | architect |
| `scripts/physics/`, `scripts/camera/` | README 참고 | physics-engineer |
| `scripts/gravgun/` | README 참고 | gravgun-designer |
| `scripts/render/`, `shaders/`, `scenes/render/` | README 참고 | spaghetti-shader |
| `tests/` | 러너·테스트 | architect + 각 봇 |

## 오토로드
- `EventBus` — 도메인 신호 목록(`scripts/core/event_bus.gd` 주석에 발신 봇·인자 설명).
- `GameData` — `GameData.data`(GameDataSet). 시작 시 `res://data` 로드·검사, 오류는 push_error + 디버그 화면.
- `SaveService` — 엔딩·로그·옵션만, 버전 JSON `user://save/progress.json`. 체크포인트 저장 없음.

## 에셋 사본 방식
`res://`는 프로젝트 폴더 밖을 볼 수 없고, 윈도우 심볼릭 링크는 git·권한 문제로 불안정하다. 그래서 `tina/assets/imported/papa0601/sheet/`의 PNG를 같은 바이트로 `assets/imported/papa0601/`에 **복사**했다. `tests/data_asset_sync_test.gd`가 SHA-256으로 두 사본이 같은지 검사한다(원본이 바뀌면 테스트가 실패 → 다시 복사).
