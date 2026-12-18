extends SceneTree

const OUTPUT_DIR := "user://test/probe"
func _initialize():
	_go.call_deferred()
func _go():
	await process_frame
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var d = main.get_node("%World")
	d.on_altitude_changed(1200.0, 0.0)
	for i in 4:
		await RenderingServer.frame_post_draw
	print("final ", root.get_final_transform(), " layer ", d.transform)
	print("screen ", d.view.get_screen_transform(), " gtwc ", d.view.get_global_transform_with_canvas(), " rect ", d.display_rect, " ws ", d.world_size)
	print("canvas xf ", root.canvas_transform, " gct ", root.global_canvas_transform)
	var img = root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	img.save_png(OUTPUT_DIR.path_join("screen.png"))
	d.viewport.get_texture().get_image().save_png(OUTPUT_DIR.path_join("buf.png"))
	quit()
