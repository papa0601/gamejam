extends Node2D

class Star:
	var pos: Vector2
	var size: float
	var brightness: float
	var depth: float

@export_range(1, 32) var pixel_grid := 4
var stars: Array[Star] = []
var scroll_offset := 0.0
var warp_progress := 0.0
const STAR_COUNT := 75

func _ready() -> void:
	for i in STAR_COUNT:
		var star := Star.new()
		star.pos = Vector2(randf(), randf())
		star.size = 2.0 if randf() < 0.08 else 1.0
		star.brightness = randf_range(0.6, 1.0)
		star.depth = randf_range(0.3, 1.0)
		stars.append(star)

func _process(_delta: float) -> void:
	queue_redraw()

func set_scroll_offset(offset: float) -> void:
	scroll_offset = offset

func set_warp_progress(value: float) -> void:
	warp_progress = value

## 별과 궤적은 같은 격자의 사각형으로 그려 반 픽셀 선 두께와 화면 경계의 끊김을 피합니다.
func get_star_rect(star: Star) -> Rect2:
	var grid := float(pixel_grid)
	var bounds := (get_viewport_rect().size / grid).ceil() * grid
	var origin := (star.pos * bounds / grid).floor() * grid
	var x := fposmod(origin.x - floorf(scroll_offset * star.depth / grid) * grid, maxf(grid, bounds.x))
	var stretch := clampf((warp_progress - 0.2) / 0.6, 0.0, 1.0) * 150.0 * star.depth if star.depth >= 0.4 else 0.0
	var trail := floorf(stretch / grid) * grid
	return Rect2(Vector2(x - trail, origin.y), Vector2(trail + star.size * grid, star.size * grid))

func _draw() -> void:
	var period := ceilf(get_viewport_rect().size.x / pixel_grid) * pixel_grid
	for star in stars:
		var rect := get_star_rect(star)
		var color := Color(star.brightness, star.brightness, star.brightness, 1.0)
		draw_rect(rect, color)
		if rect.position.x < 0.0:
			draw_rect(Rect2(rect.position + Vector2(period, 0), rect.size), color)
		if rect.end.x > period:
			draw_rect(Rect2(rect.position - Vector2(period, 0), rect.size), color)
