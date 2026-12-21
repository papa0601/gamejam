class_name CameraConfig
extends Resource

## 회전 극좌표 카메라와 고도별 자동 수축.

@export var angular_damping := 7.5 ## 카메라 각도 추적 보간 속도 (HTML camTheta lerp dt*7.5)
@export var contraction_curve := 0.7 ## 고도에 따른 시야 증가 곡선
@export var player_anchor_y := 0.66 ## 화면 위에서 플레이어 기준점 비율 (HTML getAnchor)

@export_group("줌 단계 사다리 (정수 배율, 2026-12-19 오너 결정)")
## 기본 및 최대 버퍼 높이. 창 높이 / 이 값을 반올림해 기준 정수 배율을 정한다.
@export var zoom_step_base_height := 540.0
@export var zoom_step_k_factors := PackedFloat32Array([2.0, 1.5, 1.0])
## 고도(GDD)에서 가장 좁은 시야부터 가장 넓은 시야까지 contraction_curve로 잇는다.
@export var zoom_contraction_r_near := 1372.8
@export var zoom_contraction_r_far := 2272.8
## 단계 히스테리시스: 인접 두 단계 높이 차의 이 비율만큼 중점을 넘어야 단계를 옮긴다.
@export var zoom_step_hysteresis := 0.12

@export_group("속도 줌·흔들림 (physics_defaults.gd에서 옮길 자리)")
@export var speed_zoom_reference := 1400.0 ## 이 속도에서 속도 줌 최대
@export var speed_zoom_max := 0.12 ## 연속 목표 시야 최대 추가 비율
@export var speed_threshold_shift := 120.0 ## 최고 속도에서 버퍼 단계 판정 반경을 이만큼 앞당김
@export var shake_decay := 28.0 ## 흔들림 세기 감소(논리 px/초)

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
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
