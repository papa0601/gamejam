class_name Junk
extends RefCounted

const LARGE: Array = [
	["background-debris", 6, 0.5],
	["background-debris", 8, 0.52],
	["background-debris", 0, 0.48],
	["debris", 8, 0.95],
	["background-debris", 9, 0.46],
	["background-debris", 7, 0.46],
	["debris", 11, 0.95],
]
const SMALL: Array = [
	["debris", 0, 0.9],
	["debris", 2, 0.9],
	["micro-debris", 8, 1.0],
	["debris", 3, 0.85],
	["micro-debris", 11, 1.0],
	["debris", 1, 0.9],
	["micro-debris", 0, 1.0],
]
const SIZE: float = 1.12
const SPACING: float = 19.0
const LOOSEN: float = 9.0
const BURST: float = 105.0
const EDGE: int = 0xe6ecfa
const ALARM: int = 0xff7a66

var scene: Node
var rng: RandomNumberGenerator
var clumps: Array[Dictionary] = []
var edge: Graphics2D
## [singularity3] 조각마다 Sprite2D(약 1300개)를 만들던 것을 SpriteBatch 노드 1개로 그린다
var batch: SpriteBatch


func _init(game_scene: Node, world: Node2D, platforms: Array[GamePlatform]) -> void:
	scene = game_scene
	rng = RandomNumberGenerator.new()
	rng.seed = hash("junk")
	batch = SpriteBatch.create(world, "JunkBatch")
	for i in range(platforms.size()):
		clumps.append(_build(platforms[i], i))
	edge = Graphics2D.new()
	edge.only_seen = true
	world.add_child(edge)
	reset()


func _build(platform: GamePlatform, order: int) -> Dictionary:
	var length: float = float(platform.home["length"])
	var pieces: Array[Dictionary] = []
	var count: int = maxi(3, int(round(length / SPACING)))
	for i in range(count):
		var spec: Array = LARGE[(i + order * 3) % LARGE.size()]
		var x: float = ((float(i) + 0.5) / float(count) - 0.5) * (length - 14.0)
		var y: float = -15.0 - float(i % 2) * 4.0
		pieces.append(_add_piece(spec, x, y))
	for i in range(count + 1):
		var spec: Array = SMALL[(i + order * 2) % SMALL.size()]
		var x: float = ((float(i) + 0.5) / float(count + 1) - 0.5) * (length - 14.0)
		var y: float = -12.0 if (i % 2 == 1) else -28.0
		pieces.append(_add_piece(spec, x, y))
	return {"platform": platform, "pieces": pieces, "state": "whole", "time": 0.0, "shown": false}


func _add_piece(spec: Array, x: float, y: float) -> Dictionary:
	var quad: Dictionary = scene.assets.frame_quad(String(spec[0]), int(spec[1]), Vector2(0.5, 0.5))
	var sc: float = float(spec[2]) * SIZE
	var away: float = atan2(y - 4.0, x * 0.7) + rng.randf_range(-0.5, 0.5)
	return {
		"quad": quad,
		"size": Vector2(sc, sc),
		"x": x,
		"y": y,
		"lean": rng.randf_range(-0.3, 0.3),
		"away": away,
		"far": rng.randf_range(0.55, 1.15),
		"spin": rng.randf_range(-2.4, 2.4),
		"phase": rng.randf_range(0.0, 6.0),
	}


func reset() -> void:
	for clump in clumps:
		clump["state"] = "whole"
		clump["time"] = 0.0
		(clump["platform"] as GamePlatform).loose = false


func step(dt: float, landing: GamePlatform) -> void:
	for clump in clumps:
		var platform: GamePlatform = clump["platform"]
		var state: String = clump["state"]
		if platform.radius == INF or platform.collapsing > 0.0:
			continue
		clump["time"] = float(clump["time"]) + dt
		var t: float = float(clump["time"])
		if state == "whole" and landing == platform:
			_turn(clump, "cracking")
			scene.sound.play_tone("triangle", 0.14, 210.0, 130.0, 0.09)
		elif state == "cracking" and t >= platform.junk:
			_turn(clump, "scattered")
			scene.sound.cue(&"shatter")  # [merge]
		elif state == "scattered" and t >= GimmickTuning.JUNK_BACK:
			_turn(clump, "gathering")
		elif state == "gathering" and t >= GimmickTuning.JUNK_GATHER:
			_turn(clump, "whole")


func _turn(clump: Dictionary, new_state: String) -> void:
	clump["state"] = new_state
	clump["time"] = 0.0
	(clump["platform"] as GamePlatform).loose = new_state == "scattered" or new_state == "gathering"


func _spread(clump: Dictionary) -> Dictionary:
	var state: String = clump["state"]
	var time_v: float = float(clump["time"])
	var platform: GamePlatform = clump["platform"]
	if state == "cracking":
		var t: float = minf(1.0, time_v / platform.junk)
		return {"gap": LOOSEN * t * t, "turned": 0.12 * t * t, "shake": 0.6 + 2.0 * t, "alpha": 1.0}
	if state == "scattered":
		var t: float = 1.0 - exp(-2.2 * time_v)
		return {"gap": LOOSEN + BURST * t, "turned": 0.12 + t, "shake": 0.0, "alpha": lerpf(1.0, 0.4, t)}
	if state == "gathering":
		var t: float = Easing.cubic_in_out(minf(1.0, time_v / GimmickTuning.JUNK_GATHER))
		return {"gap": (LOOSEN + BURST) * (1.0 - t), "turned": 1.12 * (1.0 - t), "shake": 0.0, "alpha": lerpf(0.4, 1.0, t)}
	return {"gap": 0.0, "turned": 0.0, "shake": 0.0, "alpha": 1.0}


func draw_junk(clock: float, zoom: float) -> void:
	edge.clear()
	batch.begin()
	for clump in clumps:
		var platform: GamePlatform = clump["platform"]
		var angle: float = platform.angle
		var radius: float = platform.radius
		var shown: bool = radius != INF and scene.sees(angle, radius)
		clump["shown"] = shown
		if not shown or not batch.sees(Vector2(sin(angle), -cos(angle)) * radius, platform.length * 0.5 + BURST * 2.0):
			continue
		var sp: Dictionary = _spread(clump)
		var gap_v: float = float(sp["gap"])
		var turned: float = float(sp["turned"])
		var shake: float = float(sp["shake"])
		var tint: Color = Color(1.0, 1.0, 1.0, float(sp["alpha"]))
		for piece in clump["pieces"]:
			var out: float = gap_v * float(piece["far"])
			var away: float = float(piece["away"])
			var ph: float = float(piece["phase"])
			var side: float = float(piece["x"]) + cos(away) * out + shake * sin(clock * 47.0 + ph)
			var up: float = float(piece["y"]) + sin(away) * out + shake * cos(clock * 39.0 + ph * 2.0)
			var at: float = angle + side / radius
			var pos: Vector2 = Vector2(sin(at) * (radius + up), -cos(at) * (radius + up))
			var rot: float = at + float(piece["lean"]) + float(piece["spin"]) * turned
			batch.add(piece["quad"], Transform2D(rot, piece["size"], 0.0, pos), tint)
		if platform.collapsing == 0.0 and not platform.loose:
			_draw_edge(clump, clock, zoom)
	batch.commit()


func _draw_edge(clump: Dictionary, clock: float, zoom: float) -> void:
	var platform: GamePlatform = clump["platform"]
	var state: String = clump["state"]
	var time_v: float = float(clump["time"])
	var left: float = 1.0 - time_v / platform.junk if state == "cracking" else 1.0
	var alarm: bool = state == "cracking" and left < 0.55
	var bits: int = maxi(3, int(round(platform.length / 22.0)))
	var bit: float = platform.length / float(bits) / platform.radius
	var alpha: float = 0.6 + 0.4 * sin(clock * 26.0) if alarm else 0.95
	var color: int = ALARM if alarm else EDGE
	var r1: float = platform.radius + 1.0
	for i in range(bits):
		var middle: float = platform.start + (float(i) + 0.5) * bit - PI * 0.5
		var half: float = bit * 0.42 * maxf(0.15, left)
		var x0: float = cos(middle - half) * r1
		var y0: float = sin(middle - half) * r1
		var x1: float = cos(middle + half) * r1
		var y1: float = sin(middle + half) * r1
		edge.line_style(10.0, color, 0.2 * alpha).line_between(x0, y0, x1, y1)
		edge.line_style(maxf(4.0, 2.5 / zoom), color, alpha).line_between(x0, y0, x1, y1)
