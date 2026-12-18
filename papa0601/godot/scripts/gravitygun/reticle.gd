class_name Reticle
extends RefCounted

const PULL_COLOR: int = 0x34e9ed
const PUSH_COLOR: int = 0xffa45c
const INK: int = 0x0e1f3e

static func draw_reticle(graphics: Graphics2D, x: float, y: float, size: float, color: int) -> void:
	for pair in [[6.0, INK], [2.5, color]]:
		var w: float = float(pair[0])
		var tint: int = int(pair[1])
		graphics.line_style(w, tint, 1.0).stroke_circle(x, y, size)
		for dir in [[1.0, 0.0], [-1.0, 0.0], [0.0, 1.0], [0.0, -1.0]]:
			var dx: float = float(dir[0])
			var dy: float = float(dir[1])
			var near: float = size * 0.4
			var far: float = size * 1.6
			graphics.line_between(x + dx * near, y + dy * near, x + dx * far, y + dy * far)
	graphics.fill_style(color, 1.0).fill_circle(x, y, 2.0)
