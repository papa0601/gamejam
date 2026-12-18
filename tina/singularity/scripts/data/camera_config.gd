class_name CameraConfig
extends Resource

## 회전 극좌표 카메라 + 길이 수축 카메라(오너 추가) + 전술 줌. 스키마 = godot-architect, 수치 = hl-physics-engineer(카메라).
## 줌 방식이 원칙 3(믹셀 금지)을 지키는지는 hl-spaghetti-shader가 검증한다.
## 값은 "논리 화면 높이에 보이는 월드 단위" 기준. 아래 값은 임시값이다(HTML actualZoom 0.78 근방에서 역산, 미확정).

@export var angular_damping := 7.5 ## 카메라 각도 추적 보간 속도 (HTML camTheta lerp dt*7.5)
## 아래 두 값은 참고 신호 전용(PolarCamera.target_view_changed, 구독자 없음). 실제 시야는 zoom_step_* 사다리가 정한다.
@export var view_height_at_event_horizon := 220.0 ## 길이 수축: R_EH 근처(가장 좁음)에서 보이는 월드 높이
@export var view_height_at_target := 420.0 ## 길이 수축: R_TARGET 근처(가장 넓음)에서 보이는 월드 높이
@export var contraction_curve := 1.0 ## 반경 → 시야 보간 곡선 지수
@export var tactical_view_multiplier := 2.0 ## Z 전술 줌: 일반 시야 대비 배율
@export var player_anchor_y := 0.66 ## 화면 위에서 플레이어 기준점 비율 (HTML getAnchor)

@export_group("줌 단계 사다리 (정수 배율, 2026-12-19 오너 결정)")
## 기준 단계 버퍼 높이(논리 px). 창 높이 / 이 값을 반올림한 정수가 기준 배율 k_b (1080p → 4).
@export var zoom_step_base_height := 270.0
## 기준 배율 대비 정수 배율 계수. 단계 k = round(k_b × 계수), 시야 비율 ≈ 1/계수(2배 좁음 ~ 2배 넓음).
## 계수 ×2, ×1.5 | ×1 | ×0.75, ×0.5. 1080p(base 540) → k 4,3,2,1 = 높이 270,360,540(기본),1080(Z 전술). (base 270이면 135~540)
## 2/3·4/3 대신 계수(1.5, 0.75)를 쓰는 이유: float 오차 없이 반올림(7.5 → 8)이 맞게.
@export var zoom_step_k_factors := PackedFloat32Array([2.0, 1.5, 1.0, 0.75, 0.5])
## 길이 수축 → 단계: 이 고도(GDD) 이하에서 가장 좁은 시야(1/최대 계수), zoom_contraction_r_far 이상에서 기준 비율 1. 사이는 contraction_curve.
@export var zoom_contraction_r_near := 900.0
@export var zoom_contraction_r_far := 1800.0
## 단계 히스테리시스: 인접 두 단계 높이 차의 이 비율만큼 중점을 넘어야 단계를 옮긴다.
@export var zoom_step_hysteresis := 0.12

@export_group("속도 줌·흔들림 (physics_defaults.gd에서 옮길 자리)")
@export var speed_zoom_reference := 1400.0 ## 이 속도에서 속도 줌 최대
@export var speed_zoom_max := 0.12 ## 연속 목표 시야 최대 추가 비율
@export var speed_threshold_shift := 120.0 ## 최고 속도에서 버퍼 단계 판정 반경을 이만큼 앞당김
@export var shake_decay := 28.0 ## 흔들림 세기 감소(논리 px/초)

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if view_height_at_event_horizon <= 0.0 or view_height_at_event_horizon > view_height_at_target:
		errors.append("camera_config: 길이 수축은 낮은 고도일수록 좁아야 합니다(eh <= target)")
	if tactical_view_multiplier < 1.0:
		errors.append("camera_config: tactical_view_multiplier >= 1")
	if player_anchor_y <= 0.0 or player_anchor_y >= 1.0:
		errors.append("camera_config: player_anchor_y는 (0,1)")
	if speed_zoom_reference <= 0.0 or speed_zoom_max < 0.0 or speed_threshold_shift < 0.0 or shake_decay < 0.0:
		errors.append("camera_config: 속도 줌·흔들림 값 오류")
	if zoom_step_base_height <= 0.0 or zoom_step_k_factors.is_empty() or not zoom_step_k_factors.has(1.0):
		errors.append("camera_config: zoom_step_base_height > 0, zoom_step_k_factors에 기준 계수 1.0 포함")
	for f in zoom_step_k_factors:
		if f <= 0.0:
			errors.append("camera_config: zoom_step_k_factors는 양수")
	if zoom_contraction_r_far <= zoom_contraction_r_near:
		errors.append("camera_config: zoom_contraction_r_far > zoom_contraction_r_near")
	if zoom_step_hysteresis < 0.0 or zoom_step_hysteresis >= 0.5:
		errors.append("camera_config: zoom_step_hysteresis는 [0, 0.5)")
	return errors
