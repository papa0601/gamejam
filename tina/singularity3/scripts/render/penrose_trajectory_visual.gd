extends Node2D

const COLD := Color("#FFD37D")
const HOT := Color("#FFF1B8")
const BORDER := Color("#2F1934")
const LEGACY_PREVIEW := "res://scripts/physics/penrose_preview.gd"

var _points := PackedVector2Array()
var _heat := 0.0
var _gap := 6.0
var _legacy: Node2D

func _ready() -> void:
	top_level = true
	global_transform = Transform2D.IDENTITY
	z_index = 30

func follow(player: Node2D) -> void:
	if not is_instance_valid(player) or not ("preview_points" in player):
		set_trajectory(PackedVector2Array(), 0.0, 6.0)
		return
	if not is_instance_valid(_legacy):
		var preview := player.get_node_or_null("PenrosePreview") as Node2D
		if preview != null and preview.get_script() != null and preview.get_script().resource_path == LEGACY_PREVIEW:
			_legacy = preview
			_legacy.hide()
	var rules: Variant = player.get("penrose")
	set_trajectory(player.preview_points, player.penrose_heat, rules.dot_gap if rules != null else 6.0)

func set_trajectory(points: PackedVector2Array, heat: float, gap_px: float) -> void:
	var gap := maxf(6.0, gap_px)
	if points != _points or heat != _heat or gap != _gap:
		_points = points
		_heat = heat
		_gap = gap
		queue_redraw()

func _draw() -> void:
	var color := COLD.lerp(HOT, clampf(_heat, 0.0, 1.0))
	var until_dot := _gap
	for i in range(1, _points.size()):
		var a := _points[i - 1]
		var b := _points[i]
		var length := a.distance_to(b)
		while until_dot <= length:
			var dot := a.lerp(b, until_dot / length).round()
			draw_rect(Rect2(dot - Vector2(2, 2), Vector2(4, 4)), BORDER)
			draw_rect(Rect2(dot - Vector2.ONE, Vector2(2, 2)), color)
			until_dot += _gap
		until_dot -= length
