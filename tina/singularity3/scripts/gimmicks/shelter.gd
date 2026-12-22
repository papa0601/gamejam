class_name Shelters
extends RefCounted

const ELBOW: float = 10.0
const SLACK: float = 0.5
const GUIDE_RANGE: float = 420.0
const CREAK_EVERY: float = 0.22

const OPEN_COLOR: int = 0x82f6f4
const SHUT_COLOR: int = 0xff7a66
const PRESS_COLOR: int = 0xa98bff
const SINK_COLOR: int = 0xff3b2e
const TUNNEL_WIDTH: float = 200.0
const TUNNEL_HEIGHT: float = 62.0
const TUNNEL_SLICE: float = 20.0

var prompt: KeyPrompt
var all: Array[ShelterItem] = []


func _init(game_scene: Node, parent_node: Node, rings: Rings) -> void:
	prompt = KeyPrompt.new(game_scene.assets, parent_node, "S")
	for platform in rings.platforms:
		if platform.shelter != null:
			var roof: GamePlatform = rings.find_platform("%sRoof" % platform.name)
			all.append(ShelterItem.new(game_scene, parent_node, platform, roof))


func reset() -> void:
	for s in all:
		s.reset()


func sink(dt: float, player: Player) -> void:
	for s in all:
		s.sink(dt, player)


func before(player: Player) -> void:
	for s in all:
		s.from_offset = s.offset(player)
	if player.locked:
		return
	var inside_any: bool = false
	for s in all:
		if s.inside:
			inside_any = true
			break
	player.crouching = inside_any or (player.grounded and player.is_crouch_key_down())
	if inside_any:
		player.jump_buffer = 0.0


func after(dt: float, player: Player, hole_size: float) -> Variant:
	var snap: Variant = null
	for s in all:
		var res: Variant = s.after(dt, player, hole_size)
		if res != null:
			snap = res
	return snap


func draw_shelters(dt: float, player: Player, zoom: float, project: Callable) -> void:
	for s in all:
		s.draw_shelter(player, zoom, project)
	var asks: bool = false
	for s in all:
		if s.standing(player) and not s.inside and s.offset(player) < GimmickTuning.SHELTER_TUBE[0]:
			asks = true
			break
	prompt.draw_prompt(dt, project.call(player.angle_around, player.radius + 92.0) if (asks and not player.crouching) else null, OPEN_COLOR)


class ShelterItem extends RefCounted:
	var scene: Node
	var floor_p: GamePlatform
	var roof_p: GamePlatform
	var glow: Graphics2D
	var tunnel: Array[Dictionary] = []
	var tunnel_batch: SpriteBatch
	var art: Graphics2D

	var press: float = 0.0
	var inside: bool = false
	var creak: float = 0.0
	var from_offset: float = 0.0

	func _init(game_scene: Node, parent_node: Node, floor_plat: GamePlatform, roof_plat: GamePlatform) -> void:
		scene = game_scene
		floor_p = floor_plat
		roof_p = roof_plat
		glow = Graphics2D.new()
		parent_node.add_child(glow)
		var count: int = int(TUNNEL_WIDTH / TUNNEL_SLICE)
		tunnel_batch = SpriteBatch.create(parent_node, "ShelterTunnel_%s" % floor_p.name)
		for i in range(count):
			var quad: Dictionary = {
				"tex": scene.assets.textures["shelter-tunnel"],
				"src": Rect2(float(i) * TUNNEL_SLICE, 0.0, TUNNEL_SLICE, TUNNEL_HEIGHT),
				"dst": Rect2(-TUNNEL_SLICE * 0.5, -TUNNEL_HEIGHT, TUNNEL_SLICE, TUNNEL_HEIGHT),
			}
			tunnel.append({"quad": quad, "x": (float(i) + 0.5) * TUNNEL_SLICE - TUNNEL_WIDTH * 0.5})
		art = Graphics2D.new()
		parent_node.add_child(art)
		reset()

	func reset() -> void:
		press = 0.0
		inside = false
		creak = 0.0

	func offset(player: Player) -> float:
		return Easing.wrap_angle(player.angle_around - floor_p.end) * floor_p.radius

	func is_inside(player: Player) -> bool:
		var at_x: float = offset(player)
		return standing(player) and at_x > GimmickTuning.SHELTER_TUBE[0] - ELBOW + SLACK and at_x < GimmickTuning.SHELTER_TUBE[1] + ELBOW - SLACK

	func standing(player: Player) -> bool:
		return player.grounded and player.standing_on == floor_p

	func sink(dt: float, player: Player) -> void:
		if floor_p.radius == INF or floor_p.collapsing > 0.0:
			return
		var down: float = float(floor_p.shelter["sink"]) * dt if standing(player) else 0.0
		for p in [floor_p, roof_p]:
			if p == null:
				continue
			p.radius_before = p.radius
			p.radius -= down
			p.moved_radius = -down

	func after(dt: float, player: Player, hole_size: float) -> Variant:
		if floor_p.radius == INF:
			return null
		_block(player)
		var was_inside: bool = inside
		inside = is_inside(player)
		if inside:
			press = minf(1.0, press + dt / GimmickTuning.PRESS_TIME)
			creak -= dt
			if creak <= 0.0:
				creak = CREAK_EVERY
				scene.sound.play_tone("sawtooth", 0.12, 70.0 + 160.0 * press, 50.0 + 120.0 * press, 0.05)
			return null
		if not was_inside:
			return null
		var power_v: float = press
		var apex: float = floor_p.radius + lerpf(GimmickTuning.SNAP_REACH[0], GimmickTuning.SNAP_REACH[1], power_v)
		press = 0.0
		player.crouching = false
		player.launch(Gravity.speed_to_reach(hole_size, player.radius, apex))
		return {"power": power_v, "apex": apex}

	func _block(player: Player) -> void:
		if player.crouching and player.grounded:
			return
		var height_v: float = player.radius - floor_p.radius
		if player.fall_speed < 0.0 or height_v < -2.0 or height_v > GimmickTuning.SHELTER_ROOF - 4.0:
			return
		var left: float = GimmickTuning.SHELTER_TUBE[0] - ELBOW
		var right: float = GimmickTuning.SHELTER_TUBE[1] + ELBOW
		var at_x: float = offset(player)
		if at_x <= left or at_x >= right:
			return
		var wall: Variant = left if from_offset < left + SLACK else (right if from_offset > right - SLACK else null)
		if wall == null:
			return
		player.angle_around = floor_p.end + float(wall) / floor_p.radius
		player.speed_around = 0.0

	func draw_shelter(player: Player, zoom: float, project: Callable) -> void:
		art.clear()
		glow.clear()
		var shown: bool = floor_p.radius != INF and floor_p.collapsing == 0.0
		tunnel_batch.begin()
		if not shown:
			tunnel_batch.commit()
			return

		var now: float = scene.wall_time
		var left: float = GimmickTuning.SHELTER_TUBE[0]
		var right: float = GimmickTuning.SHELTER_TUBE[1]
		var point_cb: Callable = func(x: float, h: float) -> Dictionary:
			return project.call(floor_p.end + x / floor_p.radius, floor_p.radius + h)
		var line_cb: Callable = func(h: float, from_x: float = left, to_x: float = right) -> Array:
			var arr: Array = []
			for i in range(9):
				arr.append(point_cb.call(lerpf(from_x, to_x, float(i) / 8.0), h))
			return arr
		var fits: bool = player.crouching
		var color: int = OPEN_COLOR if fits else SHUT_COLOR
		var pulse: float = 0.5 + 0.5 * sin(now * 5.0)

		var top_line: Array = line_cb.call(GimmickTuning.SHELTER_ROOM)
		top_line.reverse()
		var frame_pts: Array = line_cb.call(0.0)
		frame_pts.append_array(top_line)
		glow.line_style(22.0 * zoom, OPEN_COLOR, 0.08 + 0.12 * pulse).stroke_points(frame_pts, true)

		for seg in tunnel:
			var spot: Dictionary = point_cb.call((left + right) * 0.5 + float(seg["x"]), 0.0)
			tunnel_batch.add(seg["quad"], Transform2D(float(spot["lean"]), Vector2(zoom * 1.03, zoom), 0.0, Vector2(float(spot["x"]), float(spot["y"]))))
		tunnel_batch.commit()

		var g_press: float = press * (0.75 + 0.25 * sin(now * 20.0))
		if g_press > 0.0:
			for i in range(4):
				var h: float = GimmickTuning.SHELTER_ROOM * (1.0 - float(i + 1) * 0.2 * press)
				art.line_style(2.0 * zoom, PRESS_COLOR, g_press * (1.0 - float(i) * 0.2)).stroke_points(line_cb.call(h))

		for pair in [[left, -1.0], [right, 1.0]]:
			var x: float = float(pair[0])
			var way: float = float(pair[1])
			var low: Dictionary = point_cb.call(x, 0.0)
			var high: Dictionary = point_cb.call(x, GimmickTuning.SHELTER_ROOM)
			art.line_style(5.0 * zoom, color, 0.9).line_between(float(low["x"]), float(low["y"]), float(high["x"]), float(high["y"]))
			var edge_p: Dictionary = point_cb.call(x + way * 14.0, GimmickTuning.SHELTER_ROOM)
			art.line_between(float(high["x"]), float(high["y"]), float(edge_p["x"]), float(edge_p["y"]))

		var at_x: float = offset(player)
		if at_x > left - GUIDE_RANGE and at_x < left and not inside:
			_draw_guide(point_cb, now, color, zoom)
		if standing(player) and float(floor_p.shelter["sink"]) > 0.0:
			_draw_sinking(point_cb, line_cb, now, zoom)

	func _draw_guide(point_cb: Callable, now: float, color: int, zoom: float) -> void:
		var left: float = GimmickTuning.SHELTER_TUBE[0]
		for i in range(5):
			var p0: Dictionary = point_cb.call(left - 14.0 - float(i) * 16.0, GimmickTuning.SHELTER_ROOM)
			var p1: Dictionary = point_cb.call(left - 23.0 - float(i) * 16.0, GimmickTuning.SHELTER_ROOM)
			art.line_style(3.0 * zoom, color, 0.8 - float(i) * 0.14).line_between(float(p0["x"]), float(p0["y"]), float(p1["x"]), float(p1["y"]))
		var run: float = fposmod(now * 1.4, 1.0)
		for i in range(3):
			var x: float = left + 18.0 + 26.0 * (float(i) + run)
			var tip: Dictionary = point_cb.call(x + 10.0, 20.0)
			var a: float = run if i == 0 else (1.0 - run if i == 2 else 1.0)
			art.line_style(4.0 * zoom, OPEN_COLOR, 0.9 * a)
			for h in [10.0, 30.0]:
				var foot: Dictionary = point_cb.call(x, h)
				art.line_between(float(foot["x"]), float(foot["y"]), float(tip["x"]), float(tip["y"]))

	func _draw_sinking(point_cb: Callable, line_cb: Callable, now: float, zoom: float) -> void:
		var width: float = floor_p.length
		art.line_style(4.0 * zoom, SINK_COLOR, 0.35 + 0.5 * pow(sin(now * 9.0), 2.0)).stroke_points(line_cb.call(-14.0, -width, 0.0))
		var run: float = fposmod(now * 1.2, 1.0)
		for share in [0.2, 0.5, 0.8]:
			var x: float = -width * share
			var tip: Dictionary = point_cb.call(x, -44.0 - 26.0 * run)
			art.line_style(4.0 * zoom, SINK_COLOR, 1.0 - run)
			for side in [-12.0, 12.0]:
				var foot: Dictionary = point_cb.call(x + side, -32.0 - 26.0 * run)
				art.line_between(float(foot["x"]), float(foot["y"]), float(tip["x"]), float(tip["y"]))
