class_name ParticleSystem
extends Node2D

var kind: String = "jet"
var tex: Texture2D
var time_scale: float = 1.0
var frames: Array[int] = []
var frame_w: int = 16
var frame_h: int = 16
var hframes: int = 1
var hole_ref: Variant = null

# Particle entries: Array of Dictionaries
var _particles: Array[Dictionary] = []
var _emit_acc: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

const WARM_LIGHT: int = 0xff9a4a
const MID_LIGHT: int = 0xffd9a8
const COOL_LIGHT: int = 0xa9d4ff


func setup_dust(glow_tex: Texture2D, hole: Variant, add_mat: CanvasItemMaterial) -> void:
	kind = "dust"
	tex = glow_tex
	hole_ref = hole
	material = add_mat
	_rng.randomize()
	# Pre-warm 6 seconds (matching Phaser advance: 6000)
	var step: float = 0.045
	var t: float = 0.0
	while t < 6.0:
		step_particles(step)
		t += step


func setup_jet(glow_tex: Texture2D, add_mat: CanvasItemMaterial) -> void:
	kind = "jet"
	tex = glow_tex
	material = add_mat
	_rng.randomize()


func setup_sheet(sheet_tex: Texture2D, fw: int, fh: int, frame_list: Array[int], is_streaks: bool) -> void:
	kind = "streaks" if is_streaks else "sparks"
	tex = sheet_tex
	frame_w = fw
	frame_h = fh
	hframes = maxi(1, int(sheet_tex.get_width() / fw))
	frames = frame_list
	_rng.randomize()


func emit_at(x: float, y: float, count: int, fixed_rot: float = 0.0) -> void:
	if kind == "jet":
		for _i in range(count):
			var a: float = _rng.randf_range(0.0, TAU)
			var spd: float = _rng.randf_range(10.0, 50.0)
			_particles.append({
				"x": x, "y": y,
				"vx": cos(a) * spd, "vy": sin(a) * spd,
				"age": 0.0,
				"life": _rng.randf_range(0.16, 0.30),
				"scale0": 0.16, "scale1": 0.0,
				"alpha0": 0.8, "alpha1": 0.0,
				"color": Easing.hex_color(COOL_LIGHT),
				"rot": 0.0,
				"frame": 0,
			})
	elif kind == "sparks":
		for _i in range(count):
			var a: float = _rng.randf_range(0.0, TAU)
			var spd: float = _rng.randf_range(40.0, 280.0)
			_particles.append({
				"x": x, "y": y,
				"vx": cos(a) * spd, "vy": sin(a) * spd,
				"age": 0.0,
				"life": _rng.randf_range(0.30, 0.70),
				"scale0": PenroseTuning.EFFECT_SCALE,
				"scale1": 0.2 * PenroseTuning.EFFECT_SCALE,
				"alpha0": 1.0, "alpha1": 1.0,
				"color": Color.WHITE,
				"rot": _rng.randf_range(0.0, TAU),
				"frame": frames[_rng.randi() % frames.size()],
			})
	elif kind == "streaks":
		for _i in range(count):
			var a: float = _rng.randf_range(0.0, TAU)
			var spd: float = _rng.randf_range(0.0, 25.0)
			_particles.append({
				"x": x + _rng.randf_range(-14.0, 14.0),
				"y": y + _rng.randf_range(-14.0, 14.0),
				"vx": cos(a) * spd, "vy": sin(a) * spd,
				"age": 0.0,
				"life": _rng.randf_range(0.25, 0.50),
				"scale0": PenroseTuning.EFFECT_SCALE,
				"scale1": 0.4 * PenroseTuning.EFFECT_SCALE,
				"alpha0": 1.0, "alpha1": 0.0,
				"color": Color.WHITE,
				"rot": fixed_rot,
				"frame": frames[_rng.randi() % frames.size()],
			})
	queue_redraw()


func _spawn_dust() -> void:
	var hole_size: float = hole_ref.size if hole_ref != null else 310.0
	var angle: float = _rng.randf_range(0.0, TAU)
	var radius: float = hole_size + _rng.randf_range(140.0, 690.0)
	var sx: float = sin(angle) * radius
	var sy: float = -cos(angle) * radius
	var tints: Array[int] = [WARM_LIGHT, MID_LIGHT, COOL_LIGHT]
	var sc: float = _rng.randf_range(0.03, 0.08)
	_particles.append({
		"sx": sx, "sy": sy,
		"x": sx, "y": sy,
		"age": 0.0,
		"life": _rng.randf_range(5.0, 9.0),
		"scale": sc,
		"color": Easing.hex_color(tints[_rng.randi() % tints.size()]),
	})


func step_particles(dt: float) -> void:
	var scaled_dt: float = dt * time_scale
	if kind == "dust":
		_emit_acc += scaled_dt
		while _emit_acc >= 0.045:
			_emit_acc -= 0.045
			_spawn_dust()
		var hole_size: float = hole_ref.size if hole_ref != null else 310.0
		var hole_sq: float = hole_size * hole_size
		var i: int = _particles.size() - 1
		while i >= 0:
			var p: Dictionary = _particles[i]
			p["age"] = float(p["age"]) + scaled_dt
			var t: float = float(p["age"]) / float(p["life"])
			if t >= 1.0:
				_particles.remove_at(i)
				i -= 1
				continue
			var x: float = lerpf(float(p["sx"]), 0.0, t)
			var y: float = lerpf(float(p["sy"]), 0.0, t)
			if x * x + y * y <= hole_sq:
				_particles.remove_at(i)
				i -= 1
				continue
			p["x"] = x
			p["y"] = y
			i -= 1
		queue_redraw()
		return

	if _particles.is_empty():
		return
	var j: int = _particles.size() - 1
	while j >= 0:
		var p: Dictionary = _particles[j]
		p["age"] = float(p["age"]) + scaled_dt
		if float(p["age"]) >= float(p["life"]):
			_particles.remove_at(j)
			j -= 1
			continue
		p["x"] = float(p["x"]) + float(p["vx"]) * scaled_dt
		p["y"] = float(p["y"]) + float(p["vy"]) * scaled_dt
		j -= 1
	queue_redraw()


func _draw() -> void:
	if tex == null or _particles.is_empty():
		return
	if kind == "dust":
		var tw: float = float(tex.get_width())
		var th: float = float(tex.get_height())
		for p in _particles:
			var t: float = clampf(float(p["age"]) / float(p["life"]), 0.0, 1.0)
			var a: float = lerpf(0.0, 0.7, t * 2.0) if t < 0.5 else lerpf(0.7, 0.9, (t - 0.5) * 2.0)
			var col: Color = p["color"]
			col.a = a
			var sc: float = float(p["scale"])
			var w: float = tw * sc
			var h: float = th * sc
			draw_texture_rect(tex, Rect2(float(p["x"]) - w * 0.5, float(p["y"]) - h * 0.5, w, h), false, col)
		return

	if kind == "jet":
		var tw2: float = float(tex.get_width())
		var th2: float = float(tex.get_height())
		for p in _particles:
			var t: float = clampf(float(p["age"]) / float(p["life"]), 0.0, 1.0)
			var sc: float = lerpf(float(p["scale0"]), float(p["scale1"]), t)
			var col: Color = p["color"]
			col.a = lerpf(float(p["alpha0"]), float(p["alpha1"]), t)
			var w: float = tw2 * sc
			var h: float = th2 * sc
			draw_texture_rect(tex, Rect2(float(p["x"]) - w * 0.5, float(p["y"]) - h * 0.5, w, h), false, col)
		return

	# sparks / streaks spritesheet particles
	for p in _particles:
		var t: float = clampf(float(p["age"]) / float(p["life"]), 0.0, 1.0)
		var sc: float = lerpf(float(p["scale0"]), float(p["scale1"]), t)
		var col: Color = p["color"]
		col.a = lerpf(float(p["alpha0"]), float(p["alpha1"]), t)
		var fidx: int = int(p["frame"])
		var fx: int = (fidx % hframes) * frame_w
		var fy: int = int(fidx / hframes) * frame_h
		var src_rect: Rect2 = Rect2(fx, fy, frame_w, frame_h)
		draw_set_transform(Vector2(float(p["x"]), float(p["y"])), float(p["rot"]), Vector2(sc, sc))
		draw_texture_rect_region(tex, Rect2(-frame_w * 0.5, -frame_h * 0.5, frame_w, frame_h), src_rect, col)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
