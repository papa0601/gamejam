class_name FadedMemoryData
extends MemoryFragmentData

const COLOR_ENERGY_IDS: PackedStringArray = ["blue", "red", "yellow", "green", "orange", "purple"]

## 행성에서 최초 한 번 드롭되는 빛바랜 기억 조각의 정적 정의입니다.
@export_group("빛바랜 기억 설정")
@export_range(1, 999, 1) var fixed_level: int = 1
## 첫 복원 시도 때 한 번만 소모하는 고정 색채 에너지 비용입니다.
@export var restoration_color_energy_cost: Dictionary = {}

func is_valid_definition() -> bool:
	if not super.is_valid_definition() or fixed_level <= 0:
		return false
	for color_id in COLOR_ENERGY_IDS:
		if not restoration_color_energy_cost.has(color_id) or int(restoration_color_energy_cost[color_id]) < 0:
			return false
	return true
