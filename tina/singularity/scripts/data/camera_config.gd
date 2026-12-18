class_name CameraConfig
extends Resource

## 회전 극좌표 카메라 + 길이 수축 카메라(오너 추가) + 전술 줌. 스키마 = godot-architect, 수치 = hl-physics-engineer(카메라).
## 줌 방식이 원칙 3(믹셀 금지)을 지키는지는 hl-spaghetti-shader가 검증한다.
## 값은 "논리 화면 높이에 보이는 월드 단위" 기준. 아래 값은 임시값이다(HTML actualZoom 0.78 근방에서 역산, 미확정).

@export var angular_damping := 7.5 ## 카메라 각도 추적 보간 속도 (HTML camTheta lerp dt*7.5)
@export var view_height_at_event_horizon := 220.0 ## 길이 수축: R_EH 근처(가장 좁음)에서 보이는 월드 높이
@export var view_height_at_target := 420.0 ## 길이 수축: R_TARGET 근처(가장 넓음)에서 보이는 월드 높이
@export var contraction_curve := 1.0 ## 반경 → 시야 보간 곡선 지수
@export var tactical_view_multiplier := 2.0 ## Z 전술 줌: 일반 시야 대비 배율
@export var player_anchor_y := 0.66 ## 화면 위에서 플레이어 기준점 비율 (HTML getAnchor)

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if view_height_at_event_horizon <= 0.0 or view_height_at_event_horizon > view_height_at_target:
		errors.append("camera_config: 길이 수축은 낮은 고도일수록 좁아야 합니다(eh <= target)")
	if tactical_view_multiplier < 1.0:
		errors.append("camera_config: tactical_view_multiplier >= 1")
	if player_anchor_y <= 0.0 or player_anchor_y >= 1.0:
		errors.append("camera_config: player_anchor_y는 (0,1)")
	return errors
