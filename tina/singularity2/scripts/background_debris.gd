class_name BackgroundDebris
extends RefCounted

const PIECE_COUNT: int = 20
const CRUMB_COUNT: int = 54
const HEIGHT_MIN: float = 500.0
const HEIGHT_MAX: float = 1550.0
const PARALLAX_MIN: float = 0.66
const PARALLAX_MAX: float = 0.84
const PIECE_SIZE_MIN: float = 0.55
const PIECE_SIZE_MAX: float = 1.0
const CRUMB_SIZE_MIN: float = 0.5
const CRUMB_SIZE_MAX: float = 0.9
const SHADE_FAR: int = 0x525c78
const SHADE_CLOSE: int = 0x8a92aa
const EFFECT_ALPHA: float = 0.6
const CLEAR_MIN: float = 50.0
const CLEAR_MAX: float = 120.0
const DRIFT_MIN: float = 0.3
const DRIFT_MAX: float = 1.0
const SPIN_MIN: float = 1.5
const SPIN_MAX: float = 6.0

const RAD: float = PI / 180.0
const PIECE_FRAMES: int = 12
const CRUMB_FRAMES: int = 12
const EFFECT_FRAMES: int = 8

const EFFECTS: Dictionary = {
	0: {"texture": "flame-small", "x": 16.0, "y": -21.0, "origin": Vector2(0.5, 14.0 / 16.0), "rotation": 0.0, "frame_time": 0.11},
	2: {"texture": "electric-spark", "x": 27.0, "y": -11.0, "origin": Vector2(0.5, 0.5), "rotation": 0.0, "frame_time": 0.075},
	4: {"texture": "flame-jet", "x": 21.0, "y": -17.0, "origin": Vector2(1.0 / 24.0, 0.5), "rotation": -PI * 0.5, "frame_time": 0.085},
}

var assets: AssetsData
var rng: RandomNumberGenerator
var layer: Node2D
var floating: Array[Dictionary] = []


func _init(assets_ref: AssetsData, parent_node: Node) -> void:
	assets = assets_ref
	rng = RandomNumberGenerator.new()
	rng.seed = hash("debris")
	layer = Node2D.new()
	parent_node.add_child(layer)

	var crumbs: Array[Dictionary] = []
	for i in range(CRUMB_COUNT):
		var is_glass: bool = i % 6 == 5
		var tex_key: String = "background-glass-%d" % (1 + (int(i / 6) % 3)) if is_glass else "micro-debris"
		var frame_idx: int = 0 if is_glass else (i % CRUMB_FRAMES)
		crumbs.append(_scatter(i, CRUMB_COUNT, CRUMB_SIZE_MIN, CRUMB_SIZE_MAX, tex_key, frame_idx, null))

	var order: Array[int] = []
	for i in range(PIECE_COUNT):
		order.append(i % PIECE_FRAMES)
	for i in range(order.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp

	var pieces: Array[Dictionary] = []
	for i in range(PIECE_COUNT):
		var f: int = order[i]
		pieces.append(_scatter(i, PIECE_COUNT, PIECE_SIZE_MIN, PIECE_SIZE_MAX, "background-debris", f, EFFECTS.get(f, null)))

	floating = crumbs + pieces
	floating.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["near"]) < float(b["near"]))
	for item in floating:
		layer.add_child(item["body"])


func _scatter(index: int, count: int, size_min: float, size_max: float, tex_key: String, frame_idx: int, effect: Variant) -> Dictionary:
	var near: float = rng.randf()
	var body: Node2D = Node2D.new()
	var image: Sprite2D = assets.make_sprite(tex_key, frame_idx, Vector2(0.5, 0.5))
	image.modulate = _shade(near)
	body.add_child(image)

	var glow: Sprite2D = null
	if effect != null:
		glow = assets.make_sprite(String(effect["texture"]), 0, effect["origin"])
		glow.position = Vector2(float(effect["x"]), float(effect["y"]))
		glow.rotation = float(effect["rotation"])
		glow.modulate.a = EFFECT_ALPHA * lerpf(0.6, 1.0, near)
		body.add_child(glow)

	var s_drift: float = -1.0 if rng.randi() % 2 == 0 else 1.0
	var s_spin: float = -1.0 if rng.randi() % 2 == 0 else 1.0
	return {
		"body": body,
		"glow": glow,
		"effect": effect,
		"near": near,
		"angle": ((float(index) + rng.randf_range(0.1, 0.9)) / float(count)) * TAU,
		"radius": rng.randf_range(HEIGHT_MIN, HEIGHT_MAX),
		"parallax": lerpf(PARALLAX_MIN, PARALLAX_MAX, near),
		"size": lerpf(size_min, size_max, near),
		"drift": rng.randf_range(DRIFT_MIN, DRIFT_MAX) * s_drift * RAD,
		"spin": rng.randf_range(SPIN_MIN, SPIN_MAX) * s_spin * RAD,
		"lean": rng.randf_range(0.0, TAU),
	}


func draw_debris(time_v: float, view: Dictionary, items: Array[Dictionary]) -> void:
	var vx: float = float(view["x"])
	var vy: float = float(view["y"])
	var va: float = float(view["angle"])
	var vz: float = float(view["zoom"])
	for d in floating:
		var at: float = Easing.wrap_angle(float(d["angle"]) + float(d["drift"]) * time_v - va * float(d["parallax"]))
		var body: Node2D = d["body"]
		body.visible = absf(at) < PI * 0.5
		if not body.visible:
			continue
		var dist: float = float(d["radius"]) * vz
		var bx: float = vx + sin(at) * dist
		var by: float = vy - cos(at) * dist
		body.position = Vector2(bx, by)
		body.rotation = at + float(d["lean"]) + float(d["spin"]) * time_v
		var sc: float = float(d["size"]) * vz
		body.scale = Vector2(sc, sc)

		var min_gap: float = INF
		for it in items:
			var dx: float = float(it["x"]) - bx
			var dy: float = float(it["y"]) - by
			min_gap = minf(min_gap, sqrt(dx * dx + dy * dy))
		var gap: float = min_gap / vz
		body.modulate.a = clampf((gap - CLEAR_MIN) / (CLEAR_MAX - CLEAR_MIN), 0.0, 1.0)
		var glow: Sprite2D = d["glow"]
		if glow != null:
			var eff: Dictionary = d["effect"]
			glow.frame = int(floor(time_v / float(eff["frame_time"]))) % EFFECT_FRAMES


static func _shade(near: float) -> Color:
	return Easing.hex_color(SHADE_FAR).lerp(Easing.hex_color(SHADE_CLOSE), near)
