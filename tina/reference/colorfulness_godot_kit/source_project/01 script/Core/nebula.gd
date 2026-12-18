extends ColorRect

@export_range(1, 32) var pixel_grid := 4
var scroll_offset := 0.0

func _ready() -> void:
	material = material.duplicate()
	material.set_shader_parameter("pixel_size", float(pixel_grid))
	get_viewport().size_changed.connect(_resize_to_viewport)
	_resize_to_viewport()

func _resize_to_viewport() -> void:
	size = get_viewport_rect().size

func set_scroll_offset(value: float) -> void:
	scroll_offset = value
	material.set_shader_parameter("scroll_offset", scroll_offset)
