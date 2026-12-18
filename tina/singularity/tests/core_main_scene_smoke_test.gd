extends "res://tests/support/test_case.gd"

## main.tscn 스모크: 레이어 구조, 연결 지점(%노드), 신호 → HUD·저장, 엔딩·로그·L3 판정, 몇 프레임 실행.
## 키트 테스트의 "Canvas" 경로 불일치 문제 대응: 경로를 하드코딩하지 않고 unique name(%)으로 찾는다.

func run() -> void:
	var root: Window = tree.root
	check(root.has_node("EventBus") and root.has_node("GameData") and root.has_node("SaveService"), "오토로드 3개")
	if not root.has_node("SaveService"):
		return
	var save = root.get_node("SaveService")
	var game_data = root.get_node("GameData")
	check(game_data.get_errors().is_empty(), "GameData 오류 없음: %s" % [game_data.get_errors()])
	save.use_path("user://test/main_smoke.json")
	save.delete_save()

	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await tree.process_frame
	var world := main.get_node("World") as CanvasLayer
	var hud_layer := main.get_node("%HUD") as CanvasLayer
	check(world != null and world.layer == 0, "World CanvasLayer 0")
	check(hud_layer != null and hud_layer.layer == 1, "HUD CanvasLayer 1")
	for hook in ["WorldViewport", "WorldRoot", "Background", "Platforms", "Pickups", "Buoys", "Player", "Effects", "Camera", "HudRoot", "Radar"]:
		check(main.get_node_or_null("%" + hook) != null, "연결 지점 %%%s" % hook)
	var viewport := main.get_node("%WorldViewport") as SubViewport
	check(viewport.snap_2d_transforms_to_pixel, "월드 버퍼 픽셀 스냅")
	check_eq(viewport.canvas_item_default_texture_filter, Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST, "월드 버퍼 Nearest")
	check(viewport.size in WorldDisplay.SUPPORTED_SIZES, "월드 버퍼 = 240×135/480×270/960×540 (실제 %s)" % viewport.size)
	check(not main.get_node("%WorldView").stretch, "월드 버퍼 수동 크기(stretch 끔, scripts/core/world_display.gd)")
	check_eq(main.get_node("%Buoys").get_child_count(), 8, "부표 표시 8개")
	check_eq(main.get_node("%Player").FRAME_SIZE, Vector2i(64, 64), "플레이어 프레임 64×64")
	var gun := main.get_node("%Effects/GravityGun") as GravityGun
	var energy_bar := main.get_node("%BeamEnergyBar") as ProgressBar
	check(gun.player == main.get_node("%Player") and gun.field == main.platform_field, "본 씬 플레이어와 발판이 중력총에 연결됨")
	check_eq(energy_bar.value, gun.settings.energy_max, "HUD 초기 에너지")
	var first_log: Dictionary = game_data.data.logs[0]
	check_eq(main.get_node("%Buoys").get_child(0).position,
		PolarMath.to_world(WorldScale.to_px(first_log.r), deg_to_rad(first_log.theta_deg)).round(), "부표 가시 위치 GDD → px")
	var player_body := main.get_node("%Player").get_node_or_null("Body") as AnimatedSprite2D
	check(player_body != null and player_body.sprite_frames != null, "플레이어 우주인 SpriteFrames")
	if player_body != null:
		check_eq(player_body.offset, Vector2(-32, -48), "발 기준 (32,48) = 플레이어 원점")
		check_eq(player_body.scale, Vector2.ONE, "플레이어 배율 1")
		check(String(player_body.animation).begins_with("astronaut_"), "시작 표시 상태 = 우주인 애니(%s)" % player_body.animation)
		check(not player_body.visible, "Body 숨김(애니 공급원), 표시는 AstronautVisual")
	for i in 5:
		await tree.physics_frame

	var events := root.get_node("EventBus")
	events.beam_energy_changed.emit(20.0, gun.settings.energy_max, true)
	check_eq(energy_bar.value, 20.0, "빔 에너지 신호 → HUD")
	check_eq(main.get_node("%BeamEnergyLabel").text, "BEAM HOT", "HUD 과열 표시")
	var radar = main.get_node("%Radar")
	check_eq(radar.get_l3_label(), "???", "L3 평소 ???")
	# 로그 부표 위치로 → 감청 판정 → 저장
	var log_row: Dictionary = game_data.data.logs[0]
	events.altitude_changed.emit(log_row.r, deg_to_rad(log_row.theta_deg))
	check(save.is_log_read(StringName(log_row.log_id)), "부표 감청 → 저장")
	check(main.get_node("%LogPopup").visible, "로그 팝업 표시")
	# |θ| > 130° → L3 해소
	events.altitude_changed.emit(1500.0, deg_to_rad(140.0))
	check_eq(radar.get_l3_label(), "L3//NOMAD", "L3 해소")
	# L5 도달 → 엔딩
	events.altitude_changed.emit(2920.0, deg_to_rad(-60.0))
	check(save.is_ending_unlocked(&"ending_l5"), "L5 엔딩 저장")
	check(main.get_node("%EndingPanel").visible, "엔딩 패널 표시")
	check_eq(main.get_node("%WorldRoot").process_mode, Node.PROCESS_MODE_DISABLED, "엔딩 중 월드 정지")
	main.trigger_ending("L2")
	check(not save.is_ending_unlocked(&"ending_l2"), "엔딩 화면 중 두 번째 엔딩 무시")
	await tree.process_frame
	main.queue_free()
	await tree.process_frame

	# 판정기 단독: R_EH 아래 → 추락
	var tracker := ProgressTracker.new()
	tracker.setup(game_data.data)
	var crossed := [false]
	tracker.horizon_crossed.connect(func() -> void: crossed[0] = true)
	tracker.on_altitude_changed(500.0, 0.0)
	check(crossed[0], "R_EH 아래 추락 판정")
	tracker.free()
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)
