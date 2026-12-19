class_name Chips
extends RefCounted

const COLOR: int = 0x8ff3c8
const FLASH_TIME: float = 0.7
const SEEN: float = 1.2

var scene: Node
var lines: Graphics2D
var chips: Array[GamePlatform] = []
var flashes: Array[Dictionary] = []


func _init(game_scene: Node, parent_node: Node, platforms: Array[GamePlatform]) -> void:
	scene = game_scene
	lines = Graphics2D.new()
	parent_node.add_child(lines)
	for p in platforms:
		if p.weight == "light":
			chips.append(p)
	reset()


func reset() -> void:
	flashes.clear()


func get_afloat() -> Array[GamePlatform]:
	var out: Array[GamePlatform] = []
	for chip in chips:
		if chip.radius != INF and chip.collapsing == 0.0:
			out.append(chip)
	return out


func gap(a: GamePlatform, b: GamePlatform) -> Dictionary:
	var along: float = absf(Easing.wrap_angle(a.angle - b.angle)) * ((a.radius + b.radius) * 0.5) - (a.length + b.length) * 0.5
	return {"along": along, "up": absf(a.radius - b.radius)}


func step(dt: float, player: Player, gun: GravityGun) -> void:
	var kept_flashes: Array[Dictionary] = []
	for f in flashes:
		f["left"] = float(f["left"]) - dt
		if float(f["left"]) > 0.0:
			kept_flashes.append(f)
	flashes = kept_flashes

	var afloat: Array[GamePlatform] = get_afloat()
	for a in afloat:
		if not a.touched:
			continue
		for b in afloat:
			if a == b or a.radius == INF or b.radius == INF:
				continue
			var g: Dictionary = gap(a, b)
			if float(g["along"]) < GimmickTuning.MERGE_GAP and float(g["up"]) < GimmickTuning.MERGE_RISE:
				_merge(a, b, player, gun)


func _merge(a: GamePlatform, b: GamePlatform, player: Player, gun: GravityGun) -> void:
	var floor_p: GamePlatform = player.standing_on if player.grounded else null
	var kept: GamePlatform = a
	if a == floor_p or b == floor_p:
		kept = floor_p
	elif a == gun.target or b == gun.target:
		kept = gun.target
	var gone: GamePlatform = b if kept == a else a
	if gun.target == gone:
		gun.release(player, true)
	var share: float = gone.length / (kept.length + gone.length)
	kept.angle += Easing.wrap_angle(gone.angle - kept.angle) * share
	if kept != floor_p:
		kept.radius += (gone.radius - kept.radius) * share
	kept.radius_before = kept.radius
	kept.length += gone.length
	kept.mass += gone.mass
	kept.speed_around *= 1.0 - share
	kept.speed_out *= 1.0 - share
	gone.vanish()
	flashes.append({"platform": kept, "left": FLASH_TIME})
	scene.sound.play_tone("square", 0.12, 180.0, 90.0, 0.07)
	scene.sound.play_tone("triangle", 0.35, 440.0, 880.0, 0.1)


func draw_chips(player: Player, zoom: float, project: Callable, gun: GravityGun) -> void:
	lines.clear()
	var near: Array[GamePlatform] = []
	for chip in get_afloat():
		if absf(Easing.wrap_angle(chip.angle - player.angle_around)) < SEEN and scene.sees(chip.angle, chip.radius):
			near.append(chip)
	if not gun.owned:
		return
	for chip in near:
		_outline(chip, zoom, project, 0.55, 5.0)
	for f in flashes:
		var t: float = float(f["left"]) / FLASH_TIME
		_outline(f["platform"], zoom, project, t, 5.0 + 30.0 * (1.0 - t), 4.0)
	var aimed_target: GamePlatform = gun.target if gun.target != null else gun.hovered
	var aimed: GamePlatform = aimed_target if near.has(aimed_target) else null
	if aimed == null:
		return
	for other in near:
		if other == aimed or float(gap(aimed, other)["along"]) > GimmickTuning.MERGE_HINT:
			continue
		var side: float = signf(Easing.wrap_angle(other.angle - aimed.angle))
		var from_p: Dictionary = project.call(aimed.angle + (side * aimed.length) * 0.5 / aimed.radius, aimed.radius - 5.0)
		var to_p: Dictionary = project.call(other.angle - (side * other.length) * 0.5 / other.radius, other.radius - 5.0)
		lines.fill_style(COLOR, 0.8)
		for i in range(11):
			var t: float = float(i) / 10.0
			lines.fill_circle(lerpf(float(from_p["x"]), float(to_p["x"]), t), lerpf(float(from_p["y"]), float(to_p["y"]), t), 2.2)


func _outline(chip: GamePlatform, zoom: float, project: Callable, alpha: float, out: float, width: float = 2.0) -> void:
	var s_a: float = chip.start
	var e_a: float = chip.end
	var r: float = chip.radius
	var dashes: int = maxi(1, int(round(chip.length / 14.0)))
	lines.line_style(width * zoom + 0.5, COLOR, alpha)
	for up in [out, -16.0 - out]:
		for i in range(dashes):
			var t0: float = float(i) / float(dashes)
			var t1: float = (float(i) + 0.55) / float(dashes)
			var a: Dictionary = project.call(s_a - out / r + (e_a - s_a + (2.0 * out) / r) * t0, r + up)
			var b: Dictionary = project.call(s_a - out / r + (e_a - s_a + (2.0 * out) / r) * t1, r + up)
			lines.line_between(float(a["x"]), float(a["y"]), float(b["x"]), float(b["y"]))
	for i in range(chip.mass):
		var p: Dictionary = project.call(chip.angle + ((float(i) - float(chip.mass - 1) * 0.5) * 13.0) / r, r - 30.0)
		lines.fill_style(COLOR, alpha + 0.3).fill_circle(float(p["x"]), float(p["y"]), 3.4 * zoom + 1.0)
