class_name EconomyConfig
extends Resource

## 응집 수집의 공유 정적 설정입니다.
@export var cohesion_threshold: int = 1000
@export var cohesion_collection_seconds: float = 30.0

func is_valid_definition() -> bool:
	return cohesion_threshold > 0 and cohesion_collection_seconds > 0.0
