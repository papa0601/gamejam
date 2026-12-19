class_name Sling
extends RefCounted

# =====================================================================
#  중력 투석기(스윙 점프)
#  블랙홀 쪽으로 곤두박질쳐 지평선 바로 위를 스치고, 그 기세로 링 반대편까지 날아간다.
#  각도는 시작과 끝에서 느리고 최저점에서 빠르다(케플러 궤도처럼).
#  최저점 근처에서 시간이 느려지고, 금색 고리 안에서 Space를 누르면 착지대로 간다.
#  놓치면 궤도가 처져 낮은 비상 발판으로 떨어지고, 그 발판마저 삼켜졌으면 블랙홀로 떨어진다.
# =====================================================================

const DURATION: float = 4.4
const PERI_GAP: float = 95.0
const WINDOW: Array[float] = [0.43, 0.6]
const SLOWEST: float = 0.28
const SAG_FROM: float = 0.6
const SAG_TO: float = 0.82
const RELEASE_AT: float = 0.66
const GOLD: int = 0xffd36b
const RED: int = 0xff5a4a
const TRAIL: int = 0xffcf7a

var scene: Node
var lines: Graphics2D
var ring: Graphics2D

var active: bool = false
var u: float = 0.0
var from_angle: float = 0.0
var from_radius: float = 0.0
var target: GamePlatform = null
var fallback: GamePlatform = null
var verdict: Variant = null      # null: 아직, true: 성공, false: 놓침
var released: bool = false
var flash: float = 0.0
var trail: Array[Vector2] = []
var last_radius: float = 0.0


func _init(game_scene: Node, world: Node2D, ui_parent: Node) -> void:
	scene = game_scene
	lines = Graphics2D.new()
	lines.only_seen = true
	world.add_child(lines)
	ring = Graphics2D.new()
	ring.z_index = 700
	ui_parent.add_child(ring)


func reset() -> void:
	active = false
	u = 0.0
	verdict = null
	released = false
	flash = 0.0
	trail.clear()
	lines.clear()
	ring.clear()


func start(pad: GamePlatform, x: float, target_p: GamePlatform, fallback_p: GamePlatform, player: Player) -> void:
	active = true
	u = 0.0
	verdict = null
	released = false
	flash = 0.0
	trail.clear()
	from_angle = pad.angle + x / pad.radius
	from_radius = pad.radius
	target = target_p
	fallback = fallback_p
	last_radius = from_radius
	player.locked = true
	player.grounded = false
	player.standing_on = null
	player.speed_around = 0.0
	player.fall_speed = 0.0
	scene.sound.play_tone("sawtooth", 1.6, 90.0, 520.0, 0.07)
	scene.sound.play_tone("sine", 2.4, 520.0, 80.0, 0.05)
	scene.shake_camera(0.6, 0.004)


# 지금 얼마나 느려지는지(월드 전체의 시간 배율)
var time_scale: float:
	get:
		if not active or released:
			return 1.0
		var bell: float = 1.0 - clampf(absf(u - 0.5) / 0.12, 0.0, 1.0)
		bell = bell * bell * (3.0 - 2.0 * bell)
		return lerpf(1.0, SLOWEST, bell) if verdict == null else 1.0

var in_window: bool:
	get:
		return active and not released and u >= WINDOW[0] and u <= WINDOW[1]


func on_space() -> void:
	if not active or released or verdict != null:
		return
	if in_window:
		verdict = true
		flash = 1.0
		scene.sound.play_pop(0.9)
		scene.shake_camera(0.35, 0.006)
		scene.play_impact_zoom(0.08, 1.06)
		scene.captions.show_caption({"name": "완벽한 스윙", "line": "궤도가 맞았습니다. 착지대로 날아갑니다", "color": GOLD})
	elif u < WINDOW[0]:
		scene.sound.play_tone("square", 0.08, 220.0, 160.0, 0.04)


func _ease_angle(t: float) -> float:
	return t - 0.85 * sin(TAU * t) / TAU


func _end_spot() -> Dictionary:
	var main: Dictionary = {"angle": target.angle, "radius": target.radius + 2.0}
	if verdict != false:
		return main
	var k: float = clampf((u - SAG_FROM) / (SAG_TO - SAG_FROM), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var low: Dictionary
	if fallback != null and fallback.radius != INF and fallback.collapsing == 0.0:
		low = {"angle": fallback.angle, "radius": fallback.radius + 2.0}
	else:
		low = {"angle": target.angle - 0.06, "radius": scene.hole.size + 40.0}
	return {
		"angle": lerpf(float(main["angle"]), float(main["angle"]) + Easing.wrap_angle(float(low["angle"]) - float(main["angle"])), k),
		"radius": lerpf(float(main["radius"]), float(low["radius"]), k),
	}


func position_at(t: float) -> Dictionary:
	var end: Dictionary = _end_spot()
	var sweep: float = fposmod(float(end["angle"]) - from_angle, TAU)
	var base: float = lerpf(from_radius, float(end["radius"]), t * t * (3.0 - 2.0 * t))
	var lowest: float = float(scene.hole.size) + PERI_GAP
	var dip: float = pow(sin(PI * t), 1.5) * maxf(0.0, lerpf(from_radius, float(end["radius"]), 0.5) - lowest)
	return {"angle": from_angle + sweep * _ease_angle(t), "radius": base - dip}


# true를 돌려주면 주인공을 직접 옮긴 것(물리 이동을 건너뛴다)
func step(dt: float, player: Player) -> bool:
	flash = maxf(0.0, flash - dt * 2.0)
	if not active:
		return false
	if not player.alive:
		reset()
		return false
	if verdict == null and u > WINDOW[1]:
		verdict = false
		scene.sound.play_tone("sawtooth", 0.5, 300.0, 70.0, 0.08)
		var safe: bool = fallback != null and fallback.radius != INF and fallback.collapsing == 0.0
		scene.captions.show_caption({
			"name": "궤도 이탈",
			"line": "비상 발판으로 떨어집니다" if safe else "받아 줄 발판이 삼켜졌습니다!",
			"color": RED,
		})
	u = minf(1.0, u + dt / DURATION)
	var pos: Dictionary = position_at(u)
	var r: float = float(pos["radius"])
	player.angle_around = float(pos["angle"])
	player.radius = r
	player.peak = r
	player.fall_speed = (last_radius - r) / maxf(dt, 0.0001)
	player.grounded = false
	player.locked = true
	player.tilt = sin(u * PI) * 0.6 * (1.0 if verdict != false else -1.0)
	last_radius = r
	trail.append(Vector2(sin(player.angle_around) * (r + 16.0), -cos(player.angle_around) * (r + 16.0)))
	if trail.size() > 46:
		trail.pop_front()

	var no_floor: bool = verdict == false and (fallback == null or fallback.radius == INF or fallback.collapsing > 0.0)
	if no_floor and u >= RELEASE_AT:
		_let_go(player, 260.0)
		return false
	if u >= 1.0:
		_let_go(player, 60.0)
		player.radius += 6.0
		return false
	return true


func _let_go(player: Player, fall: float) -> void:
	released = true
	active = false
	player.locked = false
	player.tilt = 0.0
	player.fall_speed = fall
	player.flung = true
	player.launched = false
	player.speed_around = 0.0
	player.peak = player.radius
	scene.sound.play_land(0.8)
	ring.clear()


var danger: float:
	get:
		if not active:
			return 0.0
		var lowest: float = float(scene.hole.size) + PERI_GAP
		return clampf(1.0 - (last_radius - lowest) / 220.0, 0.0, 1.0)


func draw_sling(player: Player, zoom: float, project: Callable) -> void:
	lines.clear()
	ring.clear()
	if not active:
		return
	# 지나온 자취
	for i in range(1, trail.size()):
		var a: float = float(i) / float(trail.size())
		lines.line_style(6.0 * a, TRAIL, 0.5 * a).line_between(trail[i - 1].x, trail[i - 1].y, trail[i].x, trail[i].y)
	# 앞으로 갈 길(점선)
	var steps: int = 22
	for i in range(steps):
		var t: float = u + (1.0 - u) * float(i) / float(steps)
		var p: Dictionary = position_at(t)
		var rr: float = float(p["radius"])
		var x: float = sin(float(p["angle"])) * rr
		var y: float = -cos(float(p["angle"])) * rr
		var col: int = GOLD if verdict != false else RED
		lines.fill_style(col, 0.25 + 0.5 * (1.0 - float(i) / float(steps))).fill_circle(x, y, 4.0 / maxf(zoom, 0.2))
	# 최저점 타이밍 고리(화면 위)
	if verdict == null:
		var spot: Dictionary = project.call(player.angle_around, player.center_radius)
		var into: float = clampf((u - (WINDOW[0] - 0.2)) / 0.2, 0.0, 1.0)
		var shrink: float = lerpf(140.0, 34.0, into)
		var col2: int = GOLD if in_window else 0xf4f8ff
		ring.line_style(4.0, col2, 0.35 + 0.6 * into).stroke_circle(float(spot["x"]), float(spot["y"]), shrink)
		ring.line_style(2.0, GOLD, 0.8).stroke_circle(float(spot["x"]), float(spot["y"]), 34.0)
		if in_window:
			ring.fill_style(GOLD, 0.18 + 0.1 * sin(scene.wall_time * 30.0)).fill_circle(float(spot["x"]), float(spot["y"]), 34.0)
	if flash > 0.0:
		var sp2: Dictionary = project.call(player.angle_around, player.center_radius)
		ring.line_style(6.0 * flash, GOLD, flash).stroke_circle(float(sp2["x"]), float(sp2["y"]), 40.0 + 120.0 * (1.0 - flash))
