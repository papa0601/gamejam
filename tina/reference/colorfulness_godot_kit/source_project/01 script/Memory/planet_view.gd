class_name PlanetView
extends Node2D

## 비원형 지형은 circle_surface를 끄고 Surface의 사각 경계를 사용합니다.
@export var circle_surface := true
@export var extra_visual_bounds := Rect2()

func is_valid_view() -> bool:
	return get_node_or_null("Surface") is Sprite2D and $Surface.texture != null and get_node_or_null("LandingAnchor") is Marker2D and get_node_or_null("NPCs") != null

func get_landing_anchor() -> Vector2:
	return $LandingAnchor.position

func get_npcs() -> Array[PlanetNPC]:
	var result: Array[PlanetNPC] = []
	for child in $NPCs.get_children():
		if child is PlanetNPC and child.definition != null:
			result.append(child)
	return result

## 현재 화면 높이에 걸치는 지형과 장식의 수평 경계입니다. 거대한 숨은 반구는 제외합니다.
func get_visible_horizontal_bounds(local_top: float, local_bottom: float) -> Vector2:
	var surface: Sprite2D = $Surface
	var rect := surface.transform * surface.get_rect()
	var extent := Vector2(rect.position.x, rect.end.x)
	if circle_surface:
		var radius := rect.size * 0.5
		var center := rect.get_center()
		var nearest_y := clampf(center.y, local_top, local_bottom)
		var fraction := clampf((nearest_y - center.y) / maxf(radius.y, 0.001), -1.0, 1.0)
		var half_width := radius.x * sqrt(maxf(0.0, 1.0 - fraction * fraction))
		extent = Vector2(center.x - half_width, center.x + half_width)
	var bounds: Array[Rect2] = []
	_collect_bounds(self, Transform2D.IDENTITY, bounds)
	if extra_visual_bounds.has_area():
		bounds.append(extra_visual_bounds)
	for bound in bounds:
		if bound.end.y >= local_top and bound.position.y <= local_bottom:
			extent.x = minf(extent.x, bound.position.x)
			extent.y = maxf(extent.y, bound.end.x)
	return extent

func _collect_bounds(parent: Node, transform: Transform2D, bounds: Array[Rect2]) -> void:
	for child in parent.get_children():
		if child == $Surface or not child is Node2D or not child.visible:
			continue
		var child_transform: Transform2D = transform * child.transform
		if child is Sprite2D and child.texture != null:
			bounds.append(child_transform * child.get_rect())
		if child is PlanetNPC:
			bounds.append(child_transform * child.visual_bounds)
		_collect_bounds(child, child_transform, bounds)

func _ready() -> void:
	_limit_lights(self)

func _limit_lights(parent: Node) -> void:
	for child in parent.get_children():
		if child is Light2D:
			child.range_layer_min = 0
			child.range_layer_max = 0
		_limit_lights(child)
