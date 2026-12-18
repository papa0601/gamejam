extends "res://tests/support/test_case.gd"

## GPU: main.tscn의 월드 버퍼가 실제 창 픽셀에 정수 배율(Nearest)로 찍히는지 확인한다.
## 실행(창 모드): <godot_console> --path tina/singularity --resolution 960x540 --script res://tests/run_tests.gd -- --filter=ui_world_display
## 정수 배율 사다리: 버퍼 = 물리 출력 / k (DEV_RULES §2). 창 960×540에서는 단계가 합쳐진다(k 4,3,2,1). display_rect 기준으로 검사한다.
## 검사: 버퍼 픽셀 (bx,by) = 창 픽셀 블록 [rect.pos + b*scale, +scale) 전체(HUD가 덮지 않는 중앙 띠만), HUD 화면 변환 불변.

func requires_gpu() -> bool:
	return true

func run() -> void:
	var root: Window = tree.root
	var save = root.get_node("SaveService")
	save.use_path("user://test/world_display_render.json")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await tree.process_frame
	var display: WorldDisplay = main.get_node("%World")
	var viewport := main.get_node("%WorldViewport") as SubViewport
	var hud := main.get_node("%HudRoot") as Control
	var hud_before := hud.get_screen_transform()
	# 커서 원형 게이지는 HUD 논리 px 오버레이(루트 뷰포트)라 버퍼→창 비교에서 뺀다.
	for gun in tree.get_nodes_in_group(&"hl_gravity_gun"):
		gun.show_reticle = false
	var cases := [[1200.0, false], [1200.0, true], [1500.0, true]]
	for c in cases:
		display.set_tactical(c[1])
		display.on_altitude_changed(c[0], 0.0)
		for i in 3:
			await RenderingServer.frame_post_draw
		var label := "r=%d tactical=%s 창 %s 출력 %s" % [c[0], c[1], root.size, display.physical_output_size()]
		var screen := root.get_texture().get_image()
		var buffer := viewport.get_texture().get_image()
		screen.convert(Image.FORMAT_RGBA8)
		buffer.convert(Image.FORMAT_RGBA8)
		var s := display.output_scale
		var rect := display.display_rect
		check_eq(buffer.get_size(), display.world_size, "%s 버퍼 이미지 크기" % label)
		print("      %s → 버퍼 %s k=%d 사다리 %s" % [label, display.world_size, s, display.ladder()])
		check(display.requested in display.ladder(), "%s 요청 = 사다리 단계" % label)
		check_eq(display.world_size, display.physical_output_size() / s, "%s 버퍼 = 출력/k (k=%d)" % [label, s])
		check_eq(screen.get_size(), display.physical_output_size(), "%s 출력 = 루트 렌더 타깃" % label)
		check(Rect2i(Vector2i.ZERO, screen.get_size()).encloses(rect), "%s 표시 사각형이 창 안" % label)
		check_eq(hud.get_screen_transform(), hud_before, "%s HUD 화면 변환 불변" % label)
		var mismatches := 0
		var samples := 0
		var colors := {}
		# 중앙 띠(위아래 30%는 HUD 라벨·레이더·로그 팝업이 덮을 수 있어 제외)
		for by in range(int(display.world_size.y * 0.3), int(display.world_size.y * 0.7), 3):
			for bx in range(0, display.world_size.x, 5):
				var expected := buffer.get_pixel(bx, by)
				colors[expected.to_rgba32()] = true
				for k in [Vector2i(0, 0), Vector2i(s - 1, 0), Vector2i(0, s - 1), Vector2i(s - 1, s - 1)]:
					var p: Vector2i = rect.position + Vector2i(bx, by) * s + k
					samples += 1
					if not _close(screen.get_pixel(p.x, p.y), expected):
						mismatches += 1
		check(colors.size() > 8, "%s 버퍼가 단색이 아님(색 %d개, 비교가 의미 있음)" % [label, colors.size()])
		check(samples > 100, "%s 표본 수 %d" % [label, samples])
		check_eq(mismatches, 0, "%s 버퍼→창 정수 블록 일치(불일치 %d/%d)" % [label, mismatches, samples])
		# 실제 입력 경로: 창 픽셀 마우스 이벤트 → 루트 → SubViewportContainer → %WorldViewport 안 Control이 받은 위치(= 버퍼 px)
		var probe_layer := CanvasLayer.new()
		probe_layer.layer = 50
		var probe := Control.new()
		probe.mouse_filter = Control.MOUSE_FILTER_STOP
		probe_layer.add_child(probe)
		viewport.add_child(probe_layer)
		probe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var got: Array[Vector2] = []
		probe.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton:
				got.append(e.position))
		await tree.process_frame
		var target := Vector2(rect.position) + Vector2(rect.size) * Vector2(0.37, 0.61)
		for pressed in [true, false]:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = pressed
			ev.position = target + root.get_final_transform().origin # OS 창 픽셀(가운데 정렬 여백 포함)
			ev.global_position = ev.position
			root.push_input(ev)
		await tree.process_frame
		check(not got.is_empty(), "%s 월드 버퍼가 마우스 버튼을 받음" % label)
		if not got.is_empty():
			check(got[0].distance_to(display.screen_to_buffer(target)) <= 0.01, "%s 엔진 마우스 전달 = screen_to_buffer (%s vs %s)" % [label, got[0], display.screen_to_buffer(target)])
		probe_layer.queue_free()
		if c == cases[0]:
			screen.save_png(output_path("world_display_%dx%d.png" % [display.world_size.x, display.world_size.y]))
	main.queue_free()
	await tree.process_frame
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)

func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.02 and absf(a.g - b.g) < 0.02 and absf(a.b - b.b) < 0.02
