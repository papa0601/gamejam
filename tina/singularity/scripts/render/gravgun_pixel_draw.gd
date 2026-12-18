extends RefCounted

const CYAN := Color("#22d3ee")
const CORAL := Color("#fb7185")
const AMBER := Color("#fbbf24")
const SKY := Color("#38bdf8")
const YELLOW := Color("#fde047")
const RING_BG := Color(0.58, 0.64, 0.72, 0.35)
const OUTLINE := Color(0.03, 0.04, 0.09, 0.85)
const NEIGHBORS := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const ENERGY_RADIUS := 9

static var _rings := {}

## Called inside GravgunReticle._draw(). Position is already in buffer pixels.
static func draw_reticle(node: Node2D) -> void:
	var gun: Node = node.gun
	if not is_instance_valid(gun) or gun.settings == null:
		return
	var pixels: Dictionary[Vector2i, Color] = {}
	var ring := _ring(ENERGY_RADIUS)
	var ratio := clampf(gun.energy / maxf(gun.settings.energy_max, 0.001), 0.0, 1.0)
	var arc_color := CORAL if gun.overheated or gun.mode == gun.Mode.REPEL else CYAN
	var lit := roundi(ratio * ring.size())
	for i in ring.size():
		pixels[Vector2i(ring[i])] = arc_color if i < lit else RING_BG
	if node.grounded_style:
		for distance in range(3, 8):
			for side: Vector2i in NEIGHBORS:
				pixels[side * distance] = CYAN
	else:
		var color := AMBER if gun.is_beaming() else CORAL
		for y in range(-2, 3):
			var x := 4 + (2 - absi(y)) * 2
			for side in [-1, 1]:
				pixels[Vector2i(x * side, 2 * y)] = color
				pixels[Vector2i(x * side, 2 * y + 1)] = color
	if gun.out_of_range_hint and not is_instance_valid(gun.hovered):
		for x in range(-2, 3):
			pixels[Vector2i(x, -ENERGY_RADIUS - 3)] = YELLOW
	var border: Dictionary[Vector2i, bool] = {}
	for pixel in pixels:
		for side: Vector2i in NEIGHBORS:
			var adjacent := pixel + side
			if not pixels.has(adjacent):
				border[adjacent] = true
	for pixel in border:
		node.draw_rect(Rect2(Vector2(pixel), Vector2.ONE), OUTLINE)
	_draw_pixels(node, pixels)

## Called inside GravgunOverlay._draw(). GravityGun owns prediction and targeting.
static func draw_overlay(node: Node2D) -> void:
	var gun: Node = node.gun
	if not is_instance_valid(gun) or not is_instance_valid(gun.player):
		return
	var latched := is_instance_valid(gun.tether)
	var target := (gun.tether if latched else gun.hovered) as OrbitPlatform
	if not is_instance_valid(target) or target.removed:
		return
	var color := SKY
	if latched:
		color = CORAL if gun.mode == gun.Mode.REPEL else CYAN
	var pixels: Dictionary[Vector2i, Color] = {}
	var center: Vector2 = gun.world_to_buffer(target.world_position())
	if latched and (not is_instance_valid(gun.beam_visual) or not gun.beam_visual.visible):
		var start: Vector2 = gun.world_to_buffer(gun.muzzle_position()).round()
		var end := center.round()
		var steps := roundi(maxf(absf(end.x - start.x), absf(end.y - start.y)))
		for i in range(steps + 1):
			pixels[Vector2i(start.lerp(end, float(i) / maxi(steps, 1)).round())] = color
	var ghost: PackedVector2Array = gun.ghost_points()
	var ghost_color := color if latched else Color(color, 0.45)
	for i in range(1, ghost.size()):
		var point: Vector2 = gun.world_to_buffer(ghost[i])
		pixels[Vector2i(point.round())] = ghost_color
	# Keep the lock ring solid where a prediction point overlaps it.
	_add_dashed_ring(pixels, center, 14, color)
	var partner: OrbitPlatform = gun.fusion_guide
	if not is_instance_valid(partner) and not latched and target.is_fusable() and is_instance_valid(gun.field):
		partner = BeamTargeting.fusion_partner(target, gun.field.get_platforms())
	if is_instance_valid(partner) and not partner.removed:
		_add_dashed_ring(pixels, gun.world_to_buffer(partner.world_position()), 11, YELLOW)
	_draw_pixels(node, pixels)

static func _draw_pixels(node: Node2D, pixels: Dictionary[Vector2i, Color]) -> void:
	for pixel in pixels:
		node.draw_rect(Rect2(Vector2(pixel), Vector2.ONE), pixels[pixel])

static func _add_dashed_ring(pixels: Dictionary[Vector2i, Color], center: Vector2, radius: int, color: Color) -> void:
	var origin := Vector2i(center.round())
	var ring := _ring(radius)
	for i in ring.size():
		if i % 6 < 3:
			pixels[origin + Vector2i(ring[i])] = color

static func _ring(radius: int) -> PackedVector2Array:
	if _rings.has(radius):
		return _rings[radius]
	var points := {}
	var x := radius
	var y := 0
	var error := 1 - radius
	while x >= y:
		for p in [Vector2(x, y), Vector2(y, x), Vector2(-y, x), Vector2(-x, y), Vector2(-x, -y), Vector2(-y, -x), Vector2(y, -x), Vector2(x, -y)]:
			points[p] = true
		y += 1
		if error < 0:
			error += 2 * y + 1
		else:
			x -= 1
			error += 2 * (y - x) + 1
	var ordered := points.keys()
	ordered.sort_custom(func(a: Vector2, b: Vector2) -> bool:
		return fposmod(atan2(a.x, -a.y), TAU) < fposmod(atan2(b.x, -b.y), TAU)
	)
	var ring := PackedVector2Array(ordered)
	_rings[radius] = ring
	return ring
