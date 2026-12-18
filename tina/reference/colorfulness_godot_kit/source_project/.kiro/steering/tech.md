# 실행 환경과 검증

## 스택

| 항목 | 값 |
| --- | --- |
| 엔진 | Godot 4.7, Forward Plus (Windows 렌더 드라이버 d3d12) |
| 언어 | GDScript |
| 기본 씬 | `res://00 scene/main.tscn` |
| 기준 해상도 | 1920×1080, `canvas_items` / `expand` / `integer` 배율 |
| 기본 Theme | `res://04 font/ui_theme.tres` (Mona 픽셀 폰트) |
| 입력 | `EtherClick` = 마우스 왼쪽 버튼 |
| 기본 텍스처 필터 | nearest (`default_texture_filter=0`) |
| 저장 | `user://autosave.json`, 스키마 2, 0.5초 디바운스 자동 저장 |
| 에디터 플러그인 | `addons/csv_data_tools` (CSV 표 검증) |

## 검증 명령

최소 검증:

```bash
XDG_DATA_HOME=/tmp/colorfulness-godot-user godot --headless --path . --editor --quit
```

런타임 스모크:

```bash
XDG_DATA_HOME=/tmp/colorfulness-godot-user timeout 8s godot --headless --path .
```

개별 테스트:

```bash
godot --headless --path . --script tests/<name>.gd
```

GPU 렌더 검증(창 필요, 일부는 `--rendering-method gl_compatibility`):

```bash
godot --path . --script tests/planet_pixels_render.gd
godot --path . --rendering-method gl_compatibility --script tests/spaceship_fire_render.gd
```

**자동 저장을 사용하는 테스트를 연속 실행할 때는 테스트마다 사용자 데이터 디렉터리를 분리한다.**
모두 같은 `user://autosave.json`을 쓰므로 격리하지 않으면 서로 상태를 오염시킨다.

## 핵심 헤드리스 테스트

| 영역 | 테스트 |
| --- | --- |
| 데이터·CSV | `csv_data_smoke.gd`, `csv_editor_tool_smoke.gd` |
| 핵심 루프 | `core_loop_smoke.gd`, `essence_timer_smoke.gd` |
| 경제 수치 | `economy_balance_smoke.gd`, `economy_large_number_smoke.gd` |
| 기억·항해 | `memory_navigation_smoke.gd`, `navigation_session_smoke.gd`, `navigation_parts_smoke.gd` |
| 루미 | `lumi_observation_smoke.gd` |
| 저장 | `save_system_smoke.gd`, `memory_catalog_save_smoke.gd` |
| UI·표시 | `ui_pixel_scale_smoke.gd`, `navigation_hud_smoke.gd`, `map_navigation_ui_smoke.gd`, `current_planet_smoke.gd`, `liquid_editor_smoke.gd` |
| 우주선 | `spaceship_upgrade_smoke.gd`, `spaceship_fire_smoke.gd`, `skin_system_smoke.gd` |

GPU 렌더: `planet_pixels_render.gd`, `background_pixels_render.gd`, `spaceship_modules_render.gd`,
`spaceship_fire_render.gd`, `liquid_progress_render.gd`, `liquid_glass_alpha_render.gd`,
`lighting_layers_render.gd`. 결과 이미지는 `.godot/`에 생성된다.

## 작업 완료 기준

- 코드나 데이터를 바꾸면 최소 검증과 해당 흐름의 스모크 테스트를 실행한다.
- 새 흐름을 추가하면 결정적으로 검증하는 헤드리스 테스트를 함께 추가한다.
- 픽셀 시인성이나 광원 변화는 GPU 렌더 테스트 결과 이미지로 비교한다.
- 문서와 어긋나는 변경은 해당 `docs/*.md`를 같은 작업에서 갱신한다.
