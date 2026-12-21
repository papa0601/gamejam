extends Node2D

## World marker at the same polar point used by ProgressTracker.
const EXIT_ATLAS := preload("res://assets/imported/papa0601/platforms_heavy.png")
const UI_THEME := preload("res://assets/fonts/ui_theme.tres")
const TILE_SIZE := Vector2(96, 40)
const CELLS := {"L2": 1, "L4": 2, "L5": 0, "L3": 1}

var _tint: Color
var _cell: int

func setup(row: Dictionary) -> void:
	var id := String(row.lagrange_id)
	name = id
	_cell = CELLS[id]
	_tint = Color(row.color)
	var theta := deg_to_rad(row.theta_deg)
	rotation = theta
	position = PolarMath.to_world(WorldScale.to_px(row.r), theta)
	visible = id != "L3"

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	var unlit := CanvasItemMaterial.new()
	unlit.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = unlit
	if not visible:
		EventBus.l3_revealed.connect(show, CONNECT_ONE_SHOT)

func _draw() -> void:
	draw_rect(Rect2(-18, -98, 36, 98), Color(_tint, 0.08))
	draw_rect(Rect2(-8, -76, 16, 76), Color(_tint, 0.14))
	draw_rect(Rect2(-2, -51, 4, 51), Color(_tint, 0.50))
	draw_texture_rect_region(EXIT_ATLAS, Rect2(Vector2(-48, -2), TILE_SIZE),
		Rect2(Vector2(_cell * TILE_SIZE.x, 0), TILE_SIZE))
	var font := UI_THEME.get_font("font", "Label")
	var font_size := UI_THEME.get_font_size("font_size", "Label")
	var label := String(name)
	var left := -roundf(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x * 0.5)
	draw_string_outline(font, Vector2(left, -54), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 2, Color("#080914"))
	draw_string(font, Vector2(left, -54), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, _tint)
