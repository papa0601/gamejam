class_name Orbits
extends RefCounted

const GLOW: int = 0xffd98a
const LEAVE: int = 0xff7a66
const BACK: int = 0x6f7fa8
const DUST: int = 90
const SEEN: float = 1.7

var art: Graphics2D
var orbits: Array[Dictionary]
var time_elapsed: float = 0.0
# 고리를 받아 전원이 끊겼는지 돌려준다. 끊긴 고리는 멈추고 파편이 모두 뒤쪽에 머문다.
var halted_cb: Callable = Callable()


static func speed_at(radius: float) -> float:
	return GimmickTuning.ORBIT_SPEED * pow(700.0 / radius, GimmickTuning.ORBIT_FALLOFF)


func _init(world: Node2D, orbit_list: Array[Dictionary]) -> void:
	orbits = orbit_list
	art = Graphics2D.new()
	art.only_seen = true
	world.add_child(art)
	for orbit in orbits:
		orbit["spin"] = (PI * speed_at(float(orbit["radius"])) * float(orbit["rush"])) / float(orbit["span"])
		var cars: Array = orbit["cars"]
		for i in range(cars.size()):
			var car: GamePlatform = cars[i]
			var orb_ref: Dictionary = orbit
			var idx: int = i
			car.path = func(ahead: float) -> float:
				var later: float = 0.0 if is_halted(orb_ref) else ahead
				return angle_at(orb_ref, turn(orb_ref, idx, float(orb_ref["clock"]) + later))
			car.behind_in = func(ahead: float) -> bool:
				if is_halted(orb_ref):
					return true
				return cos(turn(orb_ref, idx, float(orb_ref["clock"]) + ahead)) < 0.0
		var dust_arr: Array[Dictionary] = []
		for _d in range(DUST):
			var r_v: float = randf()
			dust_arr.append({
				"turn": randf() * TAU,
				"off": r_v * r_v * 26.0 - 8.0,
				"size": 1.0 + randf() * 2.2,
			})
		orbit["dust"] = dust_arr
		orbit["leaving_map"] = {}
	reset()


func reset() -> void:
	time_elapsed = 0.0
	for orbit in orbits:
		orbit["clock"] = 0.0
		_place(orbit)


func is_halted(orbit: Dictionary) -> bool:
	return halted_cb.is_valid() and bool(halted_cb.call(orbit))


func turn(orbit: Dictionary, i: int, t: float) -> float:
	var cars: Array = orbit["cars"]
	return wrapf(float(orbit["spin"]) * t + (float(i) * TAU) / float(cars.size()), -PI, PI)


func angle_at(orbit: Dictionary, turn_v: float) -> float:
	return float(orbit["middle"]) + (sin(turn_v) * float(orbit["span"])) * 0.5 / float(orbit["radius"])


func _place(orbit: Dictionary) -> void:
	var cars: Array = orbit["cars"]
	var spin: float = float(orbit["spin"])
	var span: float = float(orbit["span"])
	var leaving_map: Dictionary = orbit["leaving_map"]
	var halted: bool = is_halted(orbit)
	for i in range(cars.size()):
		var car: GamePlatform = cars[i]
		var tr: float = turn(orbit, i, float(orbit["clock"]))
		car.move_to(angle_at(orbit, tr))
		car.behind = halted or cos(tr) < 0.0
		car.depth = 1.0 if halted else maxf(0.0, -cos(tr))
		car.drift = 0.0 if car.behind else (spin * span * cos(tr)) * 0.5
		leaving_map[i] = (PI * 0.5 - tr) / spin


func step(dt: float) -> void:
	time_elapsed += dt
	for orbit in orbits:
		if not is_halted(orbit):
			orbit["clock"] = float(orbit["clock"]) + dt
		_place(orbit)


func draw_orbits(player: Player, zoom: float) -> void:
	art.clear()
	for orbit in orbits:
		# 화면에 걸치지 않는 고리는 통째로 건너뛴다
		var r: float = float(orbit["radius"])
		var off: float = absf(Easing.wrap_angle(float(orbit["middle"]) - player.angle_around)) * r
		if off > 1000.0 / zoom + float(orbit["span"]) or absf(r - player.radius) > 1000.0 / zoom:
			continue
		var cars: Array = orbit["cars"]
		var active_indices: Array[int] = []
		for i in range(cars.size()):
			var car: GamePlatform = cars[i]
			if car.radius != INF and car.collapsing == 0.0:
				active_indices.append(i)
		if active_indices.is_empty() or absf(Easing.wrap_angle(float(orbit["middle"]) - player.angle_around)) > SEEN:
			continue
		_draw_ring(orbit, zoom)
		var leaving_map: Dictionary = orbit["leaving_map"]
		for idx in active_indices:
			var car: GamePlatform = cars[idx]
			if not car.behind:
				_draw_edge(car, float(leaving_map.get(idx, 10.0)))


func _spot(orbit: Dictionary, turn_v: float, out: float = 0.0) -> Vector2:
	var full_span: float = float(orbit["span"]) + float(orbit["long"])
	var angle: float = float(orbit["middle"]) + (sin(turn_v) * full_span) * 0.5 / float(orbit["radius"])
	var r: float = float(orbit["radius"]) - 12.0 + out + GimmickTuning.ORBIT_RISE * maxf(0.0, -cos(turn_v))
	return Vector2(sin(angle) * r, -cos(angle) * r)


func _draw_ring(orbit: Dictionary, zoom: float) -> void:
	var back_pts: Array = []
	var front_pts: Array = []
	for i in range(33):
		var frac: float = float(i) / 32.0
		back_pts.append(_spot(orbit, PI * 0.5 + frac * PI))
		front_pts.append(_spot(orbit, -PI * 0.5 + frac * PI))
	art.line_style(1.5 / zoom, BACK, 0.35).stroke_points(back_pts)
	art.line_style(2.0 / zoom, GLOW, 0.22).stroke_points(front_pts)
	var spin: float = float(orbit["spin"])
	var halted: bool = is_halted(orbit)
	for d in orbit["dust"]:
		var now_t: float = float(d["turn"]) + spin * float(orbit["clock"])
		if halted:
			var still: Vector2 = _spot(orbit, now_t, float(d["off"]))
			art.fill_style(BACK, 0.25).fill_circle(still.x, still.y, float(d["size"]) * 0.6)
			continue
		var near: float = (1.0 + cos(now_t)) * 0.5
		var pos: Vector2 = _spot(orbit, now_t, float(d["off"]))
		art.fill_style(GLOW if near > 0.5 else BACK, 0.2 + 0.5 * near).fill_circle(pos.x, pos.y, float(d["size"]) * (0.6 + 0.7 * near))


func _draw_edge(car: GamePlatform, leaving_left: float) -> void:
	var is_leaving: bool = leaving_left < GimmickTuning.ORBIT_WARN
	var blink: float = 0.35 + 0.65 * pow(sin((GimmickTuning.ORBIT_WARN - leaving_left) * 14.0), 2.0) if is_leaving else 1.0
	var half: float = car.length * 0.5 / car.radius
	var from_a: float = car.angle - PI * 0.5 - half
	var col: int = LEAVE if is_leaving else GLOW
	art.line_style(9.0, col, 0.16 * blink).stroke_arc(0.0, 0.0, car.radius + 1.0, from_a, from_a + half * 2.0)
	art.line_style(3.0, col, 0.9 * blink).stroke_arc(0.0, 0.0, car.radius + 2.0, from_a, from_a + half * 2.0)
