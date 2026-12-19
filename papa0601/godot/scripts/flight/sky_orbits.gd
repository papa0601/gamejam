class_name SkyOrbits
extends RefCounted
## 비행 구간의 공전 고리. 발판은 블랙홀을 돌다가 하늘 끝을 넘으면 반대쪽 끝에서 다시 들어온다.

const LINE: int = 0x8fa3d0
const TRAIL: int = 0xa9d4ff
const TRAIL_LONG: float = 300.0
const NEAR: float = 1900.0
## 주인공에게 이만큼 가까우면 보이는 앞에서 사라지지 않게 넘기기를 미룬다
const IN_SIGHT: float = 2300.0

var scene: Node
var lines: Graphics2D
var riders: Array[GamePlatform] = []


func _init(game_scene: Node, world: Node2D, platforms: Array[GamePlatform]) -> void:
	scene = game_scene
	lines = Graphics2D.new()
	world.add_child(lines)
	for platform in platforms:
		if platform.turn_rate != 0.0:
			riders.append(platform)


func step(player: Player) -> void:
	for platform in riders:
		if platform.radius == INF:
			continue
		var lane: Dictionary = Flight.lanes[platform.lane]
		var off: float = platform.angle - float(lane["from"])
		var wide: float = float(lane["wide"])
		if off >= 0.0 and off <= wide:
			continue
		if absf(Easing.wrap_angle(platform.angle - player.angle_around)) * platform.radius < IN_SIGHT and absf(platform.radius - player.radius) < IN_SIGHT:
			continue
		platform.angle = float(lane["from"]) + fposmod(off, wide)


func draw_orbits(on: bool) -> void:
	lines.clear()
	if not on:
		return
	var mine: float = float(scene.view["radius"])
	var middle: float = float(scene.view["angle"])
	for lane in Flight.lanes:
		var r: float = float(lane["radius"])
		var far: float = absf(r - mine) / NEAR
		if far >= 1.0:
			continue
		lines.line_style(3.0, LINE, 0.2 * (1.0 - far))
		_arc(r - 8.0, middle - 2300.0 / r, middle + 2300.0 / r, 24)
	for platform in riders:
		if platform.radius == INF or platform.collapsing > 0.0 or not scene.sees(platform.angle, platform.radius):
			continue
		var r: float = platform.radius - 8.0
		var back: float = -signf(platform.turn_rate)
		var tail: float = platform.angle + back * platform.length * 0.5 / r
		for i in range(3):
			var part: float = back * TRAIL_LONG / 3.0 / r
			lines.line_style(5.0 - float(i), TRAIL, 0.42 - 0.13 * float(i))
			_arc(r, tail + part * float(i), tail + part * float(i + 1), 2)


func _arc(r: float, from_a: float, to_a: float, count: int) -> void:
	var before: Vector2 = Vector2(sin(from_a), -cos(from_a)) * r
	for i in range(1, count + 1):
		var a: float = lerpf(from_a, to_a, float(i) / float(count))
		var now: Vector2 = Vector2(sin(a), -cos(a)) * r
		lines.line_between(before.x, before.y, now.x, now.y)
		before = now
