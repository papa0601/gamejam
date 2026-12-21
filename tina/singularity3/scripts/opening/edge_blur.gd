class_name EdgeBlur
extends RefCounted

var layer: CanvasLayer
var rect: ColorRect
var mat: ShaderMaterial


func _init(parent_scene: Node) -> void:
	layer = CanvasLayer.new()
	layer.layer = 10
	parent_scene.add_child(layer)

	rect = ColorRect.new()
	rect.position = Vector2.ZERO
	rect.size = Vector2(960.0, 540.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/edge_blur.gdshader")
	mat.set_shader_parameter("uResolution", Vector2(960.0, 540.0))
	mat.set_shader_parameter("uStart", OpeningTuning.BLUR_START)
	rect.material = mat
	layer.add_child(rect)
	set_blur(0.0)


func set_blur(amount: float, from_p: Dictionary = {"x": 0.0, "y": 0.0}, to_p: Variant = null) -> void:
	var dest: Dictionary = to_p if to_p != null else from_p
	rect.visible = amount > 0.0
	if not rect.visible:
		return
	mat.set_shader_parameter("uStrength", OpeningTuning.BLUR_STRENGTH * amount)
	mat.set_shader_parameter("uFrom", Vector2(float(from_p["x"]), float(from_p["y"])))
	mat.set_shader_parameter("uTo", Vector2(float(dest["x"]), float(dest["y"])))
