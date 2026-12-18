class_name EngineEffectDefinition
extends Resource

@export var frames: SpriteFrames
@export var mount := Vector2i(-11, 73)
@export var lights: Array[ModuleLightDefinition] = []

func is_valid() -> bool:
	if frames == null:
		return false
	for animation_name in [&"ignition", &"fire", &"extinguish"]:
		if not frames.has_animation(animation_name) or frames.get_frame_count(animation_name) == 0 or frames.get_animation_speed(animation_name) <= 0.0:
			return false
	if frames.get_animation_loop(&"ignition") or frames.get_animation_loop(&"extinguish") or not frames.get_animation_loop(&"fire"):
		return false
	for lighting in lights:
		if lighting == null or not lighting.is_valid():
			return false
	return true
