class_name ModuleSkinDefinition
extends Resource

@export var skin_id: StringName
@export var module_id: StringName
@export var texture: Texture2D
@export var region := Rect2i(0, 0, 64, 64)
@export var attachment_anchor := Vector2i(32, 64)
@export var light: ModuleLightDefinition

func is_valid() -> bool:
	return not skin_id.is_empty() and SkinCatalog.MODULE_IDS.has(module_id) and texture != null and region.size.x > 0 and region.size.y > 0 and Rect2i(Vector2i.ZERO, Vector2i(texture.get_size())).encloses(region) and (light == null or light.is_valid())
