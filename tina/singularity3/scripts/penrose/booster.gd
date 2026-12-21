class_name Booster
extends RefCounted

const LIGHT: Dictionary = {"weight": PenroseTuning.LIGHT_WEIGHT, "frames": [0, 1, 2, 3], "height": 18.0, "color": 0xd9ccff, "glow": 84.0, "arrows": 1}
const HEAVY: Dictionary = {"weight": PenroseTuning.HEAVY_WEIGHT, "frames": [4, 5, 6, 7, 8, 9, 10, 11], "height": 28.0, "color": 0x9c8fd0, "glow": 120.0, "arrows": 2}
const CARRY_SIDE: float = 30.0
const TRAIL_SPEED: float = 350.0

const ERGO_LIGHT: int = 0xa98bff
const PUSH_COLOR: int = 0xa9d4ff
const GOAL_COLOR: int = 0xffe08a

const SPARK_FRAMES: Array[int] = [0, 1, 2, 3, 5, 6, 7, 8, 12, 13, 15]
const STREAK_FRAMES: Array[int] = [3, 4, 4, 9, 10]
const STREAK_LEAN: float = -PI * 0.25

var hole: Variant
var speed_to_reach_cb: Callable
var blocked_cb: Callable
var in_shaft_cb: Callable
var predict_cb: Callable
var scene_sees: Callable
var dive_time: PenroseRules.DiveTime
var debris: Array[Dictionary] = []
var sparks: ParticleSystem
var streaks: ParticleSystem
var hud: Graphics2D

var held: Variant = null
var act: int = 1
var time_elapsed: float = 0.0
var pressed: bool = false
var trailing: bool = false
var preview: Variant = null


func _init(assets: AssetsData, world: Node2D, hud_node: Graphics2D, options: Dictionary) -> void:
	hole = options["hole"]
	speed_to_reach_cb = options["speed_to_reach"]
	blocked_cb = options["blocked"]
	in_shaft_cb = options["in_shaft"]
	predict_cb = options["predict"]
	scene_sees = options["sees"]
	dive_time = PenroseRules.DiveTime.new()
	hud = hud_node

	var spots: Array = options["spots"]
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		var kind: Dictionary = HEAVY if bool(spot.get("heavy", false)) else LIGHT
		var glow: Sprite2D = assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
		glow.modulate = Easing.hex_color(ERGO_LIGHT)
		var f_list: Array = kind["frames"]
		var chunk: Sprite2D = assets.make_sprite("debris", int(f_list[i % f_list.size()]), Vector2(0.5, 0.5))
		world.add_child(glow)
		world.add_child(chunk)
		debris.append({
			"kind": kind,
			"act": int(spot.get("act", 1)),
			"floor": spot.get("floor", null),
			"home_angle": float(spot["angle"]),
			"home_radius": float(spot["radius"]) + PenroseTuning.HOVER,
			"glow": glow,
			"chunk": chunk,
			"state": "floating",
			"angle": 0.0,
			"radius": 0.0,
			"speed": 0.0,
			"turn": 0.0,
			"return_in": 0.0,
		})

	for i in range(Flight.BELT_COUNT):
		_add_belt_piece(assets, world, i)

	sparks = ParticleSystem.new()
	sparks.setup_sheet(assets.textures["penrose-particles"], 16, 16, SPARK_FRAMES, false)
	streaks = ParticleSystem.new()
	streaks.setup_sheet(assets.textures["penrose-particles"], 16, 16, STREAK_FRAMES, true)
	world.add_child(sparks)
	world.add_child(streaks)
	reset()


## 비행 구간에서 블랙홀 바로 위를 도는 파편
func _add_belt_piece(assets: AssetsData, world: Node2D, i: int) -> void:
	var glow: Sprite2D = assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
	glow.modulate = Easing.hex_color(ERGO_LIGHT)
	var f_list: Array = LIGHT["frames"]
	var chunk: Sprite2D = assets.make_sprite("debris", int(f_list[i % f_list.size()]), Vector2(0.5, 0.5))
	world.add_child(glow)
	world.add_child(chunk)
	debris.append({
		"kind": LIGHT, "floor": null, "act": 1, "belt": i, "home_angle": float(i), "home_radius": 1.0,
		"glow": glow, "chunk": chunk, "state": "floating",
		"angle": 0.0, "radius": 0.0, "speed": 0.0, "turn": 0.0, "return_in": 0.0,
	})


## 띠는 하늘 전체를 두르지만, 주인공 가까이의 몇 개만 실제로 놓는다
func _place_on_belt(item: Dictionary, player: Player) -> void:
	if not Flight.belt:
		item["radius"] = 1.0
		return
	var r: float = hole_size + Flight.BELT_UP
	var between: float = Flight.BELT_SPACING / r
	var turned: float = time_elapsed * Flight.BELT_SPEED / r
	var first: int = int(round((player.angle_around - turned) / between)) - Flight.BELT_COUNT / 2
	var slot: int = first + posmod(int(item["belt"]) - first, Flight.BELT_COUNT)
	item["radius"] = r + 40.0 * sin(float(slot) * 2.4)
	item["angle"] = turned + between * float(slot)


var hole_size: float:
	get:
		return float(hole.size)

var time_scale: float:
	get:
		return dive_time.scale


func on_space_pressed() -> void:
	pressed = true


func reset() -> void:
	held = null
	time_elapsed = 0.0
	pressed = false
	trailing = false
	preview = null
	dive_time.reset()
	for item in debris:
		_float_item(item)


func _float_item(item: Dictionary) -> void:
	item["state"] = "floating"
	item["angle"] = item["home_angle"]
	item["radius"] = item["home_radius"]
	item["speed"] = 0.0
	item["turn"] = 0.0


func mode(player: Player) -> Variant:
	if held == null or not player.alive:
		return null
	return "penrose" if player.center_radius <= hole_size + PenroseTuning.ERGO_WIDTH else "push"


func usable(player: Player) -> bool:
	return not player.grounded and player.fall_speed > 0.0 and not bool(blocked_cb.call(player))


func closeness(player: Player) -> float:
	return PenroseRules.closeness(player.center_radius, hole_size) if mode(player) == "penrose" else 0.0


func power(player: Player) -> float:
	return PenroseRules.boost_power(player.drop, closeness(player))


func heat(player: Player) -> float:
	return PenroseRules.boost_heat(player.drop, closeness(player))


func danger(player: Player) -> float:
	if mode(player) != "penrose" or player.fall_speed <= 0.0:
		return 0.0
	return PenroseRules.danger_level(player.center_radius - hole_size)


func step(dt: float, player: Player) -> Variant:
	time_elapsed += dt
	for item in debris:
		_step_debris(item, dt, player)
	player.diving = held != null

	trailing = trailing and player.alive and player.fall_speed < -TRAIL_SPEED
	if trailing:
		_emit_at(streaks, player.angle_around, player.center_radius, 1)

	var m: Variant = mode(player) if (pressed and usable(player)) else null
	pressed = false
	if m == null:
		return null

	var result: Dictionary = _penrose(player) if m == "penrose" else _push(player)
	trailing = true
	_emit_at(sparks, player.angle_around, player.radius, int(round(6.0 + 28.0 * float(result["power"]))))
	drop()
	return result


func after_move(player: Player) -> void:
	var is_penrose: bool = mode(player) == "penrose"
	if is_penrose and bool(in_shaft_cb.call(player)):
		dive_time.dive(player.center_radius - hole_size, player.fall_speed)
	else:
		dive_time.release()
	var diving_now: bool = is_penrose and not player.grounded and player.fall_speed > 0.0
	preview = predict(player) if diving_now else null


func penrose_speed(player: Player) -> float:
	var from_r: float = player.center_radius
	var target_r: float = PenroseRules.boost_reach(player.drop, closeness(player), from_r, hole_size)
	if Flight.belt:
		target_r += lerpf(Flight.BIG_LIFT[0], Flight.BIG_LIFT[1], closeness(player))
		return Flight.speed_to_reach(hole_size, from_r, target_r)
	if Flight.open:
		target_r += lerpf(Flight.BIG_LIFT[0], Flight.BIG_LIFT[1], closeness(player))
	elif hole.active:
		target_r += ChaseTuning.LIFT
	return float(speed_to_reach_cb.call(from_r, target_r))


func predict(player: Player) -> Dictionary:
	var scale_at: Callable = func(step_i: int) -> float:
		return dive_time.scale_after(step_i)
	return predict_cb.call(penrose_speed(player), scale_at, PenroseTuning.PREVIEW_STEPS)


func _penrose(player: Player) -> Dictionary:
	var strength: float = power(player)
	var pwr: float = sqrt(strength)
	var pred: Dictionary = predict(player)
	player.launch(penrose_speed(player))
	return {"kind": "penrose", "power": pwr, "apex": pred["apex"], "strength": strength}


func _push(player: Player) -> Dictionary:
	var rising: float = maxf(-player.fall_speed, 0.0)
	var w: float = float(held["kind"]["weight"])
	var sp: float = PenroseTuning.PUSH_SPEED * w
	player.launch(sqrt(rising * rising + sp * sp))
	return {"kind": "push", "power": 0.2 * w}


func _step_debris(item: Dictionary, dt: float, player: Player) -> void:
	if int(item["act"]) != act:
		return
	var fl_now: GamePlatform = item["floor"]
	if item["state"] == "floating" and fl_now != null and (fl_now.radius == INF or fl_now.collapsing > 0.0) and int(item["act"]) == 2:
		return
	var st: String = item["state"]
	var turn_rate: float = 0.6 if st == "floating" else (9.0 if st == "falling" else 0.0)
	item["turn"] = float(item["turn"]) + turn_rate * dt
	if st == "floating":
		var fl: GamePlatform = item["floor"]
		if fl != null and fl.radius != INF:
			item["radius"] = float(item["home_radius"]) + fl.radius - float(fl.home["radius"])
			if fl.turn_rate != 0.0:
				item["angle"] = float(item["home_angle"]) + fl.angle - float(fl.home["angle"])
		elif fl != null and fl.turn_rate != 0.0:
			item["radius"] = 1.0
		if item.has("belt"):
			_place_on_belt(item, player)
		var r: float = float(item["radius"])
		var dx: float = sin((player.angle_around - float(item["angle"])) * 0.5) * 2.0 * r
		var dy: float = player.center_radius - r
		if sqrt(dx * dx + dy * dy) <= PenroseTuning.PICKUP_DISTANCE and held == null and player.alive:
			item["state"] = "held"
			held = item
	st = item["state"]
	if st == "held":
		item["radius"] = player.center_radius
		item["angle"] = player.angle_around - CARRY_SIDE / float(item["radius"])
	elif st == "falling":
		item["speed"] = float(item["speed"]) + 5000.0 * dt
		item["radius"] = float(item["radius"]) - float(item["speed"]) * dt
		if float(item["radius"]) < hole_size - 60.0:
			item["state"] = "gone"
			item["return_in"] = PenroseTuning.RETURN_TIME
	elif st == "gone":
		item["return_in"] = float(item["return_in"]) - dt
		if float(item["return_in"]) <= 0.0:
			_float_item(item)


func drop() -> void:
	if held == null:
		return
	held["state"] = "falling"
	held["speed"] = 300.0
	held = null


func _emit_at(emitter: ParticleSystem, angle: float, r: float, count: int) -> void:
	emitter.emit_at(sin(angle) * r, -cos(angle) * r, count, angle + STREAK_LEAN)


func draw_visuals(assets: AssetsData, player: Player, zoom: float, project: Callable) -> void:
	var player_heat: float = heat(player)
	for item in debris:
		var seen: bool = scene_sees.call(float(item["angle"]), float(item["radius"]))
		(item["chunk"] as Sprite2D).visible = seen
		(item["glow"] as Sprite2D).visible = seen
		if not seen:
			continue
		var st: String = item["state"]
		var bob: float = sin(time_elapsed * 2.4 + float(item["home_angle"]) * 5.0) * 4.0 if st == "floating" else 0.0
		var r: float = float(item["radius"]) + bob
		var x: float = sin(float(item["angle"])) * r
		var y: float = -cos(float(item["angle"])) * r
		var alpha: float = 0.0 if st == "gone" else clampf((r - hole_size + 60.0) / 60.0, 0.0, 1.0)
		var fl: GamePlatform = item["floor"]
		if int(item["act"]) != act or (int(item["act"]) == 2 and st == "floating" and fl != null and (fl.radius == INF or fl.collapsing > 0.0)):
			alpha = 0.0
		var h: float = player_heat if st == "held" else 0.0
		var size: float = float(item["kind"]["glow"]) * (1.0 + 2.0 * h)
		var chunk: Sprite2D = item["chunk"]
		var glow: Sprite2D = item["glow"]
		chunk.position = Vector2(x, y)
		chunk.rotation = float(item["angle"]) + float(item["turn"])
		chunk.modulate.a = alpha
		glow.position = Vector2(x, y)
		assets.set_glow_size(glow, size, size)
		glow.modulate.a = (0.6 + 0.4 * h) * alpha

	hud.clear()
	if preview != null:
		_draw_preview(player, zoom, project)
	if mode(player) == "push" and usable(player):
		_draw_arrow(project)


func _draw_preview(player: Player, zoom: float, project: Callable) -> void:
	var points: Array = preview["points"]
	var end_kind: String = preview["end"]
	var h: float = heat(player)
	var color: int = GOAL_COLOR if end_kind == "goal" else (0xffffff if h > 0.6 else int(LIGHT["color"]))
	var flow: float = fposmod(time_elapsed * 150.0, PenroseTuning.DOT_GAP)
	var until_dot: float = PenroseTuning.DOT_GAP + flow
	var before_angle: float = player.angle_around
	var before_radius: float = player.center_radius

	for pt in points:
		var pt_a: float = float(pt["angle"])
		var pt_r: float = float(pt["radius"])
		var across: float = (pt_a - before_angle) * pt_r
		var seg_len: float = sqrt(across * across + pow(pt_r - before_radius, 2.0))
		while until_dot <= seg_len and seg_len > 0.0001:
			var t: float = until_dot / seg_len
			var dot: Dictionary = project.call(lerpf(before_angle, pt_a, t), lerpf(before_radius, pt_r, t))
			var rising: bool = bool(pt["rising"])
			hud.fill_style(color, (1.0 if rising else 0.4) * (0.55 + 0.45 * h))
			hud.fill_circle(dot["x"], dot["y"], (2.2 + 1.8 * h if rising else 2.0) * zoom)
			until_dot += PenroseTuning.DOT_GAP
		until_dot -= seg_len
		before_angle = pt_a
		before_radius = pt_r

	if end_kind != "land" and end_kind != "goal":
		return
	var spot: Dictionary = project.call(before_angle, before_radius)
	var size: float = (13.0 + 2.0 * sin(time_elapsed * 12.0)) * zoom
	hud.line_style(2.5, color, 0.95).stroke_circle(spot["x"], spot["y"], size)
	hud.fill_style(color, 0.35).fill_circle(spot["x"], spot["y"], size * 0.6)


func _draw_arrow(project: Callable) -> void:
	var a: float = float(held["angle"])
	var r: float = float(held["radius"])
	var kind: Dictionary = held["kind"]
	var bounce: float = 2.0 * sin(time_elapsed * 7.0)
	hud.fill_style(PUSH_COLOR, 0.95)
	for i in range(int(kind["arrows"])):
		var top: float = r - float(kind["height"]) * 0.5 - 7.0 - 11.0 * float(i) + bounce
		var left: Dictionary = project.call(a - 9.0 / r, top)
		var right: Dictionary = project.call(a + 9.0 / r, top)
		var tip: Dictionary = project.call(a, top - 10.0)
		hud.fill_triangle(left["x"], left["y"], right["x"], right["y"], tip["x"], tip["y"])
