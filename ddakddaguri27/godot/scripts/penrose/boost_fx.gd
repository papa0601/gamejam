class_name BoostFx
extends RefCounted

const CHARGE_FRAMES: int = 6
const BURST_FRAMES: int = 6
const BURST_FRAME_TIME: float = 0.055

const FLASH_TIME: float = 0.55
const WAVE_TIME: float = 0.7
const WAVE_SIZE: float = 240.0
const TRAIL_TIME: float = 0.75
const GHOST_EVERY: float = 0.04
const GHOST_LIFE: float = 0.38
const GHOSTS: int = 10
const HOT: int = 0xffd9a8
const VIOLET: int = 0xa98bff

var assets: AssetsData
var charge: Sprite2D
var burst: Sprite2D
var halo: Sprite2D
var core: Sprite2D
var shock: Graphics2D
var ghosts: Array[Sprite2D] = []

var charge_time: float = 0.0
var burst_time: float = INF
var power_val: float = 0.0
var flare: float = 0.0
var next_ghost: float = 0.0


func _init(assets_ref: AssetsData, layer: Node2D, behind: Node2D) -> void:
	assets = assets_ref
	charge = assets.make_sprite("penrose-rings", 0)
	charge.visible = false
	burst = assets.make_sprite("penrose-rings", CHARGE_FRAMES)
	burst.visible = false
	halo = assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
	halo.modulate = Easing.hex_color(VIOLET)
	core = assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
	core.modulate = Easing.hex_color(HOT)
	shock = Graphics2D.new()
	shock.set_additive(true)
	behind.add_child(halo)
	behind.add_child(shock)

	for _i in range(GHOSTS):
		var g: Sprite2D = assets.make_sprite("jump", 0, Vector2(0.5, Player.FEET), true)
		g.modulate = Easing.hex_color(VIOLET, 0.0)
		layer.add_child(g)
		ghosts.append(g)
	layer.add_child(core)
	layer.add_child(charge)
	layer.add_child(burst)
	reset()


func reset() -> void:
	charge_time = 0.0
	burst_time = INF
	power_val = 0.0
	flare = 0.0
	next_ghost = 0.0
	for g in ghosts:
		g.modulate.a = 0.0


func play(boost: Dictionary, player: Player) -> void:
	if boost["kind"] != "penrose":
		return
	burst_time = 0.0
	power_val = float(boost["power"])
	next_ghost = 0.0
	for part in [burst, halo, core, shock]:
		_place(part, player.angle_around, player.radius)
	var sc: float = PenroseTuning.EFFECT_SCALE * (1.3 + 1.5 * power_val)
	burst.scale = Vector2(sc, sc)


func draw_fx(dt: float, booster: Booster, player: Player, shape: Vector2) -> void:
	var h: float = booster.heat(player) if booster.preview != null else 0.0
	charge_time += dt * (8.0 + 16.0 * h)
	charge.visible = h > 0.0
	if charge.visible:
		charge.frame = int(floor(charge_time)) % CHARGE_FRAMES
	var c_sc: float = PenroseTuning.EFFECT_SCALE * (1.25 - 0.25 * h)
	charge.scale = Vector2(c_sc, c_sc)
	charge.modulate.a = minf(1.0, 0.3 + h)
	_place(charge, player.angle_around, player.center_radius)

	burst_time += dt
	var f_idx: int = int(floor(burst_time / BURST_FRAME_TIME)) if burst_time < INF else BURST_FRAMES
	burst.visible = f_idx < BURST_FRAMES
	if burst.visible:
		burst.frame = CHARGE_FRAMES + f_idx

	_draw_flash()
	_draw_trail(dt, player, shape)


func _draw_flash() -> void:
	var left: float = maxf(0.0, 1.0 - burst_time / FLASH_TIME) if burst_time < INF else 0.0
	flare = power_val * left
	var grow: float = 1.0 + 0.6 * (1.0 - left)
	var c_sz: float = (90.0 + 170.0 * power_val) * grow
	assets.set_glow_size(core, c_sz, c_sz)
	core.modulate.a = left * left
	assets.set_glow_size(halo, (260.0 + 460.0 * power_val) * grow, (180.0 + 300.0 * power_val) * grow)
	halo.modulate.a = 0.75 * left * power_val

	shock.clear()
	var t: float = burst_time / WAVE_TIME if burst_time < INF else 1.0
	if t >= 1.0:
		return
	var spread: float = 1.0 - pow(1.0 - t, 3.0)
	for entry in [[1.0, VIOLET, 5.0], [0.72, HOT, 2.5]]:
		var sz: float = WAVE_SIZE * (0.4 + 0.9 * power_val) * spread * float(entry[0])
		shock.line_style(float(entry[2]) * (1.0 - t), int(entry[1]), 0.9 * (1.0 - t) * power_val)
		shock.stroke_ellipse(0.0, 0.0, sz * 2.0, sz * 1.2)


func _draw_trail(dt: float, player: Player, shape: Vector2) -> void:
	for g in ghosts:
		g.modulate.a = maxf(0.0, g.modulate.a - (dt / GHOST_LIFE) * 0.6)
	next_ghost -= dt
	if burst_time > TRAIL_TIME * (0.4 + 0.6 * power_val) or next_ghost > 0.0 or not player.alive or player.grounded:
		return
	next_ghost = GHOST_EVERY
	var ghost: Sprite2D = ghosts.pop_front()
	ghosts.append(ghost)
	_place(ghost, player.angle_around, player.radius)
	assets.set_sprite_frame(ghost, player.current_sheet, player.current_frame, Vector2(0.5, Player.FEET))
	ghost.flip_h = player.flip_h
	ghost.scale = Vector2(Player.PLAYER_SCALE * shape.x, Player.PLAYER_SCALE * shape.y)
	ghost.modulate = Easing.hex_color(VIOLET, 0.6 * (0.4 + 0.6 * power_val))


func _place(part: Node2D, angle: float, r: float) -> void:
	part.position = Vector2(sin(angle) * r, -cos(angle) * r)
	part.rotation = angle
