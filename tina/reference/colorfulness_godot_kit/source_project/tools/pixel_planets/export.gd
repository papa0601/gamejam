extends SceneTree

const PIXELS := 1024

func _initialize() -> void:
	call_deferred("_export")

func _export() -> void:
	seed(20260908)
	var output := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(output)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(PIXELS, PIXELS)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	for id in ["terra", "aurelia"]:
		var scene := "LandMasses/LandMasses" if id == "terra" else "DryTerran/DryTerran"
		var planet = load("res://Planets/%s.tscn" % scene).instantiate()
		viewport.add_child(planet)
		planet.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		planet.position = Vector2.ZERO
		planet.size = Vector2(PIXELS, PIXELS)
		planet.override_time = true
		planet.set_pixels(PIXELS)
		planet.set_seed(314 if id == "terra" else 728)
		planet.set_light(Vector2(0.32, 0.28))
		planet.set_custom_time(0.0)
		if id == "terra":
			planet.set_colors(PackedColorArray([Color("62cadb"), Color("2875ad"), Color("18374f"), Color("cfdf87"), Color("70a968"), Color("3c665c"), Color("243a46"), Color("edf4ea"), Color("bacdd5"), Color("718ca9"), Color("3f546f")]))
		else:
			planet.set_colors(PackedColorArray([Color("fff0af"), Color("eec86e"), Color("ce9145"), Color("91613b"), Color("453249")]))
		await create_timer(0.25).timeout
		await RenderingServer.frame_post_draw
		var result := viewport.get_texture().get_image().save_png(output.path_join(id + ".png"))
		assert(result == OK)
		viewport.remove_child(planet)
		planet.free()
	print("Exported Terra and Aurelia: ", output)
	quit()
