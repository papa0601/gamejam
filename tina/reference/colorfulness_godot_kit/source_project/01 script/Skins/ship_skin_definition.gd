class_name ShipSkinDefinition
extends Resource

@export var skin_id: StringName
@export var texture: Texture2D
@export var origin := Vector2i(128, 64)
@export var module_mounts: Dictionary = {}
@export var landing_anchor := Vector2i(128, 104)
@export var engine_effect: EngineEffectDefinition

func is_valid() -> bool:
	if skin_id.is_empty() or texture == null:
		return false
	for id in SkinCatalog.MODULE_IDS:
		if not module_mounts.get(id) is Vector2i:
			return false
	return engine_effect == null or engine_effect.is_valid()
