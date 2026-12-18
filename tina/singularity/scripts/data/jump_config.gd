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
@export var player_base_width := 20.0 ## HTML PLAYER_BASE_W (월드 단위)
@export var player_base_height := 32.0 ## HTML PLAYER_BASE_H (월드 단위)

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
	return errors
