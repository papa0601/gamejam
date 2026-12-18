# scripts/camera — 담당: hl-physics-engineer (카메라)

회전 극좌표 카메라(+r가 항상 위), 각도 감쇠 보간, **길이 수축 카메라**(고도가 낮을수록 시야가 좁아짐, 오너 추가), Z 전술 줌. GDD §3.

## 붙일 곳
- 노드: `scenes/main.tscn`의 `%Camera` (Camera2D, `WorldViewport` 안, `ignore_rotation = false`). 여기에 스크립트를 붙이면 `bootstrap.gd`의 임시 추적(`_placeholder_camera_follow`)은 자동으로 꺼진다.
- 입력 받기: `EventBus.altitude_changed(r, theta)` 구독. `tactical_zoom` 액션(Z).
- 보낼 신호: `tactical_zoom_changed(tactical)`, `view_height_changed(world_height)`. `hitstop_requested`, `camera_shake_requested`는 구독.
- 수치: `data/camera_config.tres` (CameraConfig: `angular_damping` 7.5, `view_height_at_event_horizon`/`view_height_at_target`(임시값), `tactical_view_multiplier`, `player_anchor_y` 0.66).

## 주의 (원칙 3)
카메라 회전·줌은 저해상도 월드 버퍼(`%WorldViewport`, 논리 해상도) **안에서** 적용되고 최종 출력은 정수 배율로 확대된다. 연속 줌은 스프라이트를 비정수 배율로 재표본화하므로 믹셀 위험이 있다. 줌 방식(버퍼 크기를 바꿀지, 정수 단계만 쓸지)은 hl-spaghetti-shader가 검증한다.

## 구현 현황 (2026-12-19)
- `polar_camera.gd` (PolarCamera): 회전 추적(angular_damping), 기준점(player_anchor_y, 실제 뷰포트 높이 기준), Z 토글 → `tactical_zoom_changed`,
  흔들림(정수 px). zoom은 항상 1x. 목표 시야(연속) `world_height_target`·`target_view_scale` → `target_view_changed`.
  요청 버퍼 `requested_size`·`world_size` → `buffer_size_requested`. `view_height_changed`는 WorldDisplay가 없을 때만 보낸다(발신자 중복 방지).
- `zoom_steps.gd` (ZoomSteps): render `pixel_world_view.gd`(읽기 전용) 위에 속도 앞당김(유효 반경 = r + 0~120)을 얹은 어댑터.
  `PolarCamera.effective_zoom_radius()`를 WorldDisplay가 쓰면 속도 줌이 버퍼 단계에 반영된다(architect 요청).

## 단위(2단계 후속)
- 카메라 안의 위치·속도·시야 높이는 px(`WorldScale.px_data`). altitude_changed의 r과 `effective_zoom_radius()`는 GDD 고도 단위다.
- render `pixel_world_view.requested_size`의 1290/1410은 GDD 반경이므로 GDD r을 그대로 넘긴다. 속도 앞당김은 px(최대 75)로 계산해 GDD(120)로 되돌려 더한다.

## 정수 배율 줌 사다리 (2026-12-19 오너 결정: 두 구간 모두 3단계)
- 단계 = 정수 출력 배율 k, 월드 버퍼 = 창 물리 출력 / k. 기준 k_b = round(출력 높이 / `zoom_step_base_height` 270),
  각 단계 k = round(k_b × `zoom_step_k_factors` [2, 1.5, 1, 0.75, 0.5]). 같은 k는 합친다.
- 단계표: 1080p k 8,6,4,3,2 → 135/180/270/360/540. 1440p k 10,8,5,4,3 → 144/180/288/360/480.
  1366×768 k 6,5,3,2 → 128/153/256/384(넓은 쪽 2단계가 k 2로 겹쳐 4단계). 2160p k 16,12,8,6,4 → 1080p와 같은 높이.
- 고도 → 목표 비율: `zoom_contraction_r_near` 900 ~ `zoom_contraction_r_far` 1800(GDD)에서 0.5 → 1.0(`contraction_curve`),
  Z 전술이면 × `tactical_view_multiplier`(2). 목표 높이 = 비율 × 이 창의 기준 단계 높이 → 가장 가까운 단계.
- 히스테리시스: 인접 단계 높이 중점 ± `zoom_step_hysteresis`(0.12) × 높이 차. 창 크기·Z가 바뀌면 바로 가장 가까운 단계로.
- 속도 앞당김(유효 반경 = r + 0~120 GDD)은 그대로 적용된다.
- 1080p 정지 기준 경계(GDD 고도): 하강 270→180 @1428, 180→135 @1014 / 상승 135→180 @1087, 180→270 @1573. 전술은 같은 고도에서 540/360/270.
- 코드: `ZoomSteps.requested_step(cfg, r, speed, tactical, output)`, render `pixel_world_view.gd`의 `step_ladder()`/`quantize_step()`.
  `PolarCamera.requested_buffer_size()`가 결과. WorldDisplay도 같은 사다리를 쓴다.
- 테스트: `tests/physics_zoom_ladder_test.gd`.
