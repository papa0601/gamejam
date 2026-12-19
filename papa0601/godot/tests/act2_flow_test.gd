extends SceneTree

# 2막 흐름 시나리오 테스트(실제 GameScene을 헤드리스로 돌린다).
# 실행: Godot --headless --fixed-fps 60 --path godot -s res://tests/act2_flow_test.gd

var g: Node
var fails: int = 0


func _initialize() -> void:
	g = load("res://scenes/GameScene.tscn").instantiate()
	root.add_child.call_deferred(g)
	run()


func frames(n: int) -> void:
	for i in range(n):
		await process_frame


func wait_until(cond: Callable, max_frames: int) -> bool:
	for i in range(max_frames):
		if bool(cond.call()):
			return true
		await process_frame
	return bool(cond.call())


func expect(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("%s %s" % ["  ok" if cond else "  XX", what])


func put_on(name: String) -> void:
	g.opening.checkpoint = g.rings.find_platform(name)
	g.restart()
	await frames(20)


func stand_on(name: String, x: float) -> void:
	var p: GamePlatform = g.rings.find_platform(name)
	g.player.angle_around = p.angle + x / p.radius
	g.player.radius = p.radius + 2.0
	g.player.fall_speed = 10.0
	g.player.speed_around = 0.0
	await frames(12)


func use(kind: String, id: String) -> void:
	for d in g.act2.devices:
		if d["kind"] == kind and String(d.get("id", "")) == id:
			await stand_on(String(d["on"]), float(d["x"]))
			g.act2.on_interact()
			await frames(2)
			return
	print("  ?? 장치 없음 %s/%s" % [kind, id])


func on_name() -> String:
	return g.player.standing_on.name if (g.player.grounded and g.player.standing_on != null) else "공중"


func gun_at(block_name: String, mode: Variant) -> void:
	var b: GamePlatform = g.rings.find_platform(block_name)
	g.gun.forced_aim = {"angle": b.angle, "radius": b.radius}
	g.gun.forced_trigger = mode


func to_sky() -> void:
	g.opening.pickup.enter("done")
	g.opening.pickup.time_scale = 1.0
	g.opening.checkpoint = g.fork
	g.restart()
	await frames(20)


func gun_off() -> void:
	g.gun.forced_trigger = null
	g.gun.forced_aim = null
	await frames(2)


func run() -> void:
	await frames(3)
	g.sound.muted = true
	g.title.start()
	await frames(10)

	print("--- 비행 끝 출구: 기록이 없으면 보통 결말, 기록 + L3면 에르고 링 ---")
	await to_sky()
	expect(g.rings.find_platform("exitFar").radius != INF, "하늘에 L3 출구가 보임")
	await stand_on("exitFar", 0.0)
	expect(g.ending.done and g.ending.name_label.text == "L3 완전 이탈", "기록 없이 L3 → 보통 결말 (%s)" % g.ending.name_label.text)
	await frames(100)
	g.back_to_fork()
	await frames(20)
	g.lab.found = true
	await stand_on("exitHome", 0.0)
	expect(g.ending.done and not g.act2.entering, "기록이 있어도 L2는 보통 결말 (%s)" % g.ending.name_label.text)
	await frames(100)
	g.back_to_fork()
	await frames(20)
	g.lab.found = true
	var exit_p: GamePlatform = g.rings.find_platform("exitFar")
	await stand_on("exitFar", 0.0)
	expect(g.act2.entering and not g.ending.done, "기록 + L3 → 캡슐에 바로 탑승")
	await frames(60)
	expect(g.player.radius > exit_p.home["radius"] + 100.0, "캡슐이 솟아오름")
	await wait_until(func() -> bool: return g.act2.active and not g.act2.entering, 600)
	expect(g.act2.active, "에르고 링 시작")
	await frames(30)
	expect(on_name() == "r2Dock", "착지 갑판에 내려섬 (%s)" % on_name())
	expect(g.act2.authority, "관리자 권한이 있음")
	expect(not Flight.open and not Flight.belt and Flight.rest == null, "비행 상태가 꺼짐")
	expect(absf(g.player.radius - g.rings.find_platform("r2Dock").radius) < 5.0 and float(g.view["sky"]) < 0.5, "카메라가 비행 모양에서 돌아옴 (%.2f)" % float(g.view["sky"]))
	var act1_shown: int = 0
	for p in g.rings.platforms:
		if p.act == 1 and p.radius != INF:
			act1_shown += 1
	expect(act1_shown == 0, "1막·하늘 발판은 모두 사라짐 (%d개 남음)" % act1_shown)
	g.act2.authority = false

	print("--- 블랙홀은 붕괴 사이에도 부푼다 ---")
	var s0: float = g.hole.size
	await frames(300)
	expect(g.hole.size > s0 + 3.0, "5초 동안 %.1f → %.1f" % [s0, g.hole.size])

	print("--- 숨은 안정탑: 권한 없이는 잠김 ---")
	await put_on("r2AnchorBase")
	await use("anchor_base", "anchor")
	expect(g.act2.finale == "", "관리자 권한이 없으면 안정탑이 깨어나지 않음")

	print("--- 전력 분배(루트 분기) ---")
	await put_on("r2Control")
	await use("power", "control")
	expect(g.act2.power == "orbit", "E → 궤도 고리 가동")
	await use("power", "control")
	expect(g.act2.power == "wave", "다시 E → 중력파 발생기 가동")

	print("--- 부표 퍼즐(당기기): 블록이 와서 클램프에 물리고 다리가 됨 ---")
	await put_on("r2Control")
	var buoy: GamePlatform = g.rings.find_platform("r2BuoyE")
	expect(buoy.weight == "light", "부표는 가벼운 블록")
	await stand_on("r2U3", 30.0)
	expect(on_name() == "r2U3", "U3 위 (%s)" % on_name())
	var player_before: float = g.player.angle_around
	gun_at("r2BuoyE", "pull")
	var locked: bool = await wait_until(func() -> bool: return g.act2.sockets.is_solved("bridgeE"), 300)
	await gun_off()
	expect(locked, "좌클릭으로 당기면 부표가 클램프에 물림")
	expect(absf(g.player.angle_around - player_before) * 2500.0 < 20.0, "당기는 동안 주인공은 제자리(사물이 움직임)")
	expect(buoy.weight == "fixed", "물린 부표는 고정 발판이 됨")
	await stand_on("r2BuoyE", 0.0)
	expect(on_name() == "r2BuoyE", "부표 위에 설 수 있음")
	await put_on("r2Control")
	var cfg0: Dictionary = Act2Map.SOCKETS[0]
	expect(absf(Easing.wrap_angle(buoy.angle - float(cfg0["deg"]) * PI / 180.0)) * buoy.radius < 2.0, "쓰러져 다시 시작해도 부표는 클램프에 남음")

	print("--- 동쪽 중계소(밀기): 아래 턱에서 위로 밀어 소켓에 ---")
	await put_on("r2RelayE")
	await use("relay", "east")
	expect(not g.act2.relay_on("east"), "처음엔 회로가 끊겨 있음")
	var mark: Dictionary = Act2Map.MARKS[0]
	await stand_on(String(mark["on"]), float(mark["x"]))
	expect(on_name() == "r2RelayEL", "표시된 턱 위 (%s)" % on_name())
	gun_at("r2CoilE", "push")
	var east_ok: bool = await wait_until(func() -> bool: return g.act2.relay_on("east"), 360)
	await gun_off()
	expect(east_ok, "우클릭으로 밀어 올린 코일이 소켓에 물림")
	expect(on_name() == "r2RelayEL", "미는 동안 주인공은 그대로 (%s)" % on_name())

	print("--- 서쪽 중계소: 멀리 있는 코일을 당겨 오고, 아래에서 밀어 올림 ---")
	await put_on("r2RelayW")
	var coil_w: GamePlatform = g.rings.find_platform("r2CoilW")
	var hub_w: GamePlatform = g.rings.find_platform("r2RelayW")
	await stand_on("r2RelayW", hub_w.length * 0.5 - 30.0)
	gun_at("r2CoilW", "pull")
	var docked: bool = await wait_until(func() -> bool:
		var dx: float = absf(Easing.wrap_angle(coil_w.angle - hub_w.end)) * hub_w.radius
		return dx < 70.0 and absf(coil_w.radius - hub_w.radius) < 20.0, 360)
	await gun_off()
	expect(docked, "당긴 코일이 중계소 옆에 붙음")
	await frames(30)
	expect(not g.act2.relay_on("west"), "당기기만으로는 회로가 이어지지 않음")
	await stand_on("r2RelayWL", 10.0)
	gun_at("r2CoilW", "push")
	var west_ok: bool = await wait_until(func() -> bool: return g.act2.relay_on("west"), 360)
	await gun_off()
	expect(west_ok, "아래 턱에서 밀어 올려 소켓에 물림")
	expect(g.act2.relay_count == 2, "중계소 회로 2/2")

	print("--- 코일 재배치 ---")
	await put_on("r2RelayE")
	g.act2.sockets.solved.erase("relayE")
	var coil_e: GamePlatform = g.rings.find_platform("r2CoilE")
	coil_e.weight = "light"
	coil_e.home = (g.act2.sockets.item("relayE")["home"] as Dictionary).duplicate()
	coil_e.angle += 0.05
	await use("relay", "east")
	expect(absf(Easing.wrap_angle(coil_e.angle - float(coil_e.home["angle"]))) < 0.001, "E로 엇나간 코일을 처음 자리로 불러옴")
	g.act2.sockets._lock(g.act2.sockets.item("relayE"))

	print("--- 발사탑 기단: 조건이 모자라면 직결 불가 ---")
	await put_on("r2Shuttle")
	await use("launch_base", "launch")
	expect(g.act2.finale == "", "코어 0기로는 시작되지 않음")

	print("--- 코어 ---")
	await put_on("r2Alpha")
	await use("core", "alpha")
	expect(bool(g.act2.cores.get("alpha", false)), "α 코어 확보")
	expect(g.rings.find_platform("r2Lift1").radius != INF, "α 비상 승강 블록이 나타남")
	await put_on("r2Beta")
	await use("core", "beta")
	expect(g.act2.core_count == 2 and g.act2.launch_ready(), "코어 2기 + 중계소 2곳 = 직결 가능")

	print("--- 중력 투석기 ---")
	await put_on("r2Alpha")
	await use("sling", "alpha")
	expect(g.act2.sling.active, "투석기 출발")
	var pressed: bool = false
	for i in range(900):
		await frames(1)
		if g.act2.sling.in_window and not pressed:
			g.act2.on_space()
			pressed = true
		if not g.act2.sling.active and g.player.grounded:
			break
	expect(pressed and on_name() == "r2T1", "Space로 스윙 성공 → 서쪽 착지대 (%s)" % on_name())

	print("--- 마지막 등반: 블랙홀이 탑을 따라 올라옴 ---")
	await put_on("r2Shuttle")
	await use("launch_base", "launch")
	expect(g.act2.finale == "launch", "직결 → 발사 시퀀스 시작")
	await frames(240)
	var h1: float = g.hole.size
	await frames(120)
	expect(g.hole.size > h1 + 40.0, "블랙홀이 빠르게 쫓아옴 (%.0f → %.0f)" % [h1, g.hole.size])
	await stand_on("r2KMid", 0.0)
	await frames(10)
	expect(g.opening.checkpoint.name == "r2KMid", "탑 중층이 거점이 됨")
	var deaths0: int = g.ending.deaths
	g.player.radius = g.hole.size - 10.0
	await frames(120)
	expect(g.ending.deaths > deaths0, "블랙홀에 닿으면 빨려 들어감")
	expect(on_name() == "r2KMid", "탑 중층에서 다시 시작 (%s)" % on_name())
	expect(g.hole.size <= g.rings.find_platform("r2KMid").home["radius"] - Act2Map.FINALE_HEAD + 1.0, "블랙홀이 중층 아래로 물러남 (%.0f)" % g.hole.size)
	await use("shuttle", "shuttle")
	expect(g.act2.launching >= 0.0, "발사대에서 셔틀 점화")
	await wait_until(func() -> bool: return g.ending.done, 300)
	expect(g.ending.done and g.ending.name_label.text == "귀향", "코어 2기 결말: 귀향 (%s)" % g.ending.name_label.text)

	print("--- 결말 뒤 2막 다시 ---")
	await frames(100)
	g.act2.restart_act()
	await frames(30)
	expect(g.act2.active and g.act2.finale == "" and g.act2.core_count == 0 and g.act2.relay_count == 0, "2막 처음 상태로")
	expect(buoy.weight == "light" and not g.act2.sockets.is_solved("bridgeE"), "퍼즐 블록도 원래대로")

	print("--- 늦으면: 아래층이 삼켜지고, 가까운 살아 있는 거점에서 다시 ---")
	g.act2.cores = {"alpha": true, "beta": true}
	await put_on("r2Control")
	g.act2.stage = 4
	g.act2.time = 405.0
	g.hole.size = 1720.0
	g.hole.swell_from = 1720.0
	g.hole.swell_to = 1720.0
	var swept: bool = await wait_until(func() -> bool: return g.act2.stage >= 5, 60 * 25)
	expect(swept, "붕괴 5단계")
	expect(g.act2.swallowed.has("r2Dock") and g.act2.swallowed.has("r2Beta") and g.act2.swallowed.has("r2T1"), "착지 갑판·β·서쪽 착지대가 삼켜짐")
	expect(g.rings.find_platform("r2Gallery").radius != INF and g.rings.find_platform("r2Control").radius != INF, "상층 회랑과 관제실은 남음")
	g.opening.checkpoint = g.rings.find_platform("r2Dock")
	g.restart()
	await frames(20)
	expect(g.opening.checkpoint.name != "r2Dock" and g.act2.is_shown(g.opening.checkpoint), "삼켜진 갑판 대신 살아 있는 거점 (%s)" % g.opening.checkpoint.name)
	expect(not g.act2.failed, "코어 2기를 들고 있으면 아직 실패가 아님")

	print("--- 코어를 더 모을 수 없으면 실패 ---")
	g.act2.restart_act()
	await frames(20)
	g.act2.cores = {"beta": true}
	g.hole.size = 1720.0
	g.hole.swell_from = 1720.0
	g.hole.swell_to = 1720.0
	await frames(30)
	expect(g.act2.failed, "α·γ가 삼켜져 코어 2기를 채울 수 없음 → 실패 판정")
	await wait_until(func() -> bool: return g.ending.done, 400)
	expect(g.ending.done and g.ending.name_label.text == "링 추락", "실패 결말: 링 추락 (%s)" % g.ending.name_label.text)

	print("--- 최종 붕괴: 기단이 삼켜지면 실패 ---")
	await frames(100)
	g.act2.restart_act()
	await frames(20)
	g.act2.cores = {"alpha": true, "beta": true}
	await put_on("r2Gallery")
	g.act2.stage = 5
	g.act2.time = 505.0
	g.hole.size = 2060.0
	g.hole.swell_from = 2060.0
	g.hole.swell_to = 2060.0
	await wait_until(func() -> bool: return g.ending.done, 60 * 30)
	expect(g.act2.swallowed.has("r2Shuttle"), "최종 붕괴에 발사탑 기단이 삼켜짐")
	expect(g.ending.done and g.ending.name_label.text == "링 추락", "직결하지 못했으면 실패 (%s)" % g.ending.name_label.text)

	print("--- L3 관리자 전용선 → 숨은 결말 ---")
	await frames(100)
	g.begin_again()
	await frames(20)
	g.opening.pickup.enter("done")
	g.opening.pickup.time_scale = 1.0
	g.opening.checkpoint = g.fork
	g.restart()
	await frames(20)
	g.act2.begin_from_exit(EndingsData.ENDINGS[3])
	await wait_until(func() -> bool: return g.act2.active and not g.act2.entering, 400)
	expect(g.act2.authority, "L3로 오면 관리자 권한")
	g.act2.cores = {"alpha": true, "gamma": true}
	await put_on("r2AnchorBase")
	await use("anchor_base", "anchor")
	expect(g.act2.finale == "anchor", "권한 + 코어 2기 → 안정장치 재기동 (중계소 없이도)")
	await put_on("r2Zenith")
	await use("anchor", "anchor")
	expect(g.act2.launching >= 0.0, "천정 제어실에서 닻 내리기")
	await wait_until(func() -> bool: return g.ending.done, 300)
	expect(g.ending.done and g.ending.name_label.text == "닻 내림", "숨은 결말: 닻 내림 (%s)" % g.ending.name_label.text)
	expect(g.hole.size < 2000.0, "블랙홀이 가라앉음 (%.0f)" % g.hole.size)

	print("--- 처음부터(R) ---")
	g.begin_again()
	await frames(20)
	expect(not g.act2.active, "1막 처음으로 돌아감")
	var act2_shown: int = 0
	for p in g.rings.platforms:
		if p.act == 2 and p.radius != INF:
			act2_shown += 1
	expect(act2_shown == 0, "1막에서는 2막 발판이 숨겨짐 (%d개)" % act2_shown)
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
