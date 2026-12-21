class_name EcologyConfig
extends Resource

## 발판 생태계(원칙 4: 외곽 파편 유입 + 안쪽 궤도 수축) 스폰 상수. 스키마 = godot-architect,
## 수치 = hl-physics-engineer(배치표 확정은 level-ecologist). physics_defaults.gd 임시 상수를 옮길 자리.
## 기본값 = 2026-12-19 현재 임시값(HTML spawner). 단위 = GDD 월드 단위.

@export_group("유입")
@export var spawn_interval := 0.52 ## 초
@export var platform_cap := 340
## 외곽 유입 반경은 PhysicsTuning.outer_spawn_*(GDD)와 카메라 최대 시야로 PlatformField.outer_spawn_offset_px가 맡는다.
@export var upstream_spawn_above := 220.0 ## 플레이어 위 +220 ~ +220+span
@export var upstream_spawn_span := 520.0
@export var upstream_spawn_theta := 0.65 ## 상류 각도 폭(rad, ±절반)

@export_group("초기 채우기")
@export var fill_r_min := 680.0
@export var fill_r_max := 3120.0
@export var fill_r_step := 135.0

@export_group("잔해 공급")
@export var debris_chance_influx := 0.12
@export var debris_chance_fill_low := 0.14 ## 하층·중층(r < 1800) 초기 배치
@export var debris_heavy_chance := 0.25

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if spawn_interval <= 0.0 or platform_cap <= 0:
		errors.append("ecology_config: spawn_interval > 0, platform_cap > 0")
	if fill_r_min >= fill_r_max or fill_r_step <= 0.0:
		errors.append("ecology_config: fill_r_min < fill_r_max, fill_r_step > 0")
	for p in [debris_chance_influx, debris_chance_fill_low, debris_heavy_chance]:
		if p < 0.0 or p > 1.0:
			errors.append("ecology_config: 확률은 [0, 1]")
			break
	return errors
