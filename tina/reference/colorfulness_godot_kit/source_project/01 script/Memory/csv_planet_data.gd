class_name CsvPlanetData
extends Resource

## 행성의 공유 정적 정의입니다. 실제 탐사 상태는 MemorySystem이 소유합니다.
@export var planet_id: StringName
@export var group_id: StringName
@export var display_name: String = "새 행성"
@export_multiline var description: String = ""
@export var galactic_position: Vector2 = Vector2.ZERO
@export var previous_galactic_positions: Array[Vector2] = []
@export var color: Color = Color.WHITE
@export var radius: float = 14.0
@export var texture: Texture2D
@export var world_scene: PackedScene
@export var planet_memory_fragment: FadedMemoryData
@export var memory_fragment_drops: Array[MemoryFragmentData] = []
@export var exploration_target := "100"
@export var fragment_respawn_interval_range := Vector2.ZERO
@export var fragment_respawn_acceleration_enabled := true

func get_exploration_target():
	return int(exploration_target) if exploration_target.is_valid_int() else EconomyNumber.from_save(exploration_target)

func is_valid_definition() -> bool:
	var valid_respawn := fragment_respawn_interval_range == Vector2.ZERO or (fragment_respawn_interval_range.x > 0.0 and fragment_respawn_interval_range.y >= fragment_respawn_interval_range.x)
	return not planet_id.is_empty() and not group_id.is_empty() and planet_memory_fragment != null and planet_memory_fragment.is_valid_definition() and radius > 0.0 and EconomyNumber.compare(get_exploration_target(), 0) > 0 and valid_respawn
