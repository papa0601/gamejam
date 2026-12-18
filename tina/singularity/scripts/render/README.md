# scripts/render — 담당: hl-spaghetti-shader

오프스크린 캐릭터 버퍼, 그리드 스냅 왜곡(스파게티화), 1px 후처리 외곽선, 배경(성운·별·궤도선·강착원반·L3 암흑), 펜로즈 링·히트스톱·흔들림 연출. GDD §3 배경, §4, §7. 원칙 3(믹셀 금지).

## 붙일 곳
- 월드 버퍼: `%WorldViewport` (SubViewport, 논리 해상도 = 창/정수배율, Nearest, 2D 픽셀 스냅). `World` CanvasLayer 0 안의 `WorldView`(SubViewportContainer, stretch)가 정수 배율로 확대 표시한다. 구조를 바꾸면 `tests/core_main_scene_smoke_test.gd`를 함께 고친다.
- 배경: `%Background` (z −100). 키트 `nebula.gdshader`, `star_field.gd`, `background.gd` 이식 대상(REUSE_INDEX A). **StarField는 고정 시드로**(키트 무작위 문제).
- 캐릭터 버퍼: `%Player` 아래 `Body`(AnimatedSprite2D, 64×64 프레임, centered=false, offset (−32,−64))를 SubViewport(예: 64×128)로 옮겨 왜곡. Body의 scale을 직접 바꾸지 말 것.
- 효과: `%Effects` (z 20). papa 링·파티클 시트는 `data/sprite_sheets.csv`의 `penrose_rings`, `penrose_particles`(`SpriteSheetLibrary.build_sprite_frames`). papa는 링을 비정수 배율로 키웠으나 여기서는 정수만.
- 구독 신호: `player_dimensions_changed`, `shelter_clearance_changed`, `penrose_leap_charged`, `penrose_leap_fired`, `hitstop_requested`, `camera_shake_requested`, `altitude_changed`, `view_height_changed`, `l3_revealed`.
- 렌더러는 **gl_compatibility**. 셰이더는 Compatibility에서 동작해야 한다.
- 테스트: `tests/render_*_test.gd`, GPU 필요 시 `requires_gpu()`에서 true. 격자 검사는 `tests/support/pixel_grid.gd`(`PixelGridCheck.find_off_grid(image, grid)`), 출력은 `output_path()`(user://test_output/).
