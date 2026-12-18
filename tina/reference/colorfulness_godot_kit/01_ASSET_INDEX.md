# 자산·코드 이식 목록

모든 경로는 `source_project/` 아래의 원본 상대 경로다. .gd.uid와 리소스 import 설정은 함께 보존되어 있다.

## A. 우선 복사할 범용 파일

| 파일 또는 폴더 | 활용 | 이식 조건 |
|---|---|---|
| `nebula.gdshader` + `01 script/Core/nebula.gd` | 절차적 FBM 성운, 색상·좌표 양자화, 뷰포트 크기 대응 | ColorRect에 ShaderMaterial 지정, pixel_grid 동일하게 설정. 셰이더의 1920×1080 기준 정규화 및 수평 스크롤 수정 |
| `01 script/Core/star_field.gd` | 별, 깊이별 이동, 항적, 반복 경계 | Node2D에 부착. 단방향 수평 오프셋을 고도·각도·카메라 상대 이동으로 일반화 |
| `01 script/Core/background.gd` | 배경 가감속, 시각 진행률 signal | Node2D에 부착하고 위 두 노드를 export에 연결. 기존 항해 이벤트와 속도 상수는 신규 물리 결과에 맞춰 재설계 |
| `fill_liquid.gdshader`, `01 script/UI/liquid_progress_bar.gd` | 픽셀 단위 에너지 게이지 및 광택·파동·발광 | ProgressBar + ShaderMaterial. 실제 Control 크기와 ratio 연결 |
| `05 components/UI/materials/`, `02 sprite/textures/light_gradient.tres` | 액체 셰이더 재질·발광 텍스처 | 기본 게이지 색상 수정, 실행 중 재질 복제 원칙 유지 |
| `04 font/ui_theme.tres`, `04 font/01 Main/Mona10x12.ttf` 및 .import | 한글 픽셀 UI Theme | 원본 기본 글꼴 24px, AA·밉맵·서브픽셀 해제. 새 논리 해상도에서 크기 재조정 |
| `01 script/Data/csv_reader.gd` | CSV 공통 로더, 헤더 중복·열 수·멀티라인 처리 | 외부 도메인 타입에 의존하지 않음 |
| `addons/csv_data_tools/csv_validation_strategy.gd` | 공통 필수 헤더·고유 키 검사 | 새 유효성 검사 전략의 기반 |
| `tools/pixel_planets/` 전체 | 정적 픽셀 행성·파편 이미지 생성 | 독립 Godot 프로젝트, .gdignore와 LICENSE 유지. 출력 시드·팔레트·투명 배경을 이용 |
| `02 sprite/planets/terra.png`, `02 sprite/planets/aurelia.png` | 생성 PNG 예시, 암석/소천체 변형 참고 | 원본 크기 1024×1024. 플레이 화면에 필요한 작은 플랫폼은 새 논리 픽셀 크기로 제작 |

## B. 그래픽·UI 구현 사례

| 경로 | 가져올 구현 |
|---|---|
| `02 sprite/UI/map/map_grid.gdshader`, `map_check.png` | 화면 좌표 기반 반복 텍스처와 이음매 제거. 극좌표 레이더·궤도 격자는 별도 좌표식 구현 |
| `01 script/Memory/csv_map.gd`, `map_drag_gesture.gd` | 화면 표시 스냅, 카메라/지도 좌표 분리, 드래그와 경계 제한 |
| `01 script/Memory/current_planet.gd`, `planet_view.gd`, `05 components/planets/planet_view.tscn` | 원본 픽셀 접촉점과 월드 표시 배율, 원형 경계, 광원·NPC 레이어 |
| `01 script/UI/spaceship_modules_visual.gd`, `spaceship_module.gd`, `spaceship_fire.gd`, `01 script/Skins/` | 파츠의 원본 정수 장착점, 애니메이션, 정적 리소스와 가변 상태 분리 |
| `02 sprite/spaceship/default/`, `05 components/spaceship/`, `02 sprite/textures/engine_light_gradient.tres` | 텍스처·노멀맵·불꽃 애니메이션·광원 예제 |
| `01 script/UI/encounter_pickup.gd` | 정수 사각형으로 픽셀 아이콘 직접 드로잉 및 이동 스냅 |
| `00 scene/main.tscn` | 배경 노드, UI CanvasLayer, 광원 범위, 재질 구성의 실제 참고 씬 |
| `02 sprite/UI/selection.png`, `05 components/UI/selection.tscn`, `selection_anim.tres` | 픽셀 아트 선택 표시와 애니메이션 예제 |

## C. 밸런스, 통신 로그 및 개발 도구

- `addons/csv_data_tools/` — EditorPlugin 바닥 패널, 검증 전략과 오류 표시. 기존 TABLES, ProgressionCatalog 및 업그레이드/루미 분기를 새 게임 표로 교체한다.
- `03 data/README.md`, `03 data/tables/*.csv` 및 .csv.import — 반복 수치 CSV와 단일 설정 Resource의 원본 예제. Keep File import 방식을 유지한다.
- `01 script/Dialogue/`, `01 script/UI/dialogue_bubble.gd`, `dialogue_presentation.gd`, `03 data/config/dialogue.tres`, `03 data/dialogue/`, `03 data/tables/dialogue.csv` — 통신 로그에 적용할 데이터/표시 분리 구조. DialogueCatalog는 lumi 화자, Director/Presentation의 기존 NPC 및 루미 관련 의존성을 변경한다.
- `00 scene/debug_playtest.tscn`, `01 script/Core/debug_playtest.gd`, `01 script/UI/debug_playtest_panel.gd`, `05 components/UI/debug_playtest_panel.tscn` — 본 게임 씬을 재사용하는 독립 디버그 진입점, 전용 저장 경로, 명령 기반 패널. 신규 게임의 위치·발판·중력총 제어로 교체한다.
- `01 script/Core/save_system.gd`, `addons/save_data_tools/` — 도메인별 register/export_state/import_state, 임시 JSON 교체, 버전 및 저장 검증 사례. Colorfulness 전용 진행도, 항해, 재화 타입을 제거하여 엔딩·로그용 저장 계약으로 단순화한다.
- `01 script/Core/bootstrap_memory.gd`, `docs/ARCHITECTURE.md` — 도메인 소유 signal과 명시적 조립자 구조. UI 입력은 시스템 명령으로 전달한다.

## D. 원본 문서·검증 파일

- 픽셀 규칙 — `agents.md`, `.kiro/steering/pixel-ui.md`, `project.godot`
- 그래픽 작성 — `docs/LIQUID_UI.md`, `docs/SKINS.md`, `docs/PLANETS_AND_DIALOGUE.md`
- 데이터 검증 — `03 data/README.md`, `tests/csv_data_smoke.gd`, `tests/csv_editor_tool_smoke.gd`, `tests/dialogue_csv_smoke.gd`
- GPU 이미지 검사 — `tests/*_render.gd`, 특히 background_pixels, planet_pixels, lighting_layers, liquid_progress, liquid_glass_alpha, spaceship_modules
- 기능/속성 검사 — `tests/ui_pixel_scale_smoke.gd`, `tests/debug_playtest_smoke.gd`, `tests/save_system_smoke.gd`, `tests/*_property.gd`

이전 UI/재화/항해 의존성이 있는 파일은 원본 프로젝트를 열어 참고한다. 새 프로젝트에서 직접 사용하기에 앞서 참조되는 클래스·씬·Resource를 신규 도메인에 맞춰 연결한다.

## 에셋 출처

Pixel Planet Generator의 원본 출처, 커밋, MIT 라이선스는 `tools/pixel_planets/README.md` 및 `LICENSE`에 포함되어 있다. Mona 폰트는 저장소의 실제 파일과 import 설정을 포함했으며 원본 프로젝트에 별도 폰트 라이선스 문서는 확인되지 않았다. 신규 게임 배포 전 사용권을 확인한다. 나머지 스프라이트는 기존 프로젝트 원본으로 보존했다.