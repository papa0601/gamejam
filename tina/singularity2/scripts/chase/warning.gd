class_name Warning
extends RefCounted

const RED: int = 0xff3b2e
const DASHES: int = 48
const DASH_SPAN: float = 1.6
const CLOSE_GAP: float = 330.0
const EDGE: float = 90.0

var scene: Node
var lines: Graphics2D
var edges: Graphics2D


func _init(game_scene: Node, lines_parent: Node, ui_parent: Node) -> void:
	scene = game_scene
	lines = Graphics2D.new()
	lines_parent.add_child(lines)
	edges = Graphics2D.new()
	edges.z_index = 800
	ui_parent.add_child(edges)


func draw_warning(chase: Chase, player: Player, view: Dictionary, project: Callable) -> void:
	lines.clear()
	var now: float = scene.wall_time
	var blink: float = 0.5 + 0.5 * sin(now * 11.0)
	if chase.swelling:
		_draw_reach(chase, view, project, now, blink)

	var gap: float = player.center_radius - chase.size
	var close: float = maxf(0.0, 1.0 - gap / CLOSE_GAP) if (chase.active and player.alive) else 0.0
	_draw_edges((0.35 + 0.45 * blink) if chase.warning > 0.0 else close * (0.35 + 0.35 * blink))


func _draw_reach(chase: Chase, view: Dictionary, project: Callable, now: float, blink: float) -> void:
	var half: float = (DASH_SPAN / float(DASHES)) * 0.3
	var view_angle: float = float(view["angle"])
	lines.line_style(4.0, RED, 0.45 + 0.55 * blink)
	for i in range(DASHES):
		var a: float = view_angle + ((float(i) + 0.5) / float(DASHES) - 0.5) * DASH_SPAN
		var from_p: Dictionary = project.call(a - half, chase.swell_to)
		var to_p: Dictionary = project.call(a + half, chase.swell_to)
		lines.line_between(float(from_p["x"]), float(from_p["y"]), float(to_p["x"]), float(to_p["y"]))

	var climb: float = fposmod(now * 0.9, 1.0)
	var radius: float = chase.size + (chase.swell_to - chase.size) * climb
	lines.line_style(5.0, RED, sin(climb * PI))
	var i: int = 3
	while i < DASHES:
		var a: float = view_angle + ((float(i) + 0.5) / float(DASHES) - 0.5) * DASH_SPAN
		var tip: Dictionary = project.call(a, radius + 22.0)
		for side in [-1.0, 1.0]:
			var foot: Dictionary = project.call(a + (side * 26.0) / radius, radius)
			lines.line_between(float(foot["x"]), float(foot["y"]), float(tip["x"]), float(tip["y"]))
		i += 6


func _draw_edges(strength: float) -> void:
	edges.clear()
	if strength <= 0.0:
		return
	var w: float = 960.0
	var h: float = 540.0
	var a: float = strength * 0.75
	edges.fill_gradient_rect(0.0, h - EDGE, w, EDGE, RED, 0.0, 0.0, a, a)
	edges.fill_gradient_rect(0.0, 0.0, EDGE, h, RED, a, 0.0, a, 0.0)
	edges.fill_gradient_rect(w - EDGE, 0.0, EDGE, h, RED, 0.0, a, 0.0, a)
