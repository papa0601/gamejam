class_name JumpConfig
extends Resource

## 작용·반작용 점프와 경량 발판 4종 보정 (GDD §4). 스키마 = godot-architect, 수치 = hl-physics-engineer.
## 질량 등급별 값(질량, 반동 비율, 사거리 배율)은 data/mass_balance.csv에 있다.

@export var min_jump_efficiency := 0.68 ## 보정 1: 가장 가벼운 발판에서도 기본 점프력의 68%
@export var elastic_window := 0.25 ## 보정 2: 경량 발판 착지 후 이 시간(초) 안에 재도약하면 탄성
@export var elastic_efficiency_min := 0.90 ## 보정 2: 탄성 반환 추진력 하한
@export var elastic_efficiency_max := 1.00 ## 보정 2: 탄성 반환 추진력 상한
@export var fusion_min_relative_speed := 30.0 ## 보정 4: 경량 2개 합성 최소 상대 속도 (HTML: 겹침 + |Δv| > 30)
@export var base_jump_speed := 530.0 ## HTML executeJump vBase 최대값
@export var charge_full_time := 0.5 ## Space를 이만큼 누르면 차징 100% (HTML)
@export var charge_ratio_min := 0.36 ## 탭 점프 비율 (HTML)
@export var coyote_time := 0.09 ## (HTML COYOTE_TIME)
@export var player_mass := 1.0 ## HTML PLAYER_MASS_NORMAL
@export var player_base_width := 16.0 ## 직립 폭, 논리 px
@export var player_base_height := 25.0 ## 직립 높이, 논리 px

## 아래는 physics_defaults.gd 임시 상수를 옮길 자리(2026-12-19 architect 추가). 기본값 = 현재 임시값(HTML).
## 값 확정·코드 전환은 hl-physics-engineer. 단위는 GDD 월드 단위(px 환산은 GravityConfig.world_px_per_unit).
@export_group("스파게티화 치수 (HTML step)")
@export var stretch_start_r := 1900.0 ## 이 반경 아래에서 늘어나기 시작
@export var stretch_exponent := 1.35
@export var stretch_extra := 2.0 ## 최대 배율 = 1 + stretch_extra
@export var width_exponent := 0.42 ## 폭 = base / stretch^width_exponent
@export var min_width := 8.0 ## 논리 px
@export var crouch_factor := 0.52 ## 웅크림 키 비율
@export_group("이동·점프 (HTML executeJump, step)")
@export var walk_speed := 225.0
@export var crouch_walk_speed := 95.0
@export var air_control := 215.0
@export var jump_tangent_input := 195.0
@export var inherited_tangent_share := 0.78
@export var jump_recoil_share := 0.6 ## 발판 vr -= m/(M+m) · vBase · 이 값
@export var landing_recoil_share := 0.16
@export_group("질량추·잔해 보유")
@export var mass_loaded_mult := 1.45 ## 잔해를 들면 플레이어 질량 ×
@export var mass_light_mult := 0.65 ## 발사 뒤 일시 경량화 ×
@export var light_buff_duration := 4.0 ## 초
@export var penrose_tangent_input := 265.0
@export_group("쉘터")
@export var shelter_compress_rate := 0.9
@export var shelter_snap_speed := 240.0
@export var shelter_snap_min := 0.2
@export var shelter_reject_speed := 165.0

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if min_jump_efficiency <= 0.0 or min_jump_efficiency > 1.0:
		errors.append("jump_config: min_jump_efficiency는 (0, 1] 이어야 합니다")
	if elastic_window <= 0.0 or elastic_window > 1.0:
		errors.append("jump_config: elastic_window 범위 오류")
	if elastic_efficiency_min < min_jump_efficiency or elastic_efficiency_min > elastic_efficiency_max or elastic_efficiency_max > 1.0:
		errors.append("jump_config: 탄성 효율은 68% 하한 이상, min <= max <= 1 이어야 합니다")
	if charge_ratio_min <= 0.0 or charge_ratio_min > 1.0 or charge_full_time <= 0.0:
		errors.append("jump_config: 차징 값 오류")
	if stretch_extra < 0.0 or min_width <= 0.0 or crouch_factor <= 0.0 or crouch_factor > 1.0:
		errors.append("jump_config: 스파게티화 치수 값 오류(stretch_extra >= 0, min_width > 0, 0 < crouch_factor <= 1)")
	if mass_loaded_mult <= 0.0 or mass_light_mult <= 0.0 or light_buff_duration < 0.0:
		errors.append("jump_config: 질량 배율은 양수, light_buff_duration >= 0")
	return errors
