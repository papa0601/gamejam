class_name Lab
extends RefCounted

const COLOR: int = 0xffc46b
const ROOM: float = 150.0
const RECORD_X: float = 70.0
const RECORD_UP: float = 46.0
const NEEDED: int = 3
const OPENED_CAP: Dictionary = {"name": "숨은 신호", "line": "위쪽에 지도에 없는 길이 나타났습니다", "color": 0xffc46b}
const FOUND_CAP: Dictionary = {"name": "관측 기록 원본", "line": "내가 올린 경고의 원본. 이 서명이면 L3 관리자 전용선으로 되돌아가 멈출 수 있다", "color": 0xffc46b}

var scene: Node
var floor_p: GamePlatform
var door: GamePlatform
var hosts: Array[GamePlatform] = []
var room: Graphics2D
var glow: Sprite2D
var light: Graphics2D
var lamps: Array[Dictionary] = []

var found: bool = false
var opened: bool = false


func _init(game_scene: Node, world: Node2D, rings: Rings) -> void:
	scene = game_scene
	floor_p = rings.find_platform("lab")
	door = rings.find_platform("sideA")
	hosts = [rings.find_platform("blockM"), rings.find_platform("blockN")]

	room = Graphics2D.new()
	glow = scene.assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
	glow.modulate = Easing.hex_color(COLOR)
	light = Graphics2D.new()
	world.add_child(room)
	world.add_child(glow)
	world.add_child(light)

	for nm in ["sideA", "sideB"]:
		var img: Sprite2D = scene.assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
		img.modulate = Easing.hex_color(COLOR)
		world.add_child(img)
		lamps.append({"platform": rings.find_platform(nm), "image": img})

	_draw_room()
	begin()


func begin() -> void:
	found = false
	opened = false


func at(x: float, up: float) -> Vector2:
	var angle: float = float(floor_p.home["angle"])
	var radius: float = float(floor_p.home["radius"])
	var turn: float = angle + x / radius
	return Vector2(sin(turn) * (radius + up), -cos(turn) * (radius + up))


var here: bool:
	get:
		return floor_p.radius != INF and floor_p.collapsing == 0.0

var joined: int:
	get:
		var best: int = 0
		for chip in scene.chips.get_afloat():
			best = maxi(best, chip.mass)
		return best


func step(player: Player) -> void:
	if not opened and joined >= NEEDED:
		opened = true
		scene.opening.reveal()
		scene.captions.show_caption(OPENED_CAP)
		scene.sound.play_tone("sine", 0.7, 330.0, 660.0, 0.1)
	if found or not here or not player.alive:
		return
	var angle: float = float(floor_p.home["angle"])
	var radius: float = float(floor_p.home["radius"])
	var around: float = Easing.wrap_angle(angle + RECORD_X / radius - player.angle_around) * radius
	if sqrt(around * around + pow(radius + RECORD_UP - player.center_radius, 2.0)) > GimmickTuning.CELL_REACH:
		return
	found = true
	scene.captions.show_caption(FOUND_CAP)
	var pitches: Array[float] = [392.0, 523.0, 784.0]
	for i in range(pitches.size()):
		var pitch: float = pitches[i]
		scene.delay_call(float(i) * 0.13, func() -> void:
			scene.sound.play_tone("triangle", 0.5, pitch, pitch, 0.09)
		)


func _line(up: float, from_x: float, to_x: float) -> Array:
	var pts: Array = []
	for i in range(13):
		pts.append(at(lerpf(from_x, to_x, float(i) / 12.0), up))
	return pts


func _panel(x: float, up: float, width: float, height: float) -> Array:
	var top_pts: Array = _line(up + height, x, x + width)
	top_pts.reverse()
	var pts: Array = _line(up, x, x + width)
	pts.append_array(top_pts)
	return pts


func _draw_room() -> void:
	var half: float = floor_p.length * 0.5 - 18.0
	room.fill_style(0x0d1424, 0.94).fill_points(_panel(-half, 0.0, half * 2.0, ROOM))
	room.fill_style(0x18233a, 1.0).fill_points(_panel(-half, 0.0, half * 2.0, 26.0))
	for i in range(4):
		var x: float = -half + 20.0 + (float(i) * (half * 2.0 - 20.0)) / 4.0
		var width: float = (half * 2.0 - 100.0) / 4.0
		var win_pts: Array = _panel(x, 62.0, width, 62.0)
		room.fill_style(0x060a14, 1.0).fill_points(win_pts)
		room.line_style(3.0, 0x4a5a78, 1.0).stroke_points(win_pts, true)
		room.line_style(2.0, 0x2c3a56, 1.0).stroke_points([at(x + width * 0.3, 62.0), at(x + width * 0.55, 98.0), at(x + width * 0.4, 124.0)])
	room.line_style(7.0, 0xb9a79a, 1.0).stroke_points(_line(ROOM, -half - 8.0, half + 8.0))
	room.line_style(3.0, 0x5d6a85, 1.0).stroke_points(_line(ROOM + 7.0, -half + 30.0, half - 60.0))
	for x in [-half, half]:
		var foot: Vector2 = at(x, 78.0)
		var top_v: Vector2 = at(x, ROOM)
		room.line_style(7.0, 0xb9a79a, 1.0).line_between(foot.x, foot.y, top_v.x, top_v.y)
	room.fill_style(0x33415e, 1.0).fill_points(_panel(RECORD_X - 15.0, 0.0, 30.0, 24.0))
	room.fill_style(0x8a94ab, 1.0).fill_points(_panel(RECORD_X - 19.0, 22.0, 38.0, 5.0))


func _draw_lamps(time_v: float) -> void:
	for lamp in lamps:
		var platform: GamePlatform = lamp["platform"]
		var image: Sprite2D = lamp["image"]
		image.visible = platform.radius != INF and platform.collapsing == 0.0
		if not image.visible:
			continue
		var size: float = 90.0 + 25.0 * sin(time_v * 3.0)
		var x: float = sin(platform.angle) * (platform.radius + 10.0)
		var y: float = -cos(platform.angle) * (platform.radius + 10.0)
		image.position = Vector2(x, y)
		scene.assets.set_glow_size(image, size, size)
		image.modulate.a = 0.75
		light.fill_style(COLOR, 1.0).fill_circle(x, y, 4.0)


func _draw_ghost(time_v: float, zoom: float) -> void:
	if opened or not hosts.has(scene.opening.checkpoint):
		return
	var j: int = joined
	var angle: float = float(door.home["angle"])
	var radius: float = float(door.home["radius"])
	var length: float = float(door.home["length"])
	var alpha: float = 0.3 + 0.2 * sin(time_v * 2.5)
	light.line_style(2.0 / zoom, COLOR, alpha)
	var x: float = -length * 0.5
	while x < length * 0.5:
		var a0: float = angle + x / radius
		var a1: float = angle + (x + 8.0) / radius
		light.line_between(sin(a0) * radius, -cos(a0) * radius, sin(a1) * radius, -cos(a1) * radius)
		x += 14.0
	for i in range(NEEDED):
		var ai: float = angle + (float(i - 1) * 20.0) / radius
		var cx: float = sin(ai) * (radius + 18.0)
		var cy: float = -cos(ai) * (radius + 18.0)
		light.line_style(2.0 / zoom, COLOR, 0.8).stroke_circle(cx, cy, 6.0)
		if i < j:
			light.fill_style(COLOR, 1.0).fill_circle(cx, cy, 4.0)


func draw_lab(time_v: float, zoom: float) -> void:
	var h: bool = here
	room.visible = h
	light.clear()
	_draw_lamps(time_v)
	_draw_ghost(time_v, zoom)
	glow.visible = h
	if not h:
		return
	var beat: float = 0.5 + 0.5 * sin(time_v * 2.6)
	var spot: Vector2 = at(RECORD_X, RECORD_UP + 4.0 * beat)
	var size: float = 120.0 if found else 190.0 + 40.0 * beat
	glow.position = spot
	scene.assets.set_glow_size(glow, size, size)
	glow.modulate.a = 0.2 if found else 0.75
	if found:
		return
	var ang: float = float(floor_p.home["angle"]) + RECORD_X / float(floor_p.home["radius"])
	light.fill_style(0x1a1208, 1.0).fill_points(_box(spot, ang, 15.0, 12.0))
	light.fill_style(COLOR, 1.0).fill_points(_box(spot, ang, 12.0, 9.0))
	light.fill_style(0xfff3d8, 1.0).fill_points(_box(spot, ang, 8.0, 2.0))
	light.line_style(2.0 / zoom, COLOR, 0.8 * (1.0 - beat)).stroke_circle(spot.x, spot.y, 22.0 + 26.0 * beat)


func _box(spot: Vector2, ang: float, w: float, h: float) -> Array:
	var ca: float = cos(ang)
	var sa: float = sin(ang)
	return [
		Vector2(spot.x + ca * (-w) + sa * (-h), spot.y + sa * (-w) - ca * (-h)),
		Vector2(spot.x + ca * w + sa * (-h), spot.y + sa * w - ca * (-h)),
		Vector2(spot.x + ca * w + sa * h, spot.y + sa * w - ca * h),
		Vector2(spot.x + ca * (-w) + sa * h, spot.y + sa * (-w) - ca * h),
	]
