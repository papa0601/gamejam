@tool
extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	assert(Engine.is_editor_hint(), "Run with --editor")
	var main = load("res://00 scene/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var bar = main.get_node("CanvasLayer/Canvas/CohesionBar/ProgressBar")
	var source := load("res://05 components/UI/materials/cohesion_liquid.tres") as ShaderMaterial
	assert(bar.material == source, "Editor must use the authored material")
	assert(bar.liquid_material == source)
	bar.editor_preview_ratio = 0.75
	assert(is_equal_approx(source.get_shader_parameter("fill_per"), 0.75))
	var previous: Color = source.get_shader_parameter("frontFillInnerColour")
	source.set_shader_parameter("frontFillInnerColour", Color.RED)
	await process_frame
	assert(bar.material.get_shader_parameter("frontFillInnerColour") == Color.RED)
	bar.size = Vector2(120, 256)
	await process_frame
	assert(bar.material.get_shader_parameter("control_size") == bar.size)
	var replacement := source.duplicate() as ShaderMaterial
	bar.material = replacement
	bar._sync_editor_preview()
	assert(bar.liquid_material == replacement)
	assert(is_equal_approx(replacement.get_shader_parameter("fill_per"), 0.75))
	source.set_shader_parameter("frontFillInnerColour", previous)
	main.free()
	print("Editor source material identity, live parameter changes, preview, resize and replacement PASS")
	quit()
