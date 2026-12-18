extends Button

signal pickup_requested(encounter_id: int)

const GRID := 4.0
var _encounter_id := 0
var _elapsed := 0.0

func _ready() -> void:
	flat = true
	size = Vector2(64, 64)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = "떠다니는 물체 회수"
	pressed.connect(func() -> void: pickup_requested.emit(_encounter_id))
	hide()
	set_process(false)

func show_pickup(encounter_id: int) -> void:
	_encounter_id = encounter_id
	_elapsed = 0.0
	visible = encounter_id != 0
	set_process(visible)
	if visible:
		_update_position()

func _process(delta: float) -> void:
	_elapsed += delta
	_update_position()

func _update_position() -> void:
	var viewport_size := get_viewport_rect().size
	var drift := Vector2(sin(_elapsed * 0.75) * 28.0, sin(_elapsed * 1.7) * 16.0)
	position = (viewport_size * Vector2(0.60, 0.44) + drift - size * 0.5).snapped(Vector2.ONE * GRID)

func _draw() -> void:
	const PIXELS := [
		"....##....",
		"...#++#...",
		"..#+oo+#..",
		".#+oOOo+#.",
		"#+oOOOOo+#",
		"#+oOOOoo+#",
		".#+oOoo+#.",
		"..#+oo+#..",
		"...#++#...",
		"....##....",
	]
	const COLORS := {"#": Color("#263954"), "+": Color("#486b8e"), "o": Color("#69d8cb"), "O": Color("#c8fff0")}
	for y in PIXELS.size():
		for x in PIXELS[y].length():
			var pixel: String = PIXELS[y][x]
			if COLORS.has(pixel):
				draw_rect(Rect2(Vector2(12, 12) + Vector2(x, y) * GRID, Vector2.ONE * GRID), COLORS[pixel])
