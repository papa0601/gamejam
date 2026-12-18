class_name ModuleLightDefinition
extends Resource

@export var center := Vector2i(32, 32)
@export var color := Color.WHITE
@export var energy := 1.0
@export var texture: Texture2D
@export var texture_scale := 12.0
@export var height := 32.0

func is_valid() -> bool:
	return texture != null and energy >= 0.0 and texture_scale > 0.0 and height >= 0.0
