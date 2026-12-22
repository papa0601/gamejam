class_name ReactionToggle
extends RefCounted

const NAMES: Dictionary = {"drift": "실제로 밀림", "bounce": "출렁였다 제자리"}
const SHOW_TIME: float = 1.6

var scene: Node
var label: Label
var _tween: Tween = null


func _init(game_scene: Node, parent_node: Node) -> void:
	scene = game_scene
	label = Label.new()
	label.position = Vector2(16.0, 506.0)
	label.add_theme_font_override("font", scene.assets.font_sans)
	label.add_theme_font_size_override("font_size", AssetsData.px_font_size(16))
	label.add_theme_color_override("font_color", Easing.hex_color(0xcfe8ff))
	label.modulate.a = 0.0
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent_node.add_child(label)


func toggle() -> void:
	GamePlatform.reaction_mode = "bounce" if GamePlatform.reaction_mode == "drift" else "drift"
	label.text = Lang.f("[T] 가벼운 발판: %s", [NAMES[GamePlatform.reaction_mode]])
	label.modulate.a = 1.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = scene.create_tween()
	_tween.tween_interval(SHOW_TIME)
	_tween.tween_property(label, "modulate:a", 0.0, 0.3)
