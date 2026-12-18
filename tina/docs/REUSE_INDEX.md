# 재사용 자원 색인 (Colorfulness Godot Transfer Kit)

2026-12-19 / horizon-lead 작성.
원본: `tina/reference/colorfulness_godot_kit/` (원본 커밋 `bd17bbe`, 609개 파일 SHA-256 검증 완료, 2026-12-19).
**원본 폴더는 읽기 전용이다.** 필요한 파일을 `tina/singularity/` 아래로 복사한 뒤 고친다. 원본 경로는 `source_project/` 기준이다.
자세한 이식 조건은 키트의 `01_ASSET_INDEX.md`, `02_MIGRATION_GUIDE.md`를 본다.

## 우선 재사용 (A)

| 원본 | 쓰임 | 담당 봇 | 이식 시 할 일 |
|---|---|---|---|
| `nebula.gdshader`, `01 script/Core/nebula.gd` | FBM 성운, 색·좌표 양자화 | hl-spaghetti-shader | 1920×1080 정규화와 수평 스크롤을 고도·각도·카메라 회전 입력으로 교체. 궤도선·강착원반 흐름·L3 암흑 처리 추가 |
| `01 script/Core/star_field.gd` | 깊이별 별, 항적, 반복 경계 | hl-spaghetti-shader | 단방향 수평 오프셋을 카메라 상대 이동으로 일반화. 공전·펜로즈 속도를 항적에 연결. 고정 시드 |
| `01 script/Core/background.gd` | 배경 가감속, 진행률 signal | hl-spaghetti-shader | 항해 이벤트·속도 상수를 신규 물리 결과로 재설계 |
| `fill_liquid.gdshader`, `01 script/UI/liquid_progress_bar.gd`, `05 components/UI/materials/`, `02 sprite/textures/light_gradient.tres` | 픽셀 에너지 게이지 | hl-gravgun-designer(사양) + hl-godot-architect(UI 연결) | 중력총 에너지 게이지로 색 수정, 실행 중 재질 복제 유지. 원형 에너지 아크는 신규 셰이더(참고만) |
| `04 font/ui_theme.tres`, `04 font/01 Main/Mona10x12.ttf`(+ .import) | 한글 픽셀 UI Theme | hl-godot-architect | 480×270 논리 해상도에 맞춰 크기·줄 높이 재조정. 배포 전 폰트 사용권 확인 |
| `01 script/Data/csv_reader.gd` | 공통 CSV 로더 | hl-godot-architect | 그대로 사용 가능(외부 의존 없음) |
| `addons/csv_data_tools/csv_validation_strategy.gd` | 필수 헤더·고유 키 검사 | hl-godot-architect | 신규 표(spawn_sectors, mass_balance, communication_logs) 검사 전략의 기반 |
| `tools/pixel_planets/` | 정적 픽셀 행성·파편 PNG 생성(MIT, Deep-Fold) | hl-pixel-artist | 독립 프로젝트로 유지(.gdignore, LICENSE). 소천체·암석 파편의 베이스로만 쓰고 플랫폼 크기의 논리 픽셀로 다시 그린다 |
| `02 sprite/planets/terra.png`, `aurelia.png` | 암석·소천체 변형 참고 | hl-pixel-artist | 1024×1024 원본은 참고만. 게임용은 새 논리 픽셀 크기로 제작 |

## 구현 사례 (B) — 참고용

| 원본 | 참고할 점 | 담당 봇 |
|---|---|---|
| `02 sprite/UI/map/map_grid.gdshader` | 반복 텍스처·이음매 제거 | hl-spaghetti-shader (극좌표 궤도 격자는 신규) |
| `01 script/Memory/csv_map.gd`, `map_drag_gesture.gd` | 표시 스냅, 카메라·지도 좌표 분리 | hl-godot-architect (레이더) |
| `01 script/Memory/current_planet.gd`, `planet_view.gd`, `05 components/planets/planet_view.tscn` | 원본 픽셀 접촉점과 표시 배율, 원형 경계 | hl-physics-engineer, hl-pixel-artist |
| `01 script/UI/spaceship_modules_visual.gd`, `spaceship_module.gd`, `spaceship_fire.gd`, `01 script/Skins/` | 정수 장착점, 정적 리소스·가변 상태 분리 | hl-pixel-artist(장착점 규격), hl-spaghetti-shader(표정 레이어 추적) |
| `02 sprite/spaceship/default/`, `05 components/spaceship/`, `engine_light_gradient.tres` | 텍스처·노멀맵·불꽃 애니·광원 | hl-pixel-artist |
| `01 script/UI/encounter_pickup.gd` | 정수 사각형 픽셀 아이콘 드로잉 | hl-godot-architect |
| `00 scene/main.tscn` | 배경 노드, UI CanvasLayer, 광원·재질 구성 | hl-godot-architect |
| `02 sprite/UI/selection.png`, `05 components/UI/selection.tscn` | 픽셀 선택 표시 애니메이션 | hl-pixel-artist |

## 도구·데이터·검증 (C, D)

| 원본 | 쓰임 | 담당 봇 |
|---|---|---|
| `addons/csv_data_tools/` | EditorPlugin 표 편집·검증 패널 | hl-godot-architect (TABLES를 신규 표로 교체) |
| `03 data/README.md`, `03 data/tables/*.csv` | CSV·Resource 작성 예 | hl-godot-architect |
| `01 script/Dialogue/`, `dialogue_bubble.gd`, `dialogue_presentation.gd`, `03 data/dialogue/` | 통신 로그 부표의 데이터/표시 분리 | hl-godot-architect (텍스트는 추후 narrative 봇) |
| `00 scene/debug_playtest.tscn`, `debug_playtest.gd`, `debug_playtest_panel.gd` | 본 게임 씬 재사용 디버그 진입점 | hl-godot-architect → hl-playtester 사용 |
| `01 script/Core/save_system.gd`, `addons/save_data_tools/` | 도메인별 저장 계약 | hl-godot-architect (엔딩·로그·옵션으로 축소) |
| `01 script/Core/bootstrap_memory.gd`, `docs/ARCHITECTURE.md` | signal·조립자 구조 | hl-godot-architect |
| `tests/*_smoke.gd`, `*_render.gd`, `*_property.gd` | 스모크·GPU·속성 테스트 패턴 | hl-godot-architect(러너), 각 봇(자기 영역 테스트) |
| `agents.md`, `.kiro/steering/pixel-ui.md` | 원본 픽셀 규칙 | 전원 참고. 이 프로젝트 규칙은 `docs/DEV_RULES.md` |

## 쓰지 않는 것

재화·항해·업그레이드·루미·메모리 등 Colorfulness 고유 도메인(`economy_*`, `travel_*`, `lumi_*`, `progression_*`, `quest_*`, `spaceship_upgrade_*` 등)은 가져오지 않는다. `project.godot` 전체를 복사하지 않고 필요한 설정만 옮긴다.
