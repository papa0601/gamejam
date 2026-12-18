class_name TravelDefinition
extends Resource

## 항해의 공유 정적 밸런스 정의입니다.
@export var base_fuel_cost_per_distance := 1.0
@export var base_travel_speed := 1.0
@export var departure_grace_seconds := 1.5
@export var warp_acceleration_seconds := 3.0
@export var warp_deceleration_seconds := 4.0
@export var galaxy_bounds := Rect2(-115.0, -80.0, 230.0, 160.0)

func is_valid_definition() -> bool:
	return base_fuel_cost_per_distance > 0.0 \
		and base_travel_speed > 0.0 \
		and departure_grace_seconds >= 0.0 \
		and warp_acceleration_seconds > 0.0 \
		and warp_deceleration_seconds > 0.0 \
		and galaxy_bounds.size.x > 0.0 \
		and galaxy_bounds.size.y > 0.0
