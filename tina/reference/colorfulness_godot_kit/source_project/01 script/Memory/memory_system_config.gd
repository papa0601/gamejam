class_name MemorySystemConfig
extends Resource

## 기억 시스템의 공유 정적 밸런스 정의입니다.
@export var exploration_grade_values: PackedFloat32Array = PackedFloat32Array([0.5, 1.0, 2.0, 4.0])
@export var exploration_variance_range := Vector2(0.85, 1.15)
@export var star_essence_cost_base := 1
@export var star_essence_cost_per_level := 1
@export var fragment_respawn_interval_range := Vector2(180.0, 300.0)
@export var accelerated_fragment_respawn_interval_range := Vector2(20.0, 40.0)

func is_valid_definition() -> bool:
	if exploration_grade_values.is_empty() or star_essence_cost_base < 1 or star_essence_cost_per_level < 0:
		return false
	for grade in exploration_grade_values:
		if grade <= 0.0:
			return false
	return (exploration_variance_range.x > 0.0 and exploration_variance_range.y > 0.0
		and fragment_respawn_interval_range.x > 0.0 and fragment_respawn_interval_range.y >= fragment_respawn_interval_range.x
		and accelerated_fragment_respawn_interval_range.x > 0.0
		and accelerated_fragment_respawn_interval_range.y >= accelerated_fragment_respawn_interval_range.x
		and accelerated_fragment_respawn_interval_range.y < fragment_respawn_interval_range.x)
