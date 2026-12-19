class_name GravityGun
extends RefCounted

const DEAD_COLOR: int = 0xff6a6a
const IDLE_COLOR: int = 0xa9b8c8
const JAMMED_COLOR: int = 0xa98bff
const GAIN_COLOR: int = 0xc9a6ff
const POWER_BARS: int = 5
const EDGE: float = 40.0
const ARRIVE: float = 24.0
const LIFT: float = 26.0
const UNDER_FEET: float = 10.0
const SNAP: float = 50.0
const FOLLOW: float = 7.0
const JAM_TICK: float = 0.07

var scene: Node
var platforms: Array[GamePlatform]
var lines: Graphics2D
var fx: GunFx
var sprite: GunSprite

var owned: bool = false
var hovered: GamePlatform = null
var too_far: bool = false
var sticky: float = 0.0
var target: GamePlatform = null
var action: String = ""
var grip: float = 0.0
var energy: float = 0.0
var shown: float = 0.0
var since_charge: float = INF
var limits: Dictionary = {}
var heading: Variant = null
var strength: float = 1.0
var jammed: bool = false
var free_for: float = INF
var armed: bool = false
var since_hum: float = 0.0
# 테스트용: 마우스 대신 누른 버튼("pull"/"push")과 겨눈 자리({angle, radius})
var forced_trigger: Variant = null
var forced_aim: Variant = null


static func _between(from_p: Dictionary, to_p: Dictionary) -> Dictionary:
	var around: float = Easing.wrap_angle(float(to_p["angle"]) - float(from_p["angle"])) * ((float(from_p["radius"]) + float(to_p["radius"])) * 0.5)
	var out: float = float(to_p["radius"]) - float(from_p["radius"])
	return {"around": around, "out": out, "distance": sqrt(around * around + out * out)}


static func _nearest_on(platform: GamePlatform, spot: Dictionary, inset: float = 0.0) -> Dictionary:
	var half: float = maxf(0.0, platform.length * 0.5 - inset) / platform.radius
	var offset: float = clampf(Easing.wrap_angle(float(spot["angle"]) - platform.angle), -half, half)
	return {"angle": platform.angle + offset, "radius": platform.radius}


static func _closest(items: Array, score: Callable) -> Variant:
	var best: Variant = null
	var best_score: float = INF
	for item in items:
		var value: float = float(score.call(item))
		if value < best_score:
			best = item
			best_score = value
	return best


static func _off_ray(ray: Dictionary, to_v: Dictionary) -> float:
	var length: float = float(ray["distance"]) if float(ray["distance"]) > 0.0 else 1.0
	var along: float = (float(to_v["around"]) * float(ray["around"]) + float(to_v["out"]) * float(ray["out"])) / length
	var aside: float = absf(float(to_v["around"]) * float(ray["out"]) - float(to_v["out"]) * float(ray["around"])) / length
	return aside if (along > 15.0 and along < length + GunTuning.AIM_SLACK and aside < GunTuning.AIM_SLACK * 0.5) else INF


func _init(game_scene: Node, parent_node: Node, platform_list: Array[GamePlatform]) -> void:
	scene = game_scene
	platforms = platform_list
	lines = Graphics2D.new()
	parent_node.add_child(lines)
	fx = GunFx.new(scene.assets, parent_node)
	sprite = GunSprite.new(scene.assets, parent_node)
	reset()


func reset() -> void:
	owned = false
	hovered = null
	too_far = false
	sticky = 0.0
	target = null
	action = ""
	grip = 0.0
	energy = 0.0
	shown = 0.0
	since_charge = INF
	limits = GunLimits.limits_at(INF)
	heading = null
	strength = 1.0
	jammed = false
	free_for = INF
	armed = false
	since_hum = 0.0
	fx.reset()


func grip_spot() -> Callable:
	var t: GamePlatform = target
	var g: float = grip
	return func() -> Dictionary:
		return {"angle": t.angle + g / t.radius, "radius": t.radius - 5.0}


var trigger: Variant:
	get:
		if forced_trigger != null:
			return forced_trigger
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return "pull"
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			return "push"
		return null


func step(dt: float, player: Player, aim: Dictionary, is_owned: bool) -> void:
	if owned and not is_owned:
		release(player)
	if not is_owned:
		hovered = null
	owned = is_owned
	if not is_owned:
		jammed = false
		return
	limits = GunLimits.limits_at(player.center_radius)

	var trig: Variant = trigger
	if trig == null:
		armed = true
	_look(dt, player, aim)
	if target != null:
		var gone: bool = not target.grabbable or reach_to(player, target) > range_to(target) * GunTuning.BREAK_RANGE
		var boarded: bool = player.grounded and player.standing_on == target
		if trig != action or gone or boarded:
			release(player, gone or boarded)
	elif trig != null and armed and hovered != null and not empty:
		_grab(String(trig), player, aim)

	# 하늘에서는 발판에 서 있는 동안 저절로 찬다
	if target == null and player.grounded and Flight.inside(player.radius):
		energy = minf(1.0, energy + Flight.REST_CHARGE * dt)
	_spend(dt, player)
	heading = null
	if target != null:
		target.held = true
		if action == "pull":
			_pull(dt, player)
		else:
			_push(dt, player)
	_feel(dt)


func _feel(dt: float) -> void:
	var size: float = sqrt(float(heading["around"]) * float(heading["around"]) + float(heading["out"]) * float(heading["out"])) if heading != null else 0.0
	var was_jammed: bool = jammed
	strength = GunLimits.strength_toward(heading, limits) if heading != null else 1.0
	jammed = size > 0.0 and float(limits["up"]) < GunTuning.JAM_UP and float(heading["out"]) / size > GunTuning.JAM_SLOPE
	if jammed and not was_jammed and free_for > 0.25:
		scene.sound.play_tone("sawtooth", 0.09, 260.0, 110.0, 0.05)
	free_for = 0.0 if jammed else free_for + dt


var empty: bool:
	get:
		return energy <= 0.0


func charge(str_val: float) -> void:
	energy = after(str_val)
	since_charge = 0.0


func after(str_val: float) -> float:
	return minf(1.0, energy + GunTuning.CHARGE * str_val)


func range_to(platform: GamePlatform) -> float:
	if Flight.inside(platform.radius):
		return Flight.REEL_RANGE
	var key: String = "wave" if platform.wave else platform.weight
	return float(GunTuning.RANGE[key]) * lerpf(GunTuning.WEAK_RANGE, 1.0, float(limits["side"]))


func reach_to(player: Player, platform: GamePlatform) -> float:
	var body: Dictionary = {"angle": player.angle_around, "radius": player.center_radius}
	return float(_between(body, _nearest_on(platform, body))["distance"])


func _look(dt: float, player: Player, aim: Dictionary) -> void:
	if target != null:
		return
	var others: Array[GamePlatform] = []
	for p in platforms:
		if p.grabbable and p.radius != INF and scene.sees(p.angle, p.radius) and not (player.grounded and p == player.standing_on):
			others.append(p)

	var pointed: GamePlatform = _closest(others, func(p: GamePlatform) -> float:
		var d: float = float(_between(aim, _nearest_on(p, aim))["distance"])
		return d if d <= GunTuning.AIM_SLACK else INF
	)
	too_far = pointed != null and reach_to(player, pointed) > range_to(pointed)

	var body: Dictionary = {"angle": player.angle_around, "radius": player.center_radius}
	var ray: Dictionary = _between(body, aim)
	var found: GamePlatform = null
	if pointed != null:
		found = pointed if not too_far else null
	else:
		var in_range_list: Array[GamePlatform] = []
		for p in others:
			if reach_to(player, p) <= range_to(p):
				in_range_list.append(p)
		found = _closest(in_range_list, func(p: GamePlatform) -> float:
			return _off_ray(ray, _between(body, _nearest_on(p, aim)))
		)
	if found != null:
		sticky = GunTuning.STICKY_TIME
	else:
		sticky -= dt
	if found != null or sticky <= 0.0:
		hovered = found


func _grab(act: String, _player: Player, aim: Dictionary) -> void:
	target = hovered
	action = act
	grip = Easing.wrap_angle(float(_nearest_on(target, aim, 12.0)["angle"]) - target.angle) * target.radius
	if Flight.inside(target.radius):
		energy -= Flight.GRAB_COST
	fx.burst("lock", grip_spot(), act == "pull")
	scene.sound.play_tone("triangle", 0.14, 620.0 if act == "pull" else 420.0, 980.0 if act == "pull" else 260.0, 0.08)


func release(player: Player, rearm: bool = false) -> void:
	if target == null:
		return
	if player.reeling:
		player.reeling = false
		player.glide = null
		player.flung = true
	fx.burst("release", grip_spot(), action == "pull")
	target = null
	if rearm:
		armed = false


func _spend(dt: float, player: Player) -> void:
	if target == null:
		return
	var drain: float = Flight.DRAIN if Flight.inside(player.radius) else GunTuning.DRAIN_AIR
	energy -= (GunTuning.DRAIN_GROUND if player.grounded else drain) * dt
	_hum(dt)
	if energy > 0.0:
		return
	energy = 0.0
	scene.sound.play_tone("sawtooth", 0.2, 240.0, 85.0, 0.06)
	release(player, true)


func _hum(dt: float) -> void:
	since_hum += dt
	if since_hum < (JAM_TICK if jammed else 0.09):
		return
	since_hum = 0.0
	if jammed:
		var pitch_j: float = 70.0 + 60.0 * randf()
		scene.sound.play_tone("square", 0.035, pitch_j * 2.0, pitch_j, 0.05)
		return
	var pitch: float = (110.0 if action == "pull" else 145.0) + 50.0 * (1.0 - energy)
	scene.sound.play_tone("triangle", 0.16, pitch, pitch * 1.05, 0.045)


func _pull(dt: float, player: Player) -> void:
	if target.weight != "light" or Flight.inside(player.radius):
		if not (player.grounded and player.crouching):
			_reel(dt, player)
	elif player.grounded:
		var delta_v: Dictionary = _between({"angle": target.angle, "radius": target.radius}, _dock(player, target))
		_drive(dt, float(delta_v["around"]), float(delta_v["out"]), float(GunTuning.PLATFORM_SPEED[target.weight]) / sqrt(float(target.mass)), float(GunTuning.PLATFORM_ACCEL[target.weight]))
	else:
		_call_under(dt, player)


func _dock(player: Player, tgt: GamePlatform) -> Dictionary:
	var floor_p: GamePlatform = player.standing_on
	var diff_sign: float = signf(Easing.wrap_angle(tgt.angle - player.angle_around))
	var side: float = diff_sign if diff_sign != 0.0 else 1.0
	var reach: float = floor_p.length * 0.5 + GunTuning.DOCK_GAP + tgt.length * 0.5
	return {"angle": floor_p.angle + (side * reach) / floor_p.radius, "radius": floor_p.radius - GunTuning.DOCK_DROP}


func _drive(dt: float, around: float, out: float, speed: float, accel: float, base: Dictionary = {"around": 0.0, "out": 0.0}) -> void:
	var dist: float = sqrt(around * around + out * out)
	if dist == 0.0:
		dist = 1.0
	var wanted: float = minf(speed, dist * FOLLOW) / dist
	heading = {"around": around, "out": out}
	var toward: Dictionary = GunLimits.limit({"around": around * wanted, "out": out * wanted}, limits)
	_steer(target, {"around": float(base["around"]) + float(toward["around"]), "out": float(base["out"]) + float(toward["out"])}, accel * dt)


func _steer(platform: GamePlatform, goal: Dictionary, change: float) -> void:
	var now: Dictionary = {"around": platform.speed_around, "out": platform.speed_out}
	var next: Dictionary = GunLimits.accelerate(now, goal, change, limits)
	platform.speed_around = float(next["around"])
	platform.speed_out = float(next["out"])


func _call_under(dt: float, player: Player) -> void:
	var up_lim: float = float(limits["up"])
	var max_hover: float = GunTuning.HOVER_FALL / up_lim if up_lim > 0.0 else INF
	player.fall_speed = minf(player.fall_speed, max_hover)
	var under: Dictionary = {"angle": player.angle_around, "radius": player.radius - UNDER_FEET}
	var delta_v: Dictionary = _between({"angle": target.angle, "radius": target.radius}, under)
	var speed: Dictionary = {"around": player.speed_around, "out": -player.fall_speed}
	if float(delta_v["distance"]) < SNAP:
		player.fall_speed = minf(GunTuning.HOVER_FALL, player.fall_speed + GunTuning.REEL_ACCEL * float(limits["down"]) * dt)
		speed["out"] = 0.0
	_drive(dt, float(delta_v["around"]), float(delta_v["out"]), GunTuning.CATCH_SPEED, float(GunTuning.PLATFORM_ACCEL["light"]) * 3.0, speed)


func _reel(dt: float, player: Player) -> void:
	var feet: Dictionary = {"angle": player.angle_around, "radius": player.radius}
	var spot: Dictionary = _nearest_on(target, feet, EDGE)
	var delta_v: Dictionary = _between(feet, {"angle": spot["angle"], "radius": float(spot["radius"]) + LIFT})
	var dist: float = float(delta_v["distance"])
	if dist < ARRIVE:
		var floor_speed: float = target.drift
		release(player, true)
		player.speed_around = (player.speed_around - floor_speed) * 0.25
		player.carry = floor_speed
		player.fall_speed = 60.0
		player.peak = player.radius
		return
	if player.grounded:
		player.fall_speed = -GunTuning.REEL_HOP
	player.reeling = true
	player.speed_around += player.carry
	player.carry = 0.0
	player.glide = minf(GunTuning.REEL_SAG, 1.0 - float(limits["up"]))
	player.launched = false
	player.jump_hold = 0.0
	var around: float = float(delta_v["around"])
	var out: float = float(delta_v["out"])
	var sky: bool = Flight.inside(player.radius)
	var speed: float = minf(Flight.REEL_SPEED if sky else GunTuning.REEL_SPEED, 160.0 + dist * FOLLOW) / maxf(0.0001, dist)
	heading = {"around": around, "out": out}
	var now: Dictionary = {"around": player.speed_around, "out": -player.fall_speed}
	var reel_limits: Dictionary = limits.duplicate()
	reel_limits["side"] = maxf(GunTuning.REEL_SIDE, float(limits["side"]))
	var next: Dictionary = GunLimits.accelerate(now, {"around": around * speed, "out": out * speed}, (Flight.REEL_ACCEL if sky else GunTuning.REEL_ACCEL) * dt, reel_limits)
	player.speed_around = float(next["around"])
	player.fall_speed = -float(next["out"])


func _push(dt: float, player: Player) -> void:
	var body: Dictionary = {"angle": player.angle_around, "radius": player.center_radius}
	var to_spot: Dictionary = {"angle": target.angle, "radius": target.radius} if player.grounded else _nearest_on(target, body)
	var delta_v: Dictionary = _between(body, to_spot)
	var dist: float = float(delta_v["distance"]) if float(delta_v["distance"]) > 0.0 else 1.0
	var away: Dictionary = {"around": float(delta_v["around"]) / dist, "out": float(delta_v["out"]) / dist}
	var speed: float = float(GunTuning.PLATFORM_SPEED[target.weight]) / sqrt(float(target.mass))
	heading = away
	var goal: Dictionary = GunLimits.limit({"around": float(away["around"]) * speed, "out": float(away["out"]) * speed}, limits)
	_steer(target, goal, float(GunTuning.PLATFORM_ACCEL[target.weight]) * dt)
	if player.grounded:
		return

	var back: Dictionary = {"around": -float(away["around"]), "out": -float(away["out"])}
	heading = back
	var kick_to: Dictionary = GunLimits.limit(back, limits)
	var change: float = float(GunTuning.RECOIL_ACCEL[target.weight]) * dt
	var leaving: float = player.speed_around * float(back["around"]) - player.fall_speed * float(back["out"])
	var kick: float = minf(change, maxf(0.0, GunTuning.RECOIL_SPEED - leaving))
	player.speed_around += float(kick_to["around"]) * kick
	player.fall_speed -= float(kick_to["out"]) * kick
	player.flung = true


func draw_gun(dt: float, player: Player, zoom: float, project: Callable, mouse: Vector2, gain: float) -> void:
	lines.clear()
	since_charge += dt
	shown += (energy - shown) * (1.0 - exp(-14.0 * dt))
	sprite.set_visible(owned and player.alive)
	if not owned or not player.alive:
		fx.draw_fx(dt, null, zoom, project)
		return

	var hand: Dictionary = project.call(player.angle_around, player.radius + GunSprite.HAND_HEIGHT)
	var grip_screen: Variant = null
	if target != null:
		var spot: Dictionary = grip_spot().call()
		grip_screen = project.call(float(spot["angle"]), float(spot["radius"]))
	sprite.set_active(target != null)
	var goal_x: float = float(grip_screen["x"]) if grip_screen != null else mouse.x
	var goal_y: float = float(grip_screen["y"]) if grip_screen != null else mouse.y
	var muzzle: Dictionary = sprite.aim(hand, zoom, atan2(goal_y - float(hand["y"]), goal_x - float(hand["x"])))
	player.flip_h = goal_x < float(hand["x"])

	var aimed: GamePlatform = target if target != null else hovered
	var color: int = (Reticle.PULL_COLOR if action == "pull" else Reticle.PUSH_COLOR) if target != null else 0xffffff
	if aimed != null:
		_outline(aimed, color, 1.0 if target != null else 0.7, zoom, project)
	var link: Variant = null
	if target != null:
		link = {
			"from": muzzle,
			"to": grip_screen,
			"pull": action == "pull",
			"held": true,
			"power": strength,
			"jam": jammed,
		}
	fx.draw_fx(dt, link, zoom, project)
	var dead: bool = empty or (too_far and target == null)
	Reticle.draw_reticle(lines, mouse.x, mouse.y, 15.0, DEAD_COLOR if dead else (color if aimed != null else IDLE_COLOR))
	_draw_energy(mouse)
	_draw_power(mouse)
	_draw_tank(project.call(player.angle_around, player.center_radius), zoom, gain)


func _outline(platform: GamePlatform, color: int, alpha: float, zoom: float, project: Callable) -> void:
	var s_a: float = platform.start
	var e_a: float = platform.end
	var r: float = platform.radius
	var pts: Array = []
	for i in range(9):
		pts.append(project.call(s_a + ((e_a - s_a) * float(i)) / 8.0, r + 3.0))
	lines.line_style(3.0 * zoom, color, alpha).stroke_points(pts)
	for pair in [[s_a, 10.0], [e_a, -10.0]]:
		var edge_a: float = float(pair[0])
		var inward: float = float(pair[1])
		var corner: Array = []
		for c in [[inward, 3.0], [0.0, 3.0], [0.0, -16.0], [inward, -16.0]]:
			corner.append(project.call(edge_a + float(c[0]) / r, r + float(c[1])))
		lines.stroke_points(corner)


func _draw_power(mouse: Vector2) -> void:
	var lit: float = float(limits["side"]) * float(POWER_BARS)
	var width: float = 0.3
	for i in range(POWER_BARS):
		var from_a: float = PI * 0.5 + (float(POWER_BARS) * 0.5 - float(i)) * (width + 0.07)
		var full: float = clampf(lit - float(i), 0.0, 1.0)
		var jitter: float = randf() * 2.0 if full < 0.5 else 0.0
		lines.line_style(5.0, JAMMED_COLOR if full < 0.5 else Reticle.PULL_COLOR, 0.35 if full < 0.5 else 0.5 + 0.5 * full)
		lines.stroke_arc(mouse.x, mouse.y, 41.0 + jitter, from_a - width, from_a)


func _draw_energy(mouse: Vector2) -> void:
	var top: float = -PI * 0.5
	lines.line_style(4.0, 0x0e1f3e, 0.7).stroke_circle(mouse.x, mouse.y, 31.0)
	lines.line_style(4.0, DEAD_COLOR if empty else Reticle.PULL_COLOR, 1.0)
	lines.stroke_arc(mouse.x, mouse.y, 31.0, top, top + TAU * shown)


func _draw_tank(center: Dictionary, zoom: float, gain: float) -> void:
	var x: float = float(center["x"])
	var y: float = float(center["y"])
	var r: float = 46.0 * zoom
	var bottom: float = PI * 0.72
	var span: float = PI * 0.56
	_draw_tank_bar(x, y, r, bottom, span, zoom, -0.03, 1.03, 13.0, 0x0a1428, 0.75)
	if gain > 0.0:
		_draw_tank_bar(x, y, r, bottom, span, zoom, shown, after(gain), 7.0, GAIN_COLOR, 0.95)
	var flash: float = maxf(0.0, 1.0 - since_charge / 0.5) if since_charge < INF else 0.0
	_draw_tank_bar(x, y, r, bottom, span, zoom, 0.0, shown, 7.0 + 7.0 * flash, 0xffffff if flash > 0.4 else Reticle.PULL_COLOR, 1.0)


func _draw_tank_bar(x: float, y: float, r: float, bottom: float, span: float, zoom: float, from_v: float, to_v: float, width: float, color: int, alpha: float) -> void:
	if to_v - from_v < 0.01:
		return
	lines.line_style(width * zoom, color, alpha)
	lines.stroke_arc(x, y, r, bottom + span * from_v, bottom + span * to_v)
