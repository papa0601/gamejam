class_name GunMoment
extends RefCounted

const GLIDE_TURN: float = 0.12
const GLIDE_FADE: float = 0.985
const NEARLY_THERE: float = 50.0
const RETURN_SPEED: float = 90.0

var scene: Node
var spot: Dictionary
var target: GamePlatform
var anchor: Dictionary
var landing: Dictionary
var hover: Dictionary

var glow: Sprite2D
var lines: Graphics2D
var item: Sprite2D
var fx: GunFx
var sprite: GunSprite
var edge_blur: EdgeBlur

var state: String = "floating"
var time_in_state: float = 0.0
var time_scale: float = 1.0
var clock: float = 0.0
var aim_path: Variant = null
var place: Dictionary = {}
var pulled: float = 0.0
var blur: float = 0.0
var clicked: bool = false
var pressed: bool = false
var mouse_moved: bool = false
var reticle: Variant = null
var missed: float = INF
var linked: bool = false
var from_pos: Dictionary = {}
var share: float = 1.0
var on_target: bool = false
var link_draw: Variant = null


static func _angle_to(from_p: Dictionary, to_p: Dictionary) -> float:
	return atan2(float(to_p["y"]) - float(from_p["y"]), float(to_p["x"]) - float(from_p["x"]))


static func _distance_between(a: Dictionary, b: Dictionary) -> float:
	var ar: float = float(a["radius"])
	var dx: float = 2.0 * ar * sin((float(a["angle"]) - float(b["angle"])) * 0.5)
	var dy: float = ar - float(b["radius"])
	return sqrt(dx * dx + dy * dy)


static func _move_toward(it: Dictionary, goal: Dictionary, step_d: float) -> void:
	var dist: float = _distance_between(it, goal)
	var t: float = step_d / dist if dist > step_d else 1.0
	it["angle"] = float(it["angle"]) + (float(goal["angle"]) - float(it["angle"])) * t
	it["radius"] = float(it["radius"]) + (float(goal["radius"]) - float(it["radius"])) * t


static func _attract(it: Dictionary, hand: Dictionary, dt: float) -> float:
	var near: float = 1.0 - _distance_between(it, hand) / OpeningTuning.MAGNET_RANGE
	if near <= 0.0:
		return 0.0
	_move_toward(it, hand, OpeningTuning.MAGNET_SPEED * (0.4 + 0.6 * near) * dt)
	return near


func _init(game_scene: Node, parent_node: Node, gun_spot: Dictionary, gun_target: GamePlatform) -> void:
	scene = game_scene
	spot = gun_spot.duplicate()
	target = gun_target
	var edge: float = 1.0 / target.radius
	anchor = {"angle": target.start + 16.0 * edge, "radius": target.radius - 5.0}
	landing = {"angle": target.start + 60.0 * edge, "radius": target.radius + 4.0}
	hover = {"angle": target.start - OpeningTuning.GLIDE_SHORT * edge, "radius": target.radius - 10.0}

	glow = scene.assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
	glow.modulate = Easing.hex_color(Reticle.PULL_COLOR)
	parent_node.add_child(glow)
	lines = Graphics2D.new()
	parent_node.add_child(lines)
	item = scene.assets.make_sprite("gravity-item", 0, Vector2(0.5, 0.5))
	parent_node.add_child(item)
	fx = GunFx.new(scene.assets, parent_node)
	sprite = GunSprite.new(scene.assets, parent_node)
	edge_blur = EdgeBlur.new(scene)
	reset()


func on_pointer_move() -> void:
	mouse_moved = true


func on_left_down() -> void:
	mouse_moved = true
	clicked = true
	pressed = true


func reset() -> void:
	enter("floating")
	time_scale = 1.0
	clock = 0.0
	aim_path = null
	place = spot.duplicate()
	pulled = 0.0
	blur = 0.0
	edge_blur.set_blur(0.0)
	fx.reset()


func enter(new_state: String) -> void:
	state = new_state
	time_in_state = 0.0
	clicked = false
	pressed = false
	mouse_moved = false
	reticle = null
	missed = INF
	if DisplayServer.get_name() != "headless":
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE if new_state == "floating" else Input.MOUSE_MODE_HIDDEN)


var busy: bool:
	get:
		return state == "offered" or state == "firing" or state == "pulling"

var view_reach: float:
	get:
		return target.radius + 60.0 if busy else 0.0

var prompting: bool:
	get:
		return state == "offered" and time_in_state > OpeningTuning.LINK_DELAY + OpeningTuning.LINK_TIME + OpeningTuning.PROMPT_DELAY


func foresee() -> Callable:
	if state != "floating":
		return func(_a: float, _r: float, _dt: float) -> bool:
			return false
	var it: Dictionary = place.duplicate()
	return func(a: float, r: float, dt: float) -> bool:
		var h: Dictionary = {"angle": a, "radius": r}
		_attract(it, h, dt)
		return _distance_between(it, h) <= OpeningTuning.CATCH_DISTANCE


func step(dt: float, player: Player) -> bool:
	time_in_state += PolarPhysics.STEP
	if state == "floating":
		_float_step(dt, player)
	elif state == "offered":
		if player.alive:
			_slow_step(player)
	elif state == "firing":
		if not _holding:
			_let_go(player)
		elif time_in_state >= OpeningTuning.FIRE_TIME:
			_bite(player)
	elif state == "pulling":
		if _holding:
			_pull_step(player)
		else:
			_let_go(player)
	return state == "pulling"


var _holding: bool:
	get:
		return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func _float_step(dt: float, player: Player) -> void:
	var hand: Dictionary = {"angle": player.angle_around, "radius": player.center_radius}
	pulled = _attract(place, hand, dt) if player.alive else 0.0
	if pulled == 0.0:
		_move_toward(place, spot, RETURN_SPEED * dt)
	elif _distance_between(place, hand) <= OpeningTuning.CATCH_DISTANCE:
		_catch(player)


func _catch(player: Player) -> void:
	enter("offered")
	linked = false
	player.glide = OpeningTuning.GLIDE_GRAVITY
	player.flip_h = false
	scene.sound.play_tone("sine", 0.35, 520.0, 780.0, 0.07)


func _slow_step(player: Player) -> void:
	if time_in_state < OpeningTuning.SLOW_IN_TIME:
		_glide_step(player)
	else:
		player.speed_around *= GLIDE_FADE
		player.fall_speed *= GLIDE_FADE
	time_scale = lerpf(1.0, OpeningTuning.SLOW_SCALE, Easing.sine_in_out(clampf(time_in_state / OpeningTuning.SLOW_IN_TIME, 0.0, 1.0)))
	if not linked and time_in_state >= OpeningTuning.LINK_DELAY:
		scene.sound.play_tone("triangle", 0.12, 900.0, 1400.0, 0.05)
	linked = time_in_state >= OpeningTuning.LINK_DELAY


func _glide_step(player: Player) -> void:
	var left: float = (OpeningTuning.SLOW_IN_TIME - time_in_state) * 0.5 + 0.05
	var around: float = ((float(hover["angle"]) - player.angle_around) * float(hover["radius"])) / left
	var out: float = (float(hover["radius"]) - player.radius) / left
	var mag: float = sqrt(around * around + out * out)
	var fit: float = minf(1.0, OpeningTuning.GLIDE_SPEED / (mag if mag > 0.0 else 1.0))
	player.speed_around = lerpf(player.speed_around, around * fit, GLIDE_TURN)
	player.fall_speed = lerpf(player.fall_speed, -out * fit, GLIDE_TURN)


func _fire() -> void:
	enter("firing")
	scene.sound.play_tone("square", 0.12, 300.0, 900.0, 0.06)


func _bite(player: Player) -> void:
	enter("pulling")
	time_scale = 1.0
	player.glide = null
	from_pos = {"angle": player.angle_around, "radius": player.radius}
	var whole: float = target.start - float(spot["angle"])
	share = clampf((float(landing["angle"]) - player.angle_around) / whole, 0.35, 1.0)
	fx.burst("lock", func() -> Dictionary: return anchor, true)
	scene.shake_camera(0.14, 0.005)
	scene.sound.play_tone("triangle", OpeningTuning.PULL_TIME * share, 180.0, 720.0, 0.14)


func _pull_step(player: Player) -> void:
	var t: float = clampf(time_in_state / (OpeningTuning.PULL_TIME * share), 0.0, 1.0)
	var along: float = Easing.cubic_in(t) * 0.6 + t * 0.4
	var arc: float = OpeningTuning.PULL_ARC * share * sin(PI * along)
	player.angle_around = lerpf(float(from_pos["angle"]), float(landing["angle"]), along)
	player.radius = lerpf(float(from_pos["radius"]), float(landing["radius"]), along) + arc
	player.grounded = false
	player.fall_speed = -300.0
	if t >= 1.0:
		_arrive(player)


func _arrive(player: Player) -> void:
	fx.burst("release", func() -> Dictionary: return anchor, true)
	player.speed_around = 150.0
	player.fall_speed = 200.0
	player.peak = player.radius
	enter("done")
	scene.shake_camera(0.16, 0.006)
	scene.sound.play_tone("sine", 0.22, 160.0, 50.0, 0.25)


func _let_go(player: Player) -> void:
	var left: float = (float(landing["angle"]) - player.angle_around) * float(landing["radius"])
	if left < NEARLY_THERE:
		_arrive(player)
		return
	enter("offered")
	time_in_state = OpeningTuning.LINK_DELAY + OpeningTuning.LINK_TIME + OpeningTuning.PROMPT_DELAY
	linked = true
	player.glide = OpeningTuning.GLIDE_GRAVITY
	player.speed_around = 0.0
	player.fall_speed = -60.0
	scene.sound.play_tone("sine", 0.2, 420.0, 260.0, 0.06)


func draw_moment(dt: float, player: Player, zoom: float, project: Callable) -> void:
	clock += dt
	lines.clear()
	missed += dt
	var is_floating: bool = state == "floating"
	item.visible = is_floating
	glow.visible = is_floating or state == "offered"
	var aiming: bool = busy and player.alive
	sprite.set_visible(aiming)
	link_draw = null
	if is_floating:
		_draw_item(zoom, project)
	elif aiming:
		_draw_gun(player, zoom, project)
	fx.draw_fx(dt, link_draw, zoom, project)
	_draw_blur(dt, player, project)


func _draw_blur(dt: float, player: Player, project: Callable) -> void:
	var change: float = dt / OpeningTuning.BLUR_IN_TIME if state == "offered" else -dt / OpeningTuning.BLUR_OUT_TIME
	blur = clampf(blur + change, 0.0, 1.0)
	edge_blur.set_blur(
		Easing.sine_in_out(blur),
		project.call(player.angle_around, player.center_radius),
		project.call(float(anchor["angle"]), float(anchor["radius"]))
	)


func _draw_item(zoom: float, project: Callable) -> void:
	var at: Dictionary = project.call(float(place["angle"]), float(place["radius"]) + 5.0 * sin(clock * 2.2) * (1.0 - pulled))
	var shiver: float = 1.0 + 2.5 * pulled if pulled > 0.0 else 0.0
	var x: float = float(at["x"]) + shiver * sin(clock * 95.0)
	var y: float = float(at["y"]) + shiver * sin(clock * 120.0 + 1.0)
	var size: float = (150.0 + 25.0 * sin(clock * 3.0) + 150.0 * pulled) * zoom
	var lean: float = float(at["lean"]) - 0.25 + 0.05 * shiver * sin(clock * 80.0)
	item.position = Vector2(x, y)
	item.rotation = lean
	var isc: float = zoom * (0.62 + 0.08 * pulled)
	item.scale = Vector2(isc, isc)
	glow.position = Vector2(x, y)
	scene.assets.set_glow_size(glow, size, size)
	glow.modulate.a = 0.75 + 0.25 * pulled


func _draw_gun(player: Player, zoom: float, project: Callable) -> void:
	var hand: Dictionary = project.call(player.angle_around, player.radius + GunSprite.HAND_HEIGHT)
	var anc: Dictionary = project.call(float(anchor["angle"]), float(anchor["radius"]))
	glow.position = Vector2(float(hand["x"]), float(hand["y"]))
	scene.assets.set_glow_size(glow, 190.0 * zoom, 190.0 * zoom)
	glow.modulate.a = 0.5
	var aim: float = _take_aim(hand, project) if state == "offered" else _angle_to(hand, anc)
	var muzzle: Dictionary = sprite.aim(hand, zoom, aim)
	sprite.set_active(state != "offered")
	if state == "offered":
		_draw_link(muzzle, anc, zoom)
		return
	var reach: float = clampf(time_in_state / OpeningTuning.FIRE_TIME, 0.0, 1.0) if state == "firing" else 1.0
	var tip: Dictionary = {"x": lerpf(float(muzzle["x"]), float(anc["x"]), reach), "y": lerpf(float(muzzle["y"]), float(anc["y"]), reach)}
	link_draw = {"from": muzzle, "to": tip, "pull": true, "held": reach >= 1.0}


func _take_aim(hand: Dictionary, project: Callable) -> float:
	var spots: Array[float] = [float(anchor["angle"]), (float(anchor["angle"]) + target.end) * 0.5, target.end]
	var targets: Array[float] = []
	for a in spots:
		targets.append(_angle_to(hand, project.call(a, float(anchor["radius"]))))
	var m_vec: Vector2 = scene.get_mouse_world()
	var mouse: Dictionary = {"x": m_vec.x, "y": m_vec.y}
	reticle = mouse if mouse_moved else null
	var aim: float = _angle_to(hand, mouse) if mouse_moved else targets[0]
	var off: float = INF
	for ta in targets:
		off = minf(off, absf(Easing.wrap_angle(aim - ta)))
	on_target = off <= deg_to_rad(OpeningTuning.AIM_SLACK)

	var ready: bool = time_in_state >= OpeningTuning.LINK_DELAY + OpeningTuning.LINK_TIME
	if ready and pressed and _holding and on_target:
		_fire()
	elif ready and clicked and not on_target:
		_miss()
	clicked = false
	return aim


func _miss() -> void:
	missed = 0.0
	scene.sound.play_tone("square", 0.08, 160.0, 110.0, 0.04)


func _draw_link(from_p: Dictionary, to_p: Dictionary, zoom: float) -> void:
	var since: float = time_in_state - OpeningTuning.LINK_DELAY if state == "offered" else INF
	if since <= 0.0:
		return
	var reach: float = Easing.cubic_out(clampf(since / OpeningTuning.LINK_TIME, 0.0, 1.0)) if since < INF else 1.0
	var fx: float = float(from_p["x"])
	var fy: float = float(from_p["y"])
	var tx: float = float(to_p["x"])
	var ty: float = float(to_p["y"])
	var length: float = sqrt(pow(tx - fx, 2.0) + pow(ty - fy, 2.0))
	var gap: float = 13.0
	lines.fill_style(Reticle.PULL_COLOR, 1.0)
	var along: float = fposmod(clock * 60.0, gap)
	while along < length * reach and length > 0.001:
		var t: float = along / length
		lines.fill_circle(lerpf(fx, tx, t), lerpf(fy, ty, t), 2.6)
		along += gap
	if reach < 1.0:
		return

	var settle: float = Easing.back_out(clampf((since - OpeningTuning.LINK_TIME) / 0.25, 0.0, 1.0)) if since < INF else 1.0
	var shake: float = 9.0 * sin(missed * 60.0) * (1.0 - missed / 0.3) if missed < 0.3 else 0.0
	var aimed: bool = reticle != null and on_target
	aim_path = {
		"from": to_p if aimed else {"x": fx + 10.0, "y": fy + 30.0 * zoom},
		"to": to_p,
	}
	if reticle != null:
		var pulse: float = fposmod(clock * 1.2, 1.0)
		lines.line_style(3.0, Reticle.PULL_COLOR, 1.0 - pulse).stroke_circle(tx, ty, 12.0 + 22.0 * pulse)
	var rx: float = float(reticle["x"]) if reticle != null else tx
	var ry: float = float(reticle["y"]) if reticle != null else ty
	Reticle.draw_reticle(lines, rx + shake, ry, lerpf(48.0, 17.0, settle), 0xffffff if on_target else Reticle.PULL_COLOR)
