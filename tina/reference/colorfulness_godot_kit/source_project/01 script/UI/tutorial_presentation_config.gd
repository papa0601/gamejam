class_name TutorialPresentationConfig
extends Resource

@export var position := Vector2i(680, 208)
@export var size := Vector2i(560, 80)
@export var text_width := 424
@export var button_width := 128
@export var font_size := 20
@export var button_font_size := 16

func is_valid_definition() -> bool:
	for value in [position.x, position.y, size.x, size.y, text_width, button_width, font_size, button_font_size]:
		if value < 0 or value % 4 != 0:
			return false
	return text_width + button_width + 8 <= size.x and size.y > 0
