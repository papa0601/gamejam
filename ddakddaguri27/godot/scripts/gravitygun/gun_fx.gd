class_name GunFx
extends RefCounted

const THICK: float = 1.7
const FRAMES: int = 8
const LOOP_TIME: float = 0.08
const BURST_TIME: float = 0.055
const BEAM_HEIGHT: float = 12.0
const BEAM_MIDDLE: float = 5.0
const MUZZLE_SIZE: float = 24.0
const MUZZLE_ANCHOR: Vector2 = Vector2(7.0, 12.0)
const JAM_SHAKE: float = 3.0

var assets: AssetsData
var parent: Node
var beam: Sprite2D
var muzzle: Sprite2D
var field: Sprite2D
var bursts: Array[Dictionary] = []
var clock: float = 0.0


static func _key_of(part: String, style: String) -> String:
	return "gravity-%s" % part if style == "pull" else "gravity-%s-%s" % [part, style]


static func _style_of(pull: bool) -> String:
	return "pull" if pull else "push"


func _init(assets_ref: AssetsData, parent_node: Node) -> void:
	assets = assets_ref
	parent = parent_node

	beam = Sprite2D.new()
	beam.texture = assets.beam_frames[_key_of("beam", "pull")][0]
	beam.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	beam.region_enabled = true
	beam.region_rect = Rect2(0.0, 0.0, 32.0, BEAM_HEIGHT)
	beam.centered = false
	beam.offset = Vector2(0.0, -(BEAM_MIDDLE + 0.5))
	beam.visible = false
	parent.add_child(beam)

	muzzle = assets.make_sprite(_key_of("muzzle", "pull"), 0, MUZZLE_ANCHOR / MUZZLE_SIZE)
	muzzle.visible = false
	parent.add_child(muzzle)

	field = assets.make_sprite(_key_of("field", "pull"), 0, Vector2(0.5, 0.5))
	field.visible = false
	parent.add_child(field)


func reset() -> void:
	for b in bursts:
		var sp: Sprite2D = b["sprite"]
		if is_instance_valid(sp):
			sp.queue_free()
	bursts.clear()


func burst(kind: String, spot_cb: Callable, pull: bool) -> void:
	var sp: Sprite2D = assets.make_sprite(_key_of(kind, _style_of(pull)), 0, Vector2(0.5, 0.5))
	parent.add_child(sp)
	bursts.append({"sprite": sp, "spot": spot_cb, "time": 0.0})


func draw_fx(dt: float, link: Variant, zoom: float, project: Callable) -> void:
	clock += dt
	var has_link: bool = link != null
	beam.visible = has_link
	muzzle.visible = has_link
	field.visible = has_link
	if has_link:
		_draw_link(link, zoom)

	var kept: Array[Dictionary] = []
	for b in bursts:
		b["time"] = float(b["time"]) + dt
		var f_idx: int = int(floor(float(b["time"]) / BURST_TIME))
		var sp: Sprite2D = b["sprite"]
		if f_idx >= FRAMES:
			sp.queue_free()
			continue
		var spot: Dictionary = b["spot"].call()
		var pos: Dictionary = project.call(float(spot["angle"]), float(spot["radius"]))
		sp.position = Vector2(float(pos["x"]), float(pos["y"]))
		var sc: float = zoom * 1.5
		sp.scale = Vector2(sc, sc)
		sp.frame = f_idx
		kept.append(b)
	bursts = kept


func _draw_link(link: Dictionary, zoom: float) -> void:
	var from_p: Dictionary = link["from"]
	var to_p: Dictionary = link["to"]
	var pull: bool = bool(link["pull"])
	var held: bool = bool(link["held"])
	var power: float = float(link.get("power", 1.0))
	var jam: bool = bool(link.get("jam", false))

	var step_idx: int = int(floor(clock / LOOP_TIME)) % FRAMES
	var f_idx: int = step_idx if pull else (FRAMES - 1 - step_idx)
	var style: String = "jam" if jam else _style_of(pull)
	var fx: float = float(from_p["x"])
	var fy: float = float(from_p["y"])
	var tx: float = float(to_p["x"])
	var ty: float = float(to_p["y"])
	if jam:
		fx += (randf() * 2.0 - 1.0) * JAM_SHAKE * zoom
		fy += (randf() * 2.0 - 1.0) * JAM_SHAKE * zoom
		tx += (randf() * 2.0 - 1.0) * JAM_SHAKE * zoom
		ty += (randf() * 2.0 - 1.0) * JAM_SHAKE * zoom

	var aim: float = atan2(ty - fy, tx - fx)
	var length: float = sqrt(pow(tx - fx, 2.0) + pow(ty - fy, 2.0))
	var thick: float = zoom * THICK * (0.9 if jam else (0.5 + 0.5 * power))

	beam.modulate.a = (0.35 + 0.65 * randf()) if jam else (1.0 - (1.0 - power) * randf() * 0.8)
	beam.texture = assets.beam_frames[_key_of("beam", style)][f_idx]
	beam.position = Vector2(fx, fy)
	beam.rotation = aim
	beam.scale = Vector2(thick, thick)
	beam.region_rect = Rect2(0.0, 0.0, maxf(1.0, length / maxf(0.001, thick)), BEAM_HEIGHT)

	assets.set_sprite_frame(muzzle, _key_of("muzzle", style), f_idx, MUZZLE_ANCHOR / MUZZLE_SIZE)
	muzzle.position = Vector2(fx, fy)
	muzzle.rotation = aim
	muzzle.scale = Vector2(thick, thick)

	assets.set_sprite_frame(field, _key_of("field", style), f_idx, Vector2(0.5, 0.5))
	field.position = Vector2(tx, ty)
	var fsc: float = zoom * 1.5
	field.scale = Vector2(fsc, fsc)
	field.visible = held
