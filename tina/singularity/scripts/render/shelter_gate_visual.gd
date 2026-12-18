extends Node2D

const Colors := preload("res://scripts/render/shelter_colors.gd")
@export_range(1, 128) var clearance := 24
@export_range(1, 128) var opening_width := 26
## Standalone render previews opt in. Gameplay uses ShelterAssembly.
@export var preview_enabled := false:
	set(value):
		preview_enabled = value
		queue_redraw()
var can_enter := true
var compressed := false

func _ready() -> void:
	# Draw in the platform frame, above its rigid sprite.
	z_index = 1

## Attach at the OrbitPlatform origin (top center). Inputs are logical pixels.
func configure_opening(clearance_px: float, width_px: float) -> void:
	clearance = maxi(1, roundi(clearance_px))
	opening_width = maxi(1, roundi(width_px))
	queue_redraw()

func set_clearance(allowed: bool, under_pressure := false) -> void:
	can_enter = allowed
	compressed = under_pressure
	queue_redraw()

func _draw() -> void:
	if not preview_enabled:
		return
	var left := -floori(opening_width / 2.0)
	for y in range(-clearance - 1, 0):
		_draw_pixel(Vector2i(left - 1, y))
		_draw_pixel(Vector2i(left + opening_width, y))
	for x in range(left, left + opening_width):
		_draw_pixel(Vector2i(x, -clearance - 1))

func _draw_pixel(p: Vector2i) -> void:
	var color := Colors.clearance_color(can_enter)
	if compressed and ((p.x + p.y) & 1) == 1:
		color = color.darkened(0.32)
	draw_rect(Rect2(Vector2(p), Vector2.ONE), color)
