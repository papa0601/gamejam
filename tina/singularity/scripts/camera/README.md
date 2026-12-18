# scripts/camera — 담당: hl-physics-engineer (카메라)

회전 극좌표 카메라(+r가 항상 위), 각도 감쇠 보간, **길이 수축 카메라**(고도가 낮을수록 시야가 좁아짐, 오너 추가), Z 전술 줌. GDD §3.

## 붙일 곳
- 노드: `scenes/main.tscn`의 `%Camera` (Camera2D, `WorldViewport` 안, `ignore_rotation = false`). 여기에 스크립트를 붙이면 `bootstrap.gd`의 임시 추적(`_placeholder_camera_follow`)은 자동으로 꺼진다.
- 입력 받기: `EventBus.altitude_changed(r, theta)` 구독. `tactical_zoom` 액션(Z).
- 보낼 신호: `tactical_zoom_changed(tactical)`, `view_height_changed(world_height)`. `hitstop_requested`, `camera_shake_requested`는 구독.
- 수치: `data/camera_config.tres` (CameraConfig: `angular_damping` 7.5, `view_height_at_event_horizon`/`view_height_at_target`(임시값), `tactical_view_multiplier`, `player_anchor_y` 0.66).

## 주의 (원칙 3)
카메라 회전·줌은 저해상도 월드 버퍼(`%WorldViewport`, 논리 해상도) **안에서** 적용되고 최종 출력은 정수 배율로 확대된다. 연속 줌은 스프라이트를 비정수 배율로 재표본화하므로 믹셀 위험이 있다. 줌 방식(버퍼 크기를 바꿀지, 정수 단계만 쓸지)은 hl-spaghetti-shader가 검증한다.
