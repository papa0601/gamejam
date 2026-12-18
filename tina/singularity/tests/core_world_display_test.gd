extends "res://tests/support/test_case.gd"

## main.tscn 월드 표시 통합(헤드리스): 버퍼 3단계 전환, 정수 출력 배율, 입력 역변환, HUD 불변,
## 우주인 표시가 플레이어 애니를 따라감, 쉘터 판정 → 외곽선·게이트, 배경 비행 상태, view_height_changed.
## 실제 화면 픽셀(정수 블록) 확인은 ui_world_display_render_test.gd(GPU).

const Colors := preload("res://scripts/render/shelter_colors.gd")
const FULL_HD := Vector2i(1920, 1080)

func run() -> void:
	var root: Window = tree.root
	var save = root.get_node("SaveService")
	var events = root.get_node("EventBus")
	save.use_path("user://test/world_display.json")
	save.delete_save()
	var heights: Array[float] = []
	var on_height := func(h: float) -> void: heights.append(h)
	events.view_height_changed.connect(on_height)

	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await tree.process_frame
	var display: WorldDisplay = main.get_node("%World")
	var view := main.get_node("%WorldView") as SubViewportContainer
	var viewport := main.get_node("%WorldViewport") as SubViewport
	var camera := main.get_node("%Camera") as Camera2D
	var hud_layer := main.get_node("%HUD") as CanvasLayer
	var hud := main.get_node("%HudRoot") as Control
	check(not view.stretch, "WorldView 자동 stretch 끔")
	check_eq(display.layer, 0, "World CanvasLayer 0")
	check(heights.size() > 0, "시작 시 view_height_changed 발신")

	# 통제 구간: 물리 플레이어의 매 스텝 altitude_changed와 카메라 추적을 멈추고 값을 직접 넣는다.
	var player := main.get_node("%Player")
	player.set_physics_process(false)
	camera.set_process(false)
	await tree.process_frame
	var hud_before := [hud_layer.layer, hud_layer.transform, hud.get_global_transform_with_canvas(), hud.get_screen_transform(), hud.size]

	# ── 1. 버퍼 3단계 전환 (1920×1080 출력) ──
	display.set_output_override(FULL_HD)
	display.set_tactical(false)
	var cases := [
		[1200.0, false, Vector2i(240, 135), 8],
		[1200.0, true, Vector2i(480, 270), 4],
		[1500.0, true, Vector2i(960, 540), 2],
		[1500.0, false, Vector2i(480, 270), 4],
		[1380.0, false, Vector2i(480, 270), 4], # 히스테리시스: 1x 쪽 유지
		[1280.0, false, Vector2i(240, 135), 8],
	]
	for c in cases:
		display.set_tactical(c[1])
		display.on_altitude_changed(c[0], 0.0)
		await tree.process_frame
		var label := "r=%d tactical=%s" % [c[0], c[1]]
		check_eq(viewport.size, c[2], "%s 버퍼 크기" % label)
		check_eq(display.output_scale, c[3], "%s 정수 배율" % label)
		check_eq(view.scale, Vector2.ONE * c[3], "%s WorldView scale" % label)
		check_eq(view.size, Vector2(c[2]), "%s WorldView 크기 = 버퍼" % label)
		check_eq(display.display_rect, Rect2i(Vector2i.ZERO, FULL_HD), "%s 1080p 꽉 참" % label)
		check_eq(camera.zoom, Vector2.ONE, "%s 카메라 zoom 1" % label)
		check(display.world_size in WorldDisplay.SUPPORTED_SIZES, "%s 지원 크기" % label)
		check_eq(heights[-1], float(c[2].y), "%s view_height_changed" % label)
		check(_hud_same(hud_before, hud_layer, hud), "%s HUD 변화 없음" % label)

	# ── 2. 정수 출력: 비정수 창은 여백, 작은 창은 자르기 ──
	display.set_tactical(false)
	display.on_altitude_changed(1500.0, 0.0) # 480×270 요청
	var outputs := {
		Vector2i(2560, 1440): [Vector2i(480, 270), 5, Rect2i(80, 45, 2400, 1350)],
		Vector2i(1366, 768): [Vector2i(480, 270), 2, Rect2i(203, 114, 960, 540)],
		Vector2i(960, 540): [Vector2i(480, 270), 2, Rect2i(0, 0, 960, 540)],
		Vector2i(400, 300): [Vector2i(400, 270), 1, Rect2i(0, 15, 400, 270)],
	}
	for out in outputs:
		display.set_output_override(out)
		await tree.process_frame
		var e: Array = outputs[out]
		check_eq(display.world_size, e[0], "%s 버퍼(자르기)" % out)
		check_eq(display.output_scale, e[1], "%s 배율" % out)
		check_eq(display.display_rect, e[2], "%s 표시 사각형" % out)
		var xf := view.get_screen_transform()
		check_eq(xf, Transform2D(0.0, Vector2.ONE * e[1], 0.0, Vector2(e[2].position)), "%s 화면 변환 = 정수 배율 + 정수 원점" % out)
		check(_hud_same(hud_before, hud_layer, hud), "%s HUD 변화 없음" % out)
	display.set_tactical(true)
	display.set_output_override(Vector2i(800, 450))
	check_eq(display.world_size, Vector2i(800, 450), "960×540 요청 + 800×450 출력 → 축소 대신 자르기")
	check_eq(display.output_scale, 1, "작은 출력 배율 1")

	# ── 3. 입력 역변환 ──
	display.set_tactical(false)
	display.set_output_override(Vector2i(2560, 1440)) # 배율 5, 원점 (80,45)
	camera.global_position = Vector2(300, -1200)
	camera.rotation = 0.6
	camera.force_update_scroll()
	await tree.process_frame
	var center_screen := Vector2(80 + 1200, 45 + 675)
	check(display.screen_to_world(center_screen).distance_to(camera.get_screen_center_position()) < 0.01, "화면 중심 → 카메라 중심")
	for world_point in [Vector2(300, -1200), Vector2(340, -1180), Vector2(100, -1300)]:
		var screen := display.world_to_screen(world_point)
		check(display.screen_to_world(screen).distance_to(world_point) < 0.01, "왕복 변환 %s" % world_point)
	var corner := display.screen_to_buffer(Vector2(80, 45))
	check_eq(corner, Vector2.ZERO, "표시 원점 → 버퍼 (0,0)")
	check_eq(display.screen_to_buffer(Vector2(85, 50)), Vector2.ONE, "배율 5: 5 물리 px = 1 논리 px")
	check(not display.has_screen_point(Vector2(10, 10)), "여백은 월드 밖")
	# 회전 확인: 버퍼에서 오른쪽(+x) 1 논리 px = 월드에서 카메라 회전 방향
	var step := display.screen_to_world(center_screen + Vector2(5, 0)) - display.screen_to_world(center_screen)
	check(step.distance_to(Vector2.RIGHT.rotated(0.6)) < 0.01, "카메라 회전 반영")
	# 루트 이벤트 경로: 루트 좌표 → 물리 → 월드 (루트 final transform 포함)
	var ev := InputEventMouseMotion.new()
	ev.position = center_screen / root.get_final_transform().get_scale()
	check(display.event_to_world(ev).distance_to(camera.get_screen_center_position()) < 0.01, "루트 마우스 이벤트 → 월드")
	display.set_output_override(FULL_HD)

	# ── 4. 우주인 표시: 숨긴 Body를 애니 공급원으로 따라감 ──
	var body := player.get_node("Body") as AnimatedSprite2D
	var astronaut := player.get_node_or_null("AstronautVisual")
	check(astronaut != null, "Player 아래 AstronautVisual")
	if astronaut != null:
		check(not body.visible, "원래 Body 숨김")
		check(astronaut.player == player, "astronaut.player = Player")
		check(astronaut.animation_source == body, "astronaut.animation_source = Body")
		for state in [&"move", &"charging", &"idle"]:
			player.set_visual_state(state, true)
			for i in 3:
				await tree.process_frame
			# 렌더는 Body 프레임을 그대로 쓰거나(마스크 있으면 같은 셀), 차징·착지·압축이면 전용 포즈 셀로 바꾼다.
			var expected := body.sprite_frames.get_frame_texture(body.animation, body.frame)
			var follows: bool = astronaut._last_frame == expected or (state == &"charging" and String(astronaut._last_frame.atlas.resource_path).ends_with("idle_charge_sheet.png"))
			check(follows, "%s: 표시 프레임 = Body 현재 프레임(%s/%d)" % [state, body.animation, body.frame])
			check(astronaut._last_mask != null, "%s: 프레임 마스크 연결(frame_masks.json)" % state)
		player.set_visual_state(&"move", true, -1)
		await tree.process_frame
		check(astronaut._last_flip, "좌향 flip 전달")
		# ── 5. 쉘터 판정 → 외곽선 + 게이트 ──
		var gate := ShelterAssembly.new()
		main.get_node("%Platforms").add_child(gate)
		events.shelter_clearance_changed.emit(false)
		check_eq(astronaut._material.get_shader_parameter("outline_color"), Colors.clearance_color(false), "진입 불가 → 플레이어 외곽선")
		check(not gate.can_enter, "진입 불가 → 게이트")
		events.shelter_clearance_changed.emit(true)
		check_eq(astronaut._material.get_shader_parameter("outline_color"), Colors.clearance_color(true), "진입 가능 → 플레이어 외곽선")
		check(gate.can_enter, "진입 가능 → 게이트")
		var late_gate := ShelterAssembly.new()
		events.shelter_clearance_changed.emit(false)
		main.get_node("%Platforms").add_child(late_gate)
		check(not late_gate.can_enter, "나중에 붙은 게이트도 현재 판정 적용")

	# ── 6. 배경 ──
	var space := main.get_node("%SpaceBackground") as CanvasLayer
	check(space != null and space.get_viewport() == viewport, "SpaceBackground는 월드 SubViewport 안")
	if space != null:
		check_eq(space.layer, -1, "배경 CanvasLayer -1")
		events.altitude_changed.emit(1500.0, deg_to_rad(140.0))
		player.place_at_polar(1500.0, deg_to_rad(140.0))
		await tree.process_frame
		check(space._brightness < 0.5, "θ 140° → 배경 어두워짐 (%.2f)" % space._brightness)

	events.view_height_changed.disconnect(on_height)
	main.queue_free()
	await tree.process_frame
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)

func _hud_same(before: Array, layer: CanvasLayer, hud: Control) -> bool:
	return before == [layer.layer, layer.transform, hud.get_global_transform_with_canvas(), hud.get_screen_transform(), hud.size]
