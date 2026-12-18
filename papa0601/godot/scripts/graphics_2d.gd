class_name Graphics2D
extends Node2D

var _cmds: Array[Array] = []
var _line_width: float = 1.0
var _line_color: Color = Color.WHITE
var _fill_color: Color = Color.WHITE


func set_additive(enabled: bool) -> void:
	if enabled:
		var mat: CanvasItemMaterial = CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat
	else:
		material = null


func clear() -> void:
	if _cmds.size() > 0:
		_cmds.clear()
		queue_redraw()


func line_style(width: float, hex: int, alpha: float = 1.0) -> Graphics2D:
	_line_width = maxf(0.5, width)
	_line_color = Easing.hex_color(hex, clampf(alpha, 0.0, 1.0))
	return self


func fill_style(hex: int, alpha: float = 1.0) -> Graphics2D:
	_fill_color = Easing.hex_color(hex, clampf(alpha, 0.0, 1.0))
	return self


func line_between(x1: float, y1: float, x2: float, y2: float) -> Graphics2D:
	_cmds.append([0, Vector2(x1, y1), Vector2(x2, y2), _line_color, _line_width])
	queue_redraw()
	return self


func stroke_points(points: Array, closed: bool = false) -> Graphics2D:
	if points.size() < 2:
		return self
	var packed: PackedVector2Array = PackedVector2Array()
	packed.resize(points.size() + (1 if closed else 0))
	for i in range(points.size()):
		var pt: Variant = points[i]
		if pt is Vector2:
			packed[i] = pt
		else:
			packed[i] = Vector2(float(pt["x"]), float(pt["y"]))
	if closed:
		packed[points.size()] = packed[0]
	_cmds.append([1, packed, _line_color, _line_width])
	queue_redraw()
	return self


func fill_points(points: Array) -> Graphics2D:
	if points.size() < 3:
		return self
	var packed: PackedVector2Array = PackedVector2Array()
	packed.resize(points.size())
	for i in range(points.size()):
		var pt: Variant = points[i]
		if pt is Vector2:
			packed[i] = pt
		else:
			packed[i] = Vector2(float(pt["x"]), float(pt["y"]))
	_cmds.append([2, packed, _fill_color])
	queue_redraw()
	return self


func stroke_circle(x: float, y: float, r: float) -> Graphics2D:
	if r <= 0.0:
		return self
	_cmds.append([3, Vector2(x, y), r, _line_color, _line_width])
	queue_redraw()
	return self


func fill_circle(x: float, y: float, r: float) -> Graphics2D:
	if r <= 0.0:
		return self
	_cmds.append([4, Vector2(x, y), r, _fill_color])
	queue_redraw()
	return self


func stroke_ellipse(x: float, y: float, w: float, h: float) -> Graphics2D:
	var rx: float = w * 0.5
	var ry: float = h * 0.5
	if rx <= 0.0 or ry <= 0.0:
		return self
	var segs: int = 48
	var packed: PackedVector2Array = PackedVector2Array()
	packed.resize(segs + 1)
	for i in range(segs + 1):
		var a: float = (float(i) / float(segs)) * TAU
		packed[i] = Vector2(x + cos(a) * rx, y + sin(a) * ry)
	_cmds.append([1, packed, _line_color, _line_width])
	queue_redraw()
	return self


func stroke_rect(x: float, y: float, w: float, h: float) -> Graphics2D:
	_cmds.append([5, Rect2(x, y, w, h), _line_color, _line_width])
	queue_redraw()
	return self


func fill_rect(x: float, y: float, w: float, h: float) -> Graphics2D:
	_cmds.append([6, Rect2(x, y, w, h), _fill_color])
	queue_redraw()
	return self


func fill_triangle(x1: float, y1: float, x2: float, y2: float, x3: float, y3: float) -> Graphics2D:
	var packed: PackedVector2Array = PackedVector2Array([Vector2(x1, y1), Vector2(x2, y2), Vector2(x3, y3)])
	_cmds.append([2, packed, _fill_color])
	queue_redraw()
	return self


func stroke_arc(x: float, y: float, r: float, start_angle: float, end_angle: float) -> Graphics2D:
	if r <= 0.0 or absf(end_angle - start_angle) < 0.0001:
		return self
	_cmds.append([7, Vector2(x, y), r, start_angle, end_angle, _line_color, _line_width])
	queue_redraw()
	return self


func fill_gradient_rect(x: float, y: float, w: float, h: float, hex: int, a_tl: float, a_tr: float, a_bl: float, a_br: float) -> Graphics2D:
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(x, y),
		Vector2(x + w, y),
		Vector2(x + w, y + h),
		Vector2(x, y + h),
	])
	var cols: PackedColorArray = PackedColorArray([
		Easing.hex_color(hex, clampf(a_tl, 0.0, 1.0)),
		Easing.hex_color(hex, clampf(a_tr, 0.0, 1.0)),
		Easing.hex_color(hex, clampf(a_br, 0.0, 1.0)),
		Easing.hex_color(hex, clampf(a_bl, 0.0, 1.0)),
	])
	_cmds.append([8, pts, cols])
	queue_redraw()
	return self


func _draw() -> void:
	for cmd in _cmds:
		match int(cmd[0]):
			0:
				draw_line(cmd[1], cmd[2], cmd[3], cmd[4], true)
			1:
				draw_polyline(cmd[1], cmd[2], cmd[3], true)
			2:
				draw_colored_polygon(cmd[1], cmd[2])
			3:
				var r: float = cmd[2]
				var segs: int = clampi(int(ceil(r * 0.8)) + 16, 20, 128)
				draw_arc(cmd[1], r, 0.0, TAU, segs, cmd[3], cmd[4], true)
			4:
				draw_circle(cmd[1], cmd[2], cmd[3])
			5:
				draw_rect(cmd[1], cmd[2], false, cmd[3], true)
			6:
				draw_rect(cmd[1], cmd[2], true)
			7:
				var r_a: float = cmd[2]
				var a0: float = cmd[3]
				var a1: float = cmd[4]
				var span: float = absf(a1 - a0)
				var segs_a: int = clampi(int(ceil(span * maxf(10.0, r_a * 0.25))), 8, 96)
				draw_arc(cmd[1], r_a, a0, a1, segs_a, cmd[5], cmd[6], true)
			8:
				draw_polygon(cmd[1], cmd[2])
