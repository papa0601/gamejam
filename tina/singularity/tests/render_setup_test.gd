extends "res://tests/support/test_case.gd"

const Preview := preload("res://scenes/render/render_preview.tscn")
const Beam := preload("res://scripts/render/laser_beam_visual.gd")

func run() -> void:
	var preview := Preview.instantiate()
	tree.root.add_child(preview)
	check(preview.art_loaded, "render preview loads astronaut art")
	for astronaut: Node2D in preview.astronauts:
		var warp := astronaut._output.material as ShaderMaterial
		check_eq(warp.get_shader_parameter("body_buffer"), astronaut._buffer.get_texture(), "warp uses the offscreen viewport texture")
		check(warp.get_shader_parameter("visor") is Texture2D, "warp has a visor sampler")
		if DisplayServer.get_name() == "headless":
			check(not tree.root.get_node("EventBus").penrose_leap_fired.is_connected(astronaut._on_penrose_leap), "headless skips afterimage readback")
	var complete_pack := FileAccess.file_exists(Beam.ASSET_ROOT.path_join("laser_beam.palette.json"))
	for phase in Beam.SHEETS:
		var path := Beam.ASSET_ROOT.path_join("laser_beam_%s_96x96.png" % phase)
		complete_pack = complete_pack and ResourceLoader.exists(path, "Texture2D")
	check_eq(preview.beam_loaded, complete_pack, "optional beam pack availability")
	for beam: Node2D in preview.beams:
		beam.begin(Beam.Mode.PULL)
		check_eq(beam.visible, complete_pack, "beam is safe to start with or without local files")
		if complete_pack:
			check_eq(beam._phase, Beam.Phase.LOOP, "begin selects continuous beam")
			check(beam._material.get_shader_parameter("sheet") is Texture2D, "beam has an atlas sampler")
		beam.release()
	preview.queue_free()
	await tree.process_frame
