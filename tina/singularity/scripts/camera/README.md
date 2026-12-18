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
