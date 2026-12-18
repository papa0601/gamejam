class_name MemoryPiece
extends Resource

## 플레이 중 획득한 기억 조각의 상태입니다. 정적 정의(Resource)를 수정하지 않습니다.
@export var source: MemoryFragmentData
@export var level: int = 1
@export var is_faded: bool = false
## 소유/해금/복원도는 정적 Resource 정의가 아닌 플레이 진행 상태입니다.
@export var unlocked: bool = false
@export var owned: bool = false
@export var restoration: int = 0
@export var restoration_requirement: int = 1
@export var star_essence_cost_per_attempt: int = 0
@export var color_energy_cost: Dictionary = {}
@export var color_energy_paid: bool = false
@export var color_energy_reward: Dictionary = {}
@export var color_energy_rewarded: bool = false
@export var restored: bool = false

static func from_fragment(definition: MemoryFragmentData, rolled_level: int) -> MemoryPiece:
	var piece := MemoryPiece.new()
	piece.source = definition
	piece.level = max(1, rolled_level)
	piece.unlocked = true
	piece.owned = true
	piece.color_energy_reward = definition.color_energy_reward.duplicate()
	return piece

static func from_faded(definition: FadedMemoryData) -> MemoryPiece:
	var piece := from_fragment(definition, definition.fixed_level)
	piece.is_faded = true
	piece.restoration_requirement = 1
	piece.color_energy_cost = definition.restoration_color_energy_cost.duplicate()
	return piece

func display_name() -> String:
	return source.display_name if source else "알 수 없는 기억"
