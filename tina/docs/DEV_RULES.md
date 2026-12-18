# Horizon Leap 개발 규칙 (Godot 4)

2026-12-19 / horizon-lead 작성. 근거: `tina/docs/GDD.md`(SSOT), `tina/reference/colorfulness_godot_kit/`의 02·03·04 문서.
GDD와 이 문서가 충돌하면 GDD가 우선이다. 이 문서는 "어떻게 만들고 검증하는가"를 정한다.

## 0. 대상 엔진과 경로

- 엔진: **Godot 4로 확정**(오너 결정, 2026-12-19). 재사용 키트 원본은 Godot 4.7. Unity 이식 작업은 하지 않는다.
- 게임 프로젝트 위치: `tina/singularity/` (오너 결정, 2026-12-19. Godot 4.7, `project.godot` 있음).
- Godot 실행 파일: `C:\Users\sorae\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe` (4.7.2 stable). 헤드리스 검증은 `--headless --path tina/singularity`로 콘솔판을 쓴다. PATH에는 없다.
- 재사용 원본(읽기 전용): `tina/reference/colorfulness_godot_kit/source_project/`. 여기서 **복사해서** 가져오고, 원본은 고치지 않는다. 무엇을 누가 가져오는지는 `docs/REUSE_INDEX.md`에 있다.
- 에셋 원본: `tina/assets/<asset>/{single,frames,sheet}/` (pixel-artist 소유). 게임 프로젝트로의 import는 godot-architect가 한다.
- `papa0601/`은 다른 팀원 폴더다. 읽어서 참고만 하고 고치지 않는다.

## 1. 절대 원칙 (GDD §1, 변경 금지)

1. 스파게티화는 플레이어 전용. 플랫폼은 전부 강체(Rigid Body).
2. 중력총은 방안 B: 접지 = 반동 0% 지형 편집 / 공중 = 에너지 제한 질량 편향 반동(경량 85:15, 중량 50:50, 고중량·쉘터 10:90).
3. 믹셀 금지: 단순 Scale X/Y 금지. 오프스크린 픽셀 버퍼 + 논리 픽셀 그리드 스냅 셰이더 + 1px 후처리 외곽선.
4. 소프트락은 인위적 리스폰이 아니라 "외곽 파편 유입 + 안쪽 궤도 수축" 생태계로 해결.

## 2. 좌표와 렌더링

- 물리 연속 좌표, 극좌표 상태 (r, θ), 논리 픽셀 좌표, 최종 출력 배율을 **각각 따로** 정의하고 문서화한다.
- 물리는 고정 타임스텝(`_physics_process`). 렌더링 스냅은 물리 위치·속도를 바꾸지 않는다.
- 논리 화면 초기 후보: **480×270을 정수 4배(1920×1080)로 출력**. 확대 방식 `canvas_items` + `expand` + integer scale, 기본 텍스처 필터 Nearest. 원본 키트처럼 1920×1080 좌표에 소스 픽셀을 4배로 그리는 방식과 논리 1px 렌더링을 섞지 않는다.
- 월드 시야 정수 배율 사다리(오너 결정, 2026-12-19, 이전 3단계 대체): 단계는 정수 출력 배율 k이고 월드 버퍼 = 물리 출력 / k. 기준 k_b = round(출력 높이 / 540)(2026-12-19 오너: 시야 2배 확대, 이전 270), 단계 k = round(k_b × [2, 1.5, 1, 0.75, 0.5])로, 두 전환 구간이 각각 3단계(중간 1개)다. 1080p: 270 → 360 → 540(기본) → 1080(Z 전술). 작은 창에서는 같은 k가 합쳐질 수 있다. 고도 → 목표 비율은 r 900~1800에서 0.5 → 1.0(contraction_curve), Z 전술 ×2, 단계별 히스테리시스 0.12, 속도 앞당김 유지(값은 camera_config.tres, 플레이테스트로 조정). Camera2D zoom은 항상 1. HUD는 별도 CanvasLayer로 480×270 기준 배율 유지. 남는 px는 layout() 여백으로 처리한다.
- 월드 단위(리더 결정, 2026-12-19): 데이터는 GDD 단위, 런타임은 논리 px. `GravityConfig.world_px_per_unit`(기본 0.625)로 로드 때 한 번 환산한다. 스프라이트는 1:1 px.
- 카메라 회전·전술 줌은 저해상도 월드 렌더링 **이전**에 적용하고, 최종 출력은 Nearest + 정수 배율을 유지한다. 정수 배율이 맞지 않는 창은 확장 영역이나 여백으로 처리한다.
- 캐릭터와 월드 에셋은 한 가지 논리 픽셀 격자로 만든다. 모든 픽셀 텍스처는 Nearest를 쓰고 AA·밉맵·불필요한 서브픽셀 배치를 끈다.
- 캐릭터 변형은 SubViewport(예: 64×128, 투명, Nearest) + 논리 픽셀 UV 양자화 + 후처리 1px 외곽선으로만 한다. 비균일 Sprite scale은 금지한다.
- 외곽선, 얼굴 레이어, 장착점, 접촉점은 공통 논리 픽셀 구조에 맞춘다.
- 레이어: 월드는 CanvasLayer 0, HUD는 CanvasLayer 1. 중력총·코어·발판 PointLight2D는 월드 레이어로 제한한다.
- UI는 픽셀 폰트 Theme 하나만 쓴다(키트의 `ui_theme.tres` + Mona10x12, AA·서브픽셀 해제). 배포 전 Mona 폰트 사용권을 확인한다.

## 3. 데이터와 상태

- 발판 종류, 구역 설정, 단일 상수는 Resource(`.tres`)로 둔다. 반복 수치, 스폰 표, 통신 로그는 CSV(Keep File import, `CsvReader`로 로드)로 둔다.
- 밸런스 수치를 스크립트에 중복 하드코딩하지 않는다. GDD 수치의 초기값은 데이터 파일에 넣는다.
- 초기 데이터 구조(키트 02 문서 제안):

| 파일 | 내용 |
|---|---|
| `gravity_config.tres` | R_EH 540, R_ERGO 1080, R_TARGET 2920, 중력 강도, 궤도 감쇠 |
| `platform_<type>.tres` | Texture2D, 충돌 형태, 질량 등급, 기믹, 원본 치수 |
| `spawn_sectors.csv` | sector_id, r_min, r_max, theta_min, theta_max, density, spawn_interval |
| `mass_balance.csv` | mass_class, jump_efficiency, beam_range_multiplier, platform_reaction, player_reaction |
| `communication_logs.csv` | log_id, sequence, speaker_id, text, trigger_sector |
| `settings.tres` | 빔 사거리, 래치 유예, 에너지 최대치·충전 등 |

- 데이터 검사: 고유 키, 필수 열, 수치 범위, 질량 등급 참조, 구역 경계, 반동 비율 합(=100).
- 정적 정의와 런타임 상태(개별 발판·플레이어)를 분리한다.
- UI는 도메인 signal을 구독하고, 상태 변경은 명시적 명령 메서드로만 요청한다. 시스템 연결은 조립자(bootstrap) 한 곳에서 보이게 한다.
- 저장은 도메인별 export/import 계약을 쓴다. 엔딩·로그 ID는 안정된 키로, 저장 스키마에는 버전을 둔다. 체크포인트 없는 플레이 규칙을 깨지 않는다.

## 4. 검증

> **검증 최소화(오너 지시, 2026-12-19):** 바꾼 영역의 테스트만 `--filter`로 돌린다. 전체 러너, 장시간 스모크, GPU 캡처는 리더가 요청하거나 마무리 검증 때만 한다. 보고는 짧게: 변경 파일, 한 일, 돌린 테스트 결과, 이탈, 다음 할 일만 몇 줄로 쓴다.

- 코드 변경 후: 헤드리스 import(`godot --headless --path . --editor --quit`)와 짧은 실행 스모크를 돌린다.
- 물리 변경 후: 고정 시드와 고정 타임스텝 스모크 테스트를 돌린다.
- 렌더링 변경 후: GPU 캡처(SubViewport → `frame_post_draw` → `get_image()`)로 픽셀 격자, 외곽선, 실제 표시 치수를 확인한다. 헤드리스 성공을 GPU 검증 통과로 간주하지 않는다. 에디터 축소 미리보기의 흐릿함으로 판정하지 않는다.
- 데이터 변경 후: 공통 CSV 파서와 도메인별 검사를 돌린다.
- 디버그 플레이테스트 씬은 본 게임 씬을 재사용하고, 정상 도메인 명령을 쓰며, 전용 저장 경로(`user://` 아래 테스트 경로)를 쓴다.
- 테스트 출력 파일은 `/tmp`나 Windows 절대 경로가 아니라 테스트 전용 `user://` 경로에 둔다. 비교 테스트는 고정 시드나 fixture를 쓴다.
- 키트 원본 테스트의 알려진 문제(8px 검사 vs 실제 4px grid, `Canvas` 노드 경로 불일치, 무작위 StarField)는 이식할 때 고친다.
- 검증 결과와 **확인하지 못한 항목**을 보고서에 반드시 적는다.

### 검증 매트릭스

| 그룹 | 필수 검사 | 주 담당 |
|---|---|---|
| 픽셀 화면 | 480×270 → 4배, 정수 확대, 2560×1440 비정수 처리, 카메라 0/45/90/180°, Z 줌 | godot-architect |
| 배경 | 고도·각도 변화, 화면 확장, L3 조도, 별 항적 픽셀·반복 경계 | spaghetti-shader |
| 스파게티화 | 기본·최대 신장·최대 압축, 수평 휨, 최소 폭 4~6px, 외곽선 정확히 1 논리 px, 얼굴 좌표 | spaghetti-shader |
| 물리 일치 | 가시 높이 = 쉘터 충돌 높이, 접지/공중 전환, 질량별 반동·68% 하한, 0.25s 탄성 | physics-engineer |
| 빔 | 락온 0.14s 유예, 래치 1.25x, 에너지 소모·회복, Catch Brake, 합성 | gravgun-designer |
| 생태계 | 외곽 유입, 내부 추락, 희박대 스폰 차단, 상층 최소 발판 공급, 장시간 발판 수 | physics-engineer (배치는 추후 level-ecologist) |
| 데이터 | CSV 파싱, 고유 ID, 범위, 참조 오류, 고정 시드 재현 | godot-architect |
| UI·광원 | 월드 광원 on/off 시 HUD 픽셀 동일, 레이더 L3 글리치 해소, 한글 잘림 | godot-architect |
| 디버그·진행 | 전용 저장 경로, 구역 이동, 엔딩 분기 | godot-architect, playtester |

## 5. 공통 작업 규칙

- 한국어로 보고한다. 커밋·푸시는 오너가 요청할 때만 한다.
- 외부 게임의 이름·캐릭터·아트·스타일을 복제하지 않는다(점프킹·256류는 장르 참고일 뿐).
- 보고 형식: `변경 파일 / 한 일 / 검증 방법과 결과 / GDD 대비 이탈 / 다음에 넘길 봇과 할 일`.

## 6. Godot MCP (godot-mcp-runtime)

2026-12-19 오너 승인으로 도입. MIT, npm `godot-mcp-runtime@4.0.1`. 실행 래퍼 `C:\Users\sorae\.godot-mcp\godot-mcp-runtime.cmd`(Godot 4.7.2 콘솔판, Node.js LTS). 연결된 봇: hl-playtester, hl-spaghetti-shader, hl-physics-engineer (도구 이름 `godot`).

- 주 용도는 실행 검증이다: `run_project`, `take_screenshot`, `simulate_input`, `get_ui_elements`, `run_script`, `render_movie`, `get_debug_output`, `validate`, 프로파일링. 창 없는(headless) 모드에서는 화면이 그려지지 않으니 스크린샷·셰이더 확인은 창 모드로 실행한다.
- 씬·노드·리소스·autoload·프로젝트 설정을 바꾸는 도구(`add_node`, `set_node_properties`, `add_autoload`, `set_project_setting` 등)는 자기 소유 경로에서만 쓴다. 다른 봇 소유 씬이나 `project.godot`은 고치지 말고 담당 봇에게 요청한다. 이 도구들은 바로 저장한다.
- `run_project`는 `McpBridge` autoload를 잠깐 넣었다가 종료 때 뺀다. 실행 후 `project.godot`에 `McpBridge`가 남아 있지 않은지 확인하고, 남았으면 지우고 보고한다. 절대 커밋하지 않는다.
- 스크린샷·녹화 파일은 저장소 밖(임시 폴더)에 두고, 보고할 때만 첨부한다.
