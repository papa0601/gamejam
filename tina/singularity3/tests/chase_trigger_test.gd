extends SceneTree

# 추격 시작 트리거(blockD) 건너뛰기 회귀 테스트(실제 GameScene을 헤드리스로 돌린다).
# 실행: Godot --headless --fixed-fps 60 --path tina/singularity2 -s res://tests/chase_trigger_test.gd

var g: Node
var fails: int = 0


func _initialize() -> void:
	g = load("res://scenes/GameScene.tscn").instantiate()
	root.add_child.call_deferred(g)
	run()


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func expect(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("%s %s" % ["  ok" if cond else "  XX", what])


func reset_at(name: String) -> void:
	g.begin_again()
	await frames(2)
	g.opening.pickup.enter("done")
	g.opening.pickup.time_scale = 1.0
	g.opening.waking = null
	g.opening.checkpoint = g.rings.find_platform(name)
	g.restart()
	await frames(10)


func land_on(name: String, x: float = 0.0) -> void:
	var p: GamePlatform = g.rings.find_platform(name)
	g.player.angle_around = p.angle + x / p.radius
	g.player.radius = p.radius + 2.0
	g.player.fall_speed = 20.0
	g.player.speed_around = 0.0
	await frames(12)


func run() -> void:
	await frames(3)
	g.sound.muted = true
	g.title.start()
	await frames(10)

	print("--- 1. blockD 이전 구간에서는 추격이 시작되지 않음 ---")
	await reset_at("blockX")
	expect(not g.hole.active and is_equal_approx(g.hole.size, ChaseTuning.CALM_SIZE), "blockX에서는 평온 상태 (%.0f)" % g.hole.size)
	await land_on("waveF")
	expect(not g.hole.active, "waveF에서도 추격이 시작되지 않음")

	print("--- 2. blockD 아래로 추락 중 각도를 지나도 오발동하지 않음 ---")
	var block_d: GamePlatform = g.rings.find_platform("blockD")
	var d_end: float = float(block_d.home["angle"]) + float(block_d.home["length"]) * 0.5 / float(block_d.home["radius"])
	g.player.grounded = false
	g.player.standing_on = null
	g.player.angle_around = d_end + 0.02
	g.player.radius = 650.0
	g.player.fall_speed = 200.0
	await frames(4)
	expect(not g.hole.active, "blockD 아래 추락 중에는 추격이 시작되지 않음")

	print("--- 3. 정상 경로: blockD를 밟으면 추격 시작 ---")
	await reset_at("blockX")
	await land_on("blockD")
	expect(g.hole.active, "blockD 착지 → 추격 시작")
	expect(is_equal_approx(g.hole.swell_to, 1290.0 - 700.0), "blockD 기준 목표 반지름 (%.0f)" % g.hole.swell_to)
	expect(g.captions.seen.has("blockD"), "추격 안내 자막 표시됨")

	print("--- 4. 펜로즈 점프 등으로 blockD 위를 공중으로 건너뛰면 즉시 추격 시작 ---")
	await reset_at("blockX")
	g.player.grounded = false
	g.player.standing_on = null
	g.player.angle_around = d_end + 0.01
	g.player.radius = float(block_d.home["radius"]) + 120.0
	g.player.fall_speed = -120.0
	await frames(4)
	expect(g.hole.active, "blockD 위를 지나치면 공중에서도 추격 시작")
	expect(is_equal_approx(g.hole.swell_to, 1290.0 - 700.0), "공중 통과 시 목표 반지름 (%.0f)" % g.hole.swell_to)
	expect(g.captions.seen.has("blockD"), "건너뛰어도 추격 자막 표시됨")

	print("--- 5. blockD를 건너뛰어 stepG1에 착지 후 blockE 전에 죽으면 blockX에서 평온 상태로 복구 ---")
	await reset_at("blockX")
	await land_on("stepG1")
	expect(g.hole.active, "stepG1 착지 → 추격 시작")
	expect(g.opening.checkpoint.name == "blockX", "stepG1은 징검다리라 체크포인트는 blockX 유지")
	g.restart()
	await frames(6)
	expect(not g.hole.active and is_equal_approx(g.hole.size, ChaseTuning.CALM_SIZE), "blockX 재시작 시 추격 초기화 (%.0f)" % g.hole.size)

	print("--- 6. blockD를 건너뛰어 blockE에 바로 착지 → 블랙홀이 실제로 부풀고 재시작에도 유지 ---")
	await reset_at("blockX")
	await land_on("blockE")
	expect(g.hole.active, "blockE 바로 착지 → 추격 시작")
	expect(g.opening.checkpoint.name == "blockE", "체크포인트가 blockE로 이동")
	expect(is_equal_approx(g.hole.swell_to, 1560.0 - 700.0), "blockE 기준 목표 반지름 (%.0f)" % g.hole.swell_to)
	# 경고(3.2초) + 팽창(3.0초) + 여유(0.5초) = 약 405프레임
	await frames(410)
	expect(g.hole.size >= 850.0, "블랙홀이 실제로 부풀어 오름 (%.0f)" % g.hole.size)
	g.restart()
	await frames(6)
	expect(g.hole.active and is_equal_approx(g.hole.size, 1560.0 - 700.0), "blockE 재시작 시에도 블랙홀 크기 유지 (%.0f)" % g.hole.size)

	print("--- 7. blockD·blockE를 건너뛰어 blockF 착지 → blockG → blockH(1885) 펜로즈 도달 가능 ---")
	await reset_at("blockX")
	await land_on("blockF")
	expect(g.hole.active, "blockF 바로 착지 → 추격 시작")
	expect(g.opening.checkpoint.name == "blockF", "체크포인트가 blockF로 이동")
	expect(is_equal_approx(g.hole.swell_to, 1540.0 - 620.0), "blockF(stage 1) 목표 반지름 (%.0f)" % g.hole.swell_to)
	await frames(410)
	expect(g.hole.size >= 910.0, "blockF에서 블랙홀이 충분히 커짐 (%.0f)" % g.hole.size)
	await land_on("blockG")
	expect(g.opening.checkpoint.name == "blockG", "blockG로 진행됨")
	var reach: float = PenroseRules.boost_reach(1785.0 - (g.hole.size + 28.0), 0.8, g.hole.size + 28.0, g.hole.size) + ChaseTuning.LIFT
	expect(reach > 1885.0, "blockG → blockH(1885) 펜로즈 도달 가능 (%.0f)" % reach)

	print("--- 8. 처음부터(R), 추격 체크포인트 직행 재시작, 비행 전환 정상 동작 ---")
	g.begin_again()
	await frames(4)
	g.opening.pickup.enter("done")
	g.opening.pickup.time_scale = 1.0
	g.opening.waking = null
	g.opening.checkpoint = g.rings.find_platform("blockI")
	g.restart()
	await frames(4)
	expect(g.hole.active and is_equal_approx(g.hole.size, 2015.0 - 620.0), "추격 체크포인트(blockI) 재시작 시 블랙홀 즉시 활성화 (%.0f)" % g.hole.size)
	g.opening.checkpoint = g.fork
	g.restart()
	await frames(10)
	expect(not g.hole.active and g.hole.size >= Flight.HOLE, "비행 구간에서는 추격 종료 + 비행 블랙홀 크기 (%.0f)" % g.hole.size)
	g.begin_again()
	await frames(10)
	expect(not g.hole.active and is_equal_approx(g.hole.size, ChaseTuning.CALM_SIZE), "처음부터 다시 → 평온 상태 (%.0f)" % g.hole.size)

	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
