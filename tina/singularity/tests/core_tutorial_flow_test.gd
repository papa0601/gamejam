extends "res://tests/support/test_case.gd"

## 튜토리얼 → 자유 시점 전환 스모크 (GDD §9-2). 본 씬을 튜토리얼 강제 켬으로 띄워 단계 진행과 끝 처리를 본다.
## 실제 조작(점프 거리·빔으로 발판 끌기)의 도달 가능성은 playtester 몫이다. 여기서는 정상 명령·신호 경로만 쓴다.

func _frames(n: int) -> void:
	for i in n:
		await tree.physics_frame

func run() -> void:
	var root: Window = tree.root
	var save = root.get_node("SaveService")
	save.use_path("user://test/tutorial_smoke.json")
	var events = root.get_node("EventBus")
	TutorialFlow.completed_this_session = false
	TutorialFlow.force_mode = 1
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await tree.process_frame
	var flow: TutorialFlow = main.tutorial
	check(flow != null and flow.active, "튜토리얼 시작")
	if flow == null:
		TutorialFlow.force_mode = -1
		main.queue_free()
		return
	var field: PlatformField = main.platform_field
	var player = main.get_node("%Player")
	var gun = main.get_node("%Effects/GravityGun")
	var course_count := 0
	for row in GameData.data.tutorial_course:
		if String(row.role) != "gun_item":
			course_count += 1
	check_eq(flow.platforms.size(), course_count, "코스 발판 생성")
	check_eq(field.platforms.size(), course_count, "튜토리얼 중 생태계 비어 있음(코스 발판만)")
	check_eq(String(flow.step_name()), "wake", "첫 단계 wake")
	check(not player.auto_input, "기상 중 입력 잠금")
	check(not gun.auto_input, "아이템 줍기 전 중력총 꺼짐")
	check(not gun.equipped, "아이템 줍기 전 장착 스프라이트 숨김")
	var hold: OrbitPlatform = flow.roles.get("hold_jump")
	var theta0 := hold.orbit_theta
	var r0 := hold.orbit_r
	await _frames(int(GameData.data.tutorial.lie_time * 60.0) + 12)
	check_eq(String(flow.step_name()), "climb", "lie_time 뒤 climb")
	check(player.auto_input, "기상 뒤 입력 풀림")
	check(absf(PolarMath.wrap_angle(hold.orbit_theta - theta0)) < 0.002 and absf(hold.orbit_r - r0) < 0.5, "코스 발판 제자리 고정(공전·추락 없음)")
	check_eq(field.platforms.size(), course_count, "튜토리얼 중 외곽 유입 없음")
	var wake: OrbitPlatform = flow.roles.get("wake")
	check(wake.removed or wake.orbit_r < WorldScale.to_px(GameData.data.tutorial_course[0].r), "시작 잔해가 가라앉음")

	flow.catch_item()
	check_eq(String(flow.step_name()), "gun", "아이템 잡으면 gun 단계")
	check(gun.auto_input, "중력총 켜짐")
	check(gun.equipped, "아이템 잡으면 총 장착")
	await tree.process_frame
	var target: OrbitPlatform = flow.roles.get("gun_target")
	events.beam_started.emit(target, &"attract", true)
	check_eq(String(flow.step_name()), "penrose", "빔 사용 → penrose 단계")

	var finish_p: OrbitPlatform = flow.roles.get("finish")
	var tutorial_platforms := flow.platforms.duplicate()
	events.player_landed.emit(finish_p, &"heavy", 0.0)
	check_eq(String(flow.step_name()), "swallow", "finish 착지 → 삼키기 단계")
	check(TutorialFlow.completed_this_session, "세션 완료 표시(R 재시작 때 건너뜀)")
	check(flow.free_start != null and not tutorial_platforms.has(flow.free_start) and not flow.free_start.tutorial, "다리 앵커(튜토리얼 표시 없음)")
	var swallowing := 0
	for p in tutorial_platforms:
		if is_instance_valid(p) and (p.swallowing or p.removed):
			swallowing += 1
	check_eq(swallowing, tutorial_platforms.size(), "swallow_tutorial_platforms() → 코스 발판 전부 삼키기 시작")
	check(field.platforms.size() <= course_count + 1, "삼키기 끝 전에는 생태계를 채우지 않음")
	check(not flow.prompt.visible, "안내 숨김")
	var finished := [false]
	field.tutorial_swallow_finished.connect(func() -> void: finished[0] = true)
	for i in 900:
		if not flow.active:
			break
		await tree.physics_frame
	check(finished[0], "tutorial_swallow_finished 신호")
	check(not flow.active and not main.is_tutorial_active() and String(flow.step_name()) == "done", "삼키기 끝 → 자유 시점(done)")
	var gone := 0
	for p in tutorial_platforms:
		if not is_instance_valid(p) or p.removed:
			gone += 1
	check_eq(gone, tutorial_platforms.size(), "튜토리얼 발판 모두 블랙홀에 삼켜짐")
	check(field.platforms.size() > 20, "자유 시점 생태계 채움(%d)" % field.platforms.size())
	check(is_instance_valid(flow.free_start) and not flow.free_start.removed and field.platforms.has(flow.free_start), "다리 앵커가 자유 시점 시작 발판으로 남음")
	main.queue_free()
	await tree.process_frame

	# 세션 완료 뒤 자동 모드: 튜토리얼 없이 바로 자유 시점
	TutorialFlow.force_mode = -1
	var probe := Node.new()
	check(not TutorialFlow.should_run(probe), "완료 뒤 자동 모드는 튜토리얼 건너뜀")
	probe.free()

	# 디버그 건너뛰기 명령
	TutorialFlow.completed_this_session = false
	TutorialFlow.force_mode = 1
	var main2: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main2)
	await tree.process_frame
	main2.skip_tutorial()
	check(not main2.is_tutorial_active(), "skip_tutorial → 끝")
	check(main2.get_node("%Player").auto_input and main2.get_node("%Effects/GravityGun").auto_input, "건너뛰면 입력·중력총 켜짐")
	await _frames(5)
	check(not main2.get_node("%Player").dead, "건너뛴 뒤 플레이어 생존")
	main2.queue_free()
	await tree.process_frame
	TutorialFlow.completed_this_session = false
	TutorialFlow.force_mode = -1
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)
