# tests — 러너·공용 테스트: hl-godot-architect / 영역 테스트: 각 봇

## 실행
```
GODOT="C:/Users/sorae/Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe"
"$GODOT" --headless --path tina/singularity --import
"$GODOT" --headless --path tina/singularity --script res://tests/run_tests.gd            # 전체(GPU 테스트는 SKIP)
"$GODOT" --headless --path tina/singularity --script res://tests/run_tests.gd -- --filter=data_
"$GODOT" --path tina/singularity --script res://tests/run_tests.gd -- --filter=ui_pixel   # GPU(창 열림)
```
종료 코드: 0 = 전부 통과, 1 = 실패 있음, 2 = 감시 시간(120초) 초과.

## 규칙
- 파일 이름 `<영역>_<내용>_test.gd`, 이 폴더 바로 아래. `core_`/`data_`/`ui_` = architect, `physics_` = physics-engineer, `gravgun_` = gravgun-designer, `render_` = spaghetti-shader.
- `extends "res://tests/support/test_case.gd"` 후 `func run() -> void`(await 가능). `check()`, `check_eq()`, `output_path()`(user://test_output/), `seeded_rng(seed)`.
- GPU 필요: `func requires_gpu() -> bool: return true`. 헤드리스 성공을 GPU 통과로 보지 않는다.
- 저장을 건드리면 `SaveService.use_path("user://test/...")` 후 끝에 원래 경로로 되돌린다.
- 픽셀 격자 검사: `support/pixel_grid.gd` (grid 인자. 4 = 480×270 → 1920×1080).
- CSV fixture는 `fixtures/`에 두고 `.csv.import`(importer="keep")를 함께 둔다.
