class_name Opening
extends RefCounted

const PROMPT_CLOSENESS: float = 0.6
const PENROSE_COLOR: int = 0xd9ccff
const AHEAD: float = 255.0 * PI / 180.0
const GUN_COLOR: int = 0x34e9ed

var scene: Node
var rings: Rings
var wreck: GamePlatform
var gun_platform: GamePlatform
var pickup: GunMoment
var prompt: KeyPrompt
var hold_prompt: KeyPrompt
var before_ledge: GamePlatform
var cursor: CursorDemo

var any_key: bool = false
var checkpoint: GamePlatform
var waking: Variant = 0.0
var climbed: bool = false
var learned: bool = false
var sinking: float = 0.0


func _init(game_scene: Node, parent_node: Node, rings_ref: Rings) -> void:
	scene = game_scene
	rings = rings_ref
	wreck = rings.find_platform("wreck")
	gun_platform = rings.find_platform("beyond")
	pickup = GunMoment.new(scene, parent_node, rings.gun_spot, gun_platform)
	prompt = KeyPrompt.new(scene.assets, parent_node)
	hold_prompt = KeyPrompt.new(scene.assets, parent_node, "", true)
	before_ledge = rings.find_platform("stepA2")
	cursor = CursorDemo.new(parent_node)
	begin()


func on_any_key_down() -> void:
	any_key = true


func begin() -> void:
	checkpoint = wreck
	Flight.rest = null
	waking = 0.0
	climbed = false
	learned = false
	pickup.reset()


func get_passed() -> Array[GamePlatform]:
	var idx: int = rings.platforms.find(checkpoint)
	var out: Array[GamePlatform] = []
	for i in range(maxi(0, idx)):
		out.append(rings.platforms[i])
	return out


func reveal() -> void:
	if scene.act2.active:
		scene.act2.reveal()
		return
	var reached: int = rings.platforms.find(checkpoint)
	for i in range(reached + 1, rings.platforms.size()):
		var platform: GamePlatform = rings.platforms[i]
		if platform.act != 1:
			platform.vanish()
			continue
		var open: bool = platform.fork == checkpoint.name and (not platform.secret or scene.lab.found)
		var close: bool = float(platform.home["angle"]) - float(checkpoint.home["angle"]) < AHEAD and (not platform.veiled or scene.lab.opened)
		var near: bool = open if platform.fork != null else close
		if near and platform.radius == INF:
			platform.reset()
		elif not near:
			platform.vanish()


func get_start() -> Dictionary:
	if checkpoint.name == Flight.PORT and Flight.rest != null:
		return {"angle": float(Flight.rest.home["angle"]), "radius": float(Flight.rest.home["radius"])}
	var home: Dictionary = checkpoint.home
	var along: float = 0.0 if checkpoint == wreck else (-0.42 if checkpoint.shelter != null else -0.2)
	return {
		"angle": float(home["angle"]) + (along * checkpoint.length) / float(home["radius"]),
		"radius": float(home["radius"]),
	}


func restart(player: Player) -> void:
	for platform in rings.platforms:
		platform.reset()
	if scene.act2.active:
		wreck.vanish()
		reveal()
		var st2: Dictionary = get_start()
		player.radius = float(st2["radius"])
		player.peak = float(st2["radius"])
		any_key = false
		waking = null
		return
	for passed_p in get_passed():
		passed_p.vanish()
	reveal()
	if checkpoint == wreck:
		sinking = 0.0
	else:
		wreck.vanish()
	if pickup.state != "done":
		pickup.reset()
	var st: Dictionary = get_start()
	player.radius = float(st["radius"])
	player.peak = float(st["radius"])
	any_key = false
	if waking == null or float(waking) != 0.0:
		return
	player.tilt = -PI * 0.5
	if scene.title.shown:
		return
	scene.play_wake_camera(OpeningTuning.WAKE_ZOOM)


var time_scale: float:
	get:
		return pickup.time_scale


func step(dt: float, player: Player) -> bool:
	_wake(player)
	_sink(dt)
	var carried: bool = pickup.step(dt, player)
	player.locked = waking != null or pickup.busy

	var platform: GamePlatform = player.standing_on if player.grounded else null
	if scene.act2.active:
		if platform != null and platform.hub and platform != checkpoint and platform.collapsing == 0.0:
			checkpoint = platform
		return carried
	if platform != null:
		var p_idx: int = rings.platforms.find(platform)
		var b_idx: int = rings.platforms.find(before_ledge)
		if p_idx > b_idx:
			climbed = true
		var cp_idx: int = rings.platforms.find(checkpoint)
		if platform.weight != "light" and not platform.stone and p_idx > cp_idx:
			move_on(platform)
	return carried


func move_on(platform: GamePlatform) -> void:
	checkpoint = platform
	learned = true
	for passed_p in get_passed():
		passed_p.collapse()
	reveal()


func _wake(player: Player) -> void:
	player.tilt = 0.0
	if waking == null:
		return
	var w: float = float(waking) + PolarPhysics.STEP
	if any_key and w > 0.5:
		w = maxf(w, OpeningTuning.LIE_TIME)
	waking = w
	var up: float = clampf((w - OpeningTuning.LIE_TIME) / OpeningTuning.RISE_TIME, 0.0, 1.0)
	player.tilt = lerpf(-PI * 0.5, 0.0, Easing.back_out(up))
	player.crouching = up > 0.0 and up < 1.0
	if up >= 1.0:
		waking = null


func _sink(dt: float) -> void:
	if waking != null or wreck.radius == INF:
		return
	sinking += dt
	var t: float = sinking
	var r: float = float(wreck.home["radius"]) - OpeningTuning.SINK_SPEED * (t + (t * t * t) / (3.0 * OpeningTuning.SINK_RAMP * OpeningTuning.SINK_RAMP))
	var gone: bool = r <= 270.0 or pickup.state != "floating"
	wreck.radius = INF if gone else r
	wreck.radius_before = wreck.radius


func draw_opening(dt: float, player: Player, booster: Booster, zoom: float, project: Callable) -> void:
	pickup.draw_moment(dt, player, zoom, project)
	cursor.draw_demo(dt, pickup.aim_path if (player.alive and pickup.prompting) else null, GUN_COLOR)
	var teach: bool = not learned and booster.preview != null and booster.closeness(player) > PROMPT_CLOSENESS
	var beside: Dictionary = project.call(player.angle_around, player.center_radius)
	prompt.draw_prompt(dt, {"x": float(beside["x"]) + 84.0 * zoom, "y": float(beside["y"]) - 8.0} if teach else null, PENROSE_COLOR)
	var high: bool = not climbed and player.grounded and player.standing_on == before_ledge and player.alive
	hold_prompt.draw_prompt(dt, {"x": float(beside["x"]), "y": float(beside["y"]) - 64.0 * zoom} if high else null, GUN_COLOR)
