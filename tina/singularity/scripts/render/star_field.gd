extends Node2D

# Seeded and adapted from Colorfulness StarField. Coordinates are logical pixels.
const STAR_COUNT := 75
@export var star_seed := 1279
var stars: Array[Vector4] = []
var drift := Vector2.ZERO
var motion := Vector2.ZERO
var brightness := 1.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = star_seed
	for index in STAR_COUNT:
		var p := Vector2(rng.randf(), rng.randf())
		var size_px := 2.0 if rng.randf() < 0.08 else 1.0
		stars.append(Vector4(p.x, p.y, size_px, rng.randf_range(0.3, 1.0)))

func set_motion(offset: Vector2, streak: Vector2, luminance: float) -> void:
	drift = offset
	motion = streak
	brightness = luminance
	queue_redraw()

func _draw() -> void:
	var bounds := get_viewport_rect().size
	if bounds.x < 1.0 or bounds.y < 1.0:
		return
	for star in stars:
		var origin := (Vector2(star.x, star.y) * bounds + drift * star.w).floor()
		var streak := (motion.limit_length(24.0) * star.w).round()
		var steps := maxi(absi(int(streak.x)), absi(int(streak.y)))
		var luminance := snappedf(lerpf(0.55, 0.94, star.w) * brightness, 1.0 / 32.0)
		var color := Color(luminance, luminance, minf(luminance + 0.07, 1.0))
		for i in range(steps + 1):
			var p := origin - (streak * float(i) / maxf(steps, 1)).round()
			for y in int(star.z):
				for x in int(star.z):
					var pixel := (p + Vector2(x, y)).posmodv(bounds)
					draw_rect(Rect2(pixel, Vector2.ONE), color)
