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
var layer: SpriteBatch  ## [singularity3] 떠다니는 조각·불꽃을 모두 그리는 노드 1개
var floating: Array[Dictionary] = []


func _init(assets_ref: AssetsData, parent_node: Node) -> void:
	assets = assets_ref
	rng = RandomNumberGenerator.new()
	rng.seed = hash("debris")
	layer = SpriteBatch.create(parent_node, "BackgroundDebrisBatch")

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


func _scatter(index: int, count: int, size_min: float, size_max: float, tex_key: String, frame_idx: int, effect: Variant) -> Dictionary:
	var near: float = rng.randf()
	var flames: Array[Dictionary] = []
	if effect != null:
		for f in range(EFFECT_FRAMES):
			flames.append(assets.frame_quad(String(effect["texture"]), f, effect["origin"]))

	var s_drift: float = -1.0 if rng.randi() % 2 == 0 else 1.0
	var s_spin: float = -1.0 if rng.randi() % 2 == 0 else 1.0
	return {
		"quad": assets.frame_quad(tex_key, frame_idx),
		"shade": _shade(near),
		"flames": flames,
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
	layer.begin()
	for d in floating:
		var at: float = Easing.wrap_angle(float(d["angle"]) + float(d["drift"]) * time_v - va * float(d["parallax"]))
		if absf(at) >= PI * 0.5:
			continue
		var dist: float = float(d["radius"]) * vz
		var spot: Vector2 = Vector2(vx + sin(at) * dist, vy - cos(at) * dist)
		var sc: float = float(d["size"]) * vz
		if not layer.sees(spot, 64.0 * sc):
			continue
		var min_gap: float = INF
		for it in items:
			min_gap = minf(min_gap, spot.distance_to(Vector2(float(it["x"]), float(it["y"]))))
		var alpha: float = clampf((min_gap / vz - CLEAR_MIN) / (CLEAR_MAX - CLEAR_MIN), 0.0, 1.0)
		if alpha <= 0.0:
			continue
		var body: Transform2D = Transform2D(at + float(d["lean"]) + float(d["spin"]) * time_v, Vector2(sc, sc), 0.0, spot)
		var shade: Color = d["shade"]
		layer.add(d["quad"], body, Color(shade, alpha))
		var flames: Array = d["flames"]
		if not flames.is_empty():
			var eff: Dictionary = d["effect"]
			var flame: Dictionary = flames[int(floor(time_v / float(eff["frame_time"]))) % EFFECT_FRAMES]
			var local: Transform2D = Transform2D(float(eff["rotation"]), Vector2(float(eff["x"]), float(eff["y"])))
			layer.add(flame, body * local, Color(1.0, 1.0, 1.0, alpha * EFFECT_ALPHA * lerpf(0.6, 1.0, float(d["near"]))))
	layer.commit()


static func _shade(near: float) -> Color:
	return Easing.hex_color(SHADE_FAR).lerp(Easing.hex_color(SHADE_CLOSE), near)
