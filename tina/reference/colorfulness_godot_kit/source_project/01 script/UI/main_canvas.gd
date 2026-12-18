extends Control

var _map: CanvasItem
var _saved_mouse_filters: Dictionary = {}

func _ready() -> void:
	_map = get_parent().get_node("Map")
	_map.visibility_changed.connect(_refresh_map_input)
	_refresh_map_input()

# 지도 뒤에 그려지는 HUD가 입력을 받지 않게 하고, 안내는 지도 위에서도 조작합니다.
func _refresh_map_input() -> void:
	if _map.visible:
		for child in get_children():
			if child.name != "DialoguePresentation" and child.name != "AcquisitionToast":
				_ignore_input(child)
	else:
		for control in _saved_mouse_filters:
			if is_instance_valid(control):
				control.mouse_filter = _saved_mouse_filters[control]
		_saved_mouse_filters.clear()

func _ignore_input(node: Node) -> void:
	if node is Control:
		if not _saved_mouse_filters.has(node):
			_saved_mouse_filters[node] = node.mouse_filter
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_input(child)
