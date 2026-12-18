extends SceneTree

## GPU가 있는 환경에서 생성 PNG의 불투명 영역과 4×4 최근접 픽셀 블록을 검사합니다.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(768, 768)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var sprite := Sprite2D.new()
	sprite.centered = false
	sprite.scale = Vector2(4, 4)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	viewport.add_child(sprite)
	for id in ["terra", "aurelia"]:
		sprite.texture = load("res://02 sprite/planets/%s.png" % id)
		var source := sprite.texture.get_image()
		assert(source.get_used_rect().size.x >= 90)
		assert(source.get_pixel(source.get_width() / 2, source.get_height() / 2).a > 0.99)
		assert(source.get_pixel(0, 0).a == 0.0)
		sprite.position.x = -source.get_width() * 2 + 384
		await create_timer(0.1).timeout
		await RenderingServer.frame_post_draw
		var rendered := viewport.get_texture().get_image()
		for y in range(0, 768, 4):
			for x in range(0, 768, 4):
				var reference := rendered.get_pixel(x, y)
				for dy in 4:
					for dx in 4:
						assert(rendered.get_pixel(x + dx, y + dy).is_equal_approx(reference))
	print("Planet PNG alpha and rendered 4x4 pixel blocks: PASS")
	quit()
