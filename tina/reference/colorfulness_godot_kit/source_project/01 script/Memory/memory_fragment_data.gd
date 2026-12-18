class_name MemoryFragmentData
extends Resource

## 드롭 가능한 일반 기억 파편의 변하지 않는 정의입니다.
## 실제 획득본의 레벨과 복원 진행도는 MemoryPiece에서 관리합니다.
@export_group("식별 정보")
@export var fragment_id: StringName
@export var display_name: String = "기억 파편"
@export_multiline var description: String = ""
@export var texture: Texture2D
## 정의의 기준 레벨/복원도입니다. 획득본은 행성 구간에서 레벨을 다시 결정합니다.
@export_range(1, 999, 1) var base_level: int = 1
@export_range(1, 999999, 1) var base_restoration_requirement: int = 150
## 복원 완료 즉시 지급할 색채 에너지입니다.
@export var color_energy_reward: Dictionary = {}

func is_valid_definition() -> bool:
	if fragment_id.is_empty() or base_level <= 0 or base_restoration_requirement <= 0:
		return false
	for color_id in color_energy_reward:
		if not FadedMemoryData.COLOR_ENERGY_IDS.has(str(color_id)) or int(color_energy_reward[color_id]) < 0:
			return false
	return true
