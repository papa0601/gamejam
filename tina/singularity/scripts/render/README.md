# scripts/render — 담당: hl-spaghetti-shader

오프스크린 캐릭터 버퍼, 그리드 스냅 왜곡(스파게티화), 1px 후처리 외곽선, 배경(성운·별·궤도선·강착원반·L3 암흑), 펜로즈 링·히트스톱·흔들림 연출. GDD §3 배경, §4, §7. 원칙 3(믹셀 금지).

## 붙일 곳
- 월드 버퍼: `%WorldViewport` (SubViewport, 논리 해상도 = 창/정수배율, Nearest, 2D 픽셀 스냅). `World` CanvasLayer 0 안의 `WorldView`(SubViewportContainer, stretch)가 정수 배율로 확대 표시한다. 구조를 바꾸면 `tests/core_main_scene_smoke_test.gd`를 함께 고친다.
- 배경: `%Background` (z −100). 키트 `nebula.gdshader`, `star_field.gd`, `background.gd` 이식 대상(REUSE_INDEX A). **StarField는 고정 시드로**(키트 무작위 문제).
- 캐릭터 버퍼: `%Player` 아래에 `astronaut_visual.tscn`을 인스턴스하고 `player`와 `animation_source`를 할당한다. 원래 `Body`는 애니메이션 시간·프레임 공급원으로 숨긴다. 입력 셀은 64×64, 명세상 발 기준은 (32,48), 출력 버퍼는 64×128, 출력 발끝은 (32,128)이다. 장착 위치는 월드 단위로 읽고 렌더 결과를 맞추기 위해 물리 좌표를 변경하지 않는다.
- 효과: `%Effects` (z 20). papa 링·파티클 시트는 `data/sprite_sheets.csv`의 `penrose_rings`, `penrose_particles`(`SpriteSheetLibrary.build_sprite_frames`). papa는 링을 비정수 배율로 키웠으나 여기서는 정수만.
- 쉘터 판정은 bootstrap이 `shelter_clearance_changed`를 받아 전달한다. 배경과 별은 현재 SubViewport의 크기·캔버스 변환을 직접 읽으므로 `view_height_changed` 구독은 필요하지 않다.
- 렌더러는 **gl_compatibility**. 셰이더는 Compatibility에서 동작해야 한다.
- 테스트: `tests/render_*_test.gd`, GPU 필요 시 `requires_gpu()`에서 true. 격자 검사는 `tests/support/pixel_grid.gd`(`PixelGridCheck.find_off_grid(image, grid)`), 출력은 `output_path()`(user://test_output/).

## 슬라이스 연결

- 우주인은 `body_width`, `body_height`, `stretch`, `compressed`를 매 프레임 읽는다. 외부 구동은 `set_dimensions(width, height, stretch, bend, compressed)`를 사용한다. `bend`는 머리의 최대 수평 편차(px)다. 최종 외곽선 포함 높이는 `ceil(body_height)`이며 유효 범위는 3–128px다. 정수 높이는 그대로 일치하고, 소수 높이는 최대 1px 미만 올린다. 정수 게이트에서는 48.01px 높이가 49px로 표시되어 초과 판정과 일치한다. 발에 닿는 아래쪽 외곽선까지 접촉점 위에 둔다. 셀 매 프레임의 가시 최하단을 접촉점에 정렬하므로 원본 공중 포즈의 여백은 정규화된다.
- 접지 중 우주인 렌더의 발 경계와 발판의 접선은 평행하다. 렌더의 발 경계와 물리의 접지 위치는 같은 원점을 공유한다.
- 본 게임의 쉘터 게이트는 발판 원점의 `ShelterAssembly` 타일로 표시한다. bootstrap은 `set_clearance(can_enter, compressed)`로 권위 판정을 전달하고 우주인 외곽선도 같은 값을 사용한다. `shelter_gate_visual.gd`는 독립 프리뷰에서 `preview_enabled = true`로 켠다.
- `res://assets/imported/character_astronaut/frame_masks.json`의 키는 `idle_breath/0`처럼 원본 시트 클립과 셀 번호다. `Body`의 AtlasTexture 영역을 사용해 재생 순서가 달라도 원본 셀을 찾는다. 등록 대상은 대기 12장, 이동 16장, 점프 8장, 차징·착지 각 3장이다. R 픽셀을 지우고 G 픽셀을 바이저로 옮겨 몸의 해당 픽셀을 `#3E2731`로 채운다. 차징·착지 시트 PNG도 기존 시트와 같은 폴더에 둔다.
- 13px 이하에서는 차징 `idle_charge/2` 또는 착지 `idle_land/0`을 사용한다. 두 포즈의 바이저는 높이 13px에서 10×6을 유지한다. 차징 중 14–17px는 01, 그 위는 00을 쓴다. 공간이 생긴 착지는 `Body` 재생 순서로 복원하고, 일반 상태는 그 순간의 `Body` 프레임을 표시한다.
- 펜로즈 예측은 `PlayerBody.preview_points`, `penrose_heat`, `penrose.dot_gap`을 받아 어두운 1px 테두리와 2×2 중심점으로 그린다. `AstronautVisual`이 이 표시를 제공하는 동안 기존 physics `PenrosePreview`를 숨긴다.
- `laser_beam_visual.tscn`은 `set_endpoints(muzzle_world, target_world)`, `begin(Mode.PULL/PUSH)`, `release()`를 제공한다. `show_frame(mode, phase, slot)`은 정지 검증용이다. 빔 PNG 3개와 `laser_beam.palette.json`을 Git에서 제외한 `res://assets/vfx/pixel_beam/`에서 읽는다. PNG는 Godot의 Texture2D 리맵으로, 팔레트는 JSON으로 읽는다. 필요한 파일이 없으면 빔 표시를 생략한다. 승인된 게임 내보내기에는 세 Texture2D 리맵과 JSON을 포함하고 에셋 파일은 별도로 배포하지 않는다.
- 빔 동작은 몸통과 총구가 모두 있는 Loop 00으로 시작한다. 같은 입력 틱에 해제되면 첫 GPU 프레임만 유지한 뒤 End 잔광으로 넘어간다. 로컬 시트가 없으면 중력총 오버레이가 래치 동안 모드 색상의 1px 빔을 그린다.
- `gravgun_pixel_draw.gd`의 `draw_reticle(node)`와 `draw_overlay(node)`는 기존 중력총 표시 노드의 `_draw()`에서 호출한다. 커서, 에너지 아크, 고스트 호, 락온·합성 고리는 월드 버퍼의 정수 화면 좌표에서 1px 사각형으로 그린다.
- `space_background.tscn`은 월드 SubViewport 안에 인스턴스한다. 자체 CanvasLayer −1에서 그린다. `set_flight_state(theta_rad, screen_velocity)`에 화면 상대 속도를 전달하면 별 항적과 L3 조도가 반영된다.

## 줌과 GPU 확인

`pixel_world_view.gd`의 `requested_size(radius, tactical)`는 240×135, 480×270, 960×540 중 하나를 반환한다. `altitude_changed`의 반경과 기본 임계값 1350±60은 모두 GDD 고도 단위다. 논리 px 반경을 전달하는 호출부는 물리에서 환산한 경계와 히스테리시스 반폭을 `configure_zoom_thresholds(lower_boundary_px, hysteresis_px)`로 넘긴다. Z는 한 단계 넓힌다. Camera2D의 zoom은 (1,1)이고 회전은 월드 SubViewport에 래스터화한다. 물리 출력 픽셀 크기를 `layout()`에 주면 월드 버퍼 크기와 Nearest 정수 표시 사각형이 나온다. 960×540 미만 출력에서는 화면에 들어가는 논리 픽셀만 표시한다.

본 게임의 `WorldDisplay`가 월드 버퍼 크기와 입력 역변환을 관리한다. HUD는 별도 CanvasLayer의 배율을 쓴다. 월드 입력은 표시 사각형 원점과 정수 배율을 역변환한 다음 카메라 좌표로 변환한다.

창 모드에서 `--path tina/singularity --resolution 960x540 res://scenes/render/render_preview.tscn`을 실행한다. 1/2/3은 뷰 단계, R은 0°/45°/90°/180° 순환이다. GPU 검사 명령은 `--path tina/singularity --resolution 960x540 --script res://tests/run_tests.gd -- --filter=render_slice`다. 로컬 빔이 있으면 픽셀을 검사하고, 없으면 빔 표시가 생략되는 것을 검사한다.
