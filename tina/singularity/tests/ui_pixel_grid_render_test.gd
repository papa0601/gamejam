extends "res://tests/support/test_case.gd"

## GPU 캡처: HUD(레이더·글자)가 4배 출력에서 4×4 블록 격자를 지키는지. 헤드리스에서는 SKIP.
## 키트 background_pixels_render.gd의 알려진 문제 3가지를 고친 이식본:
##   1) 8px 고정 → grid 인자(4 = 1920×1080 / 480×270)  2) "Canvas" 경로 → %HUD unique name
##   3) /tmp 저장 → user://test_output/  (무작위 StarField는 아직 없음. 배경이 들어오면 render_* 테스트가 고정 시드로 검사)
## 실행: <godot_console> --path tina/singularity --script res://tests/run_tests.gd -- --filter=ui_pixel

const GRID := 4

func requires_gpu() -> bool:
	return true

func run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.size_2d_override = Vector2i(480, 270)
	viewport.size_2d_override_stretch = true
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.snap_2d_transforms_to_pixel = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	tree.root.add_child(viewport)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	viewport.add_child(main)
	main.get_node("World").hide()
	await tree.process_frame
	tree.root.get_node("EventBus").altitude_changed.emit(1500.0, deg_to_rad(30.0))
	await tree.create_timer(0.1).timeout
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	image.save_png(output_path("ui_pixel_grid.png"))
	var bad := PixelGridCheck.find_off_grid(image, GRID)
	check(bad.is_empty(), "HUD 픽셀이 %dpx 격자를 벗어남: %s (캡처 %s)" % [GRID, bad, output_path("ui_pixel_grid.png")])
	viewport.queue_free()
	await tree.process_frame
