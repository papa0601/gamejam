extends SceneTree

# 2막 발판 사이를 실제 물리(PolarPhysics)로 건널 수 있는지 확인한다.
# 실행: Godot --headless --path godot -s res://tests/reach_test.gd

const HOLDS: Array[float] = [0.0, 0.06, 0.12, 0.2, 0.3]
const LETGO: Array[float] = [99.0, 0.15, 0.3, 0.45, 0.6, 0.8]
const RUNUP: Array[float] = [6.0, 30.0, 70.0]

var rings: Rings
var act2: Array[GamePlatform] = []
var fails: int = 0


func _init() -> void:
	rings = Rings.new()
	for p in rings.platforms:
		if p.act == 2 and p.unlock == "" and not p.name.contains("-"):
			act2.append(p)
	var two: Array = [
		["r2Dock", "r2A1"], ["r2A1", "r2A2"], ["r2A2", "r2A3"], ["r2A3", "r2Control"], ["r2Control", "r2B1"],
		["r2Alpha", "r2E1"], ["r2E1", "r2E2"], ["r2E4", "r2Shuttle"], ["r2E3", "r2G2"],
		["r2Shuttle", "r2W1"], ["r2W2", "r2W3"], ["r2W3", "r2W4"], ["r2W4", "r2W5"], ["r2W5", "r2Beta"],
		["r2Beta", "r2V1"], ["r2V1", "r2WV1"], ["r2V2", "r2V3"], ["r2V3", "r2WV2"], ["r2V4", "r2Dock"],
		["r2L4", "r2L5"], ["r2L5", "r2Catch2"], ["r2Catch2", "r2L6"], ["r2L6", "r2L7"], ["r2L7", "r2L8"], ["r2L8", "r2Gamma"],
		# 확장: 동쪽 중계소, 상층 회랑, 서쪽 중계소, 발사탑, 안정탑
		["r2Control", "r2U1"], ["r2U1", "r2U2"], ["r2U2", "r2U3"], ["r2RelayEL", "r2T2"],
		["r2T2", "r2C1"], ["r2CH", "r2Gallery"], ["r2Gallery", "r2C3"], ["r2C4", "r2Shuttle"],
		["r2Beta", "r2X1"], ["r2T1", "r2Y1"], ["r2Y1", "r2Y2"], ["r2Y2", "r2RelayW"],
		["r2RelayW", "r2D1"], ["r2DH", "r2Spur"], ["r2Spur", "r2D3"], ["r2D4", "r2D5"], ["r2D5", "r2Archive"],
		["r2Shuttle", "r2A6"], ["r2A6", "r2Archive"],
		["r2K1", "r2K2"], ["r2K2", "r2K3"], ["r2K3", "r2K4"], ["r2K4", "r2KMid"], ["r2K5", "r2K6"], ["r2K7", "r2Pad"],
		["r2H1", "r2H2"], ["r2H2", "r2H3"], ["r2H3", "r2AnchorBase"],
		["r2Z1", "r2Z2"], ["r2Z3", "r2ZMid"], ["r2Z4", "r2Z5"], ["r2Z5", "r2Z6"], ["r2Z6", "r2Zenith"],
	]
	var one: Array = [
		["r2Dock", "r2L1"], ["r2L1", "r2L2"], ["r2L2", "r2L3"], ["r2L3", "r2L4"],
		["r2T2", "r2BH"], ["r2BH", "r2Alpha"], ["r2E3", "r2E2"],
		["r2RelayE", "r2RelayEL"], ["r2X1", "r2V1"], ["r2ZO-0", "r2Z3"],
	]
	# 바로 위로 뛰어 올라가는 곳(한 발판이 다른 발판 위에 겹쳐 있음)
	var up: Array = [
		["r2RelayEL", "r2RelayE"], ["r2RelayWL", "r2RelayW"], ["r2X1", "r2T1"],
		["r2Shuttle", "r2K1"], ["r2Dock", "r2H1"], ["r2AnchorBase", "r2Z1"],
	]
	print("--- 양방향 ---")
	for pair in two:
		check(pair[0], pair[1], 640.0, true)
		check(pair[1], pair[0], 640.0, true)
	print("--- 한 방향(내려가기) ---")
	for pair in one:
		check(pair[0], pair[1], 640.0, true)
	print("--- 바로 위로 ---")
	for pair in up:
		check_up(pair[0], pair[1], true)
	print("--- 하부는 붕괴 1단계(블랙홀 1000)에서도 ---")
	for pair in [["r2L4", "r2L5"], ["r2L7", "r2L8"], ["r2L8", "r2Gamma"]]:
		check(pair[0], pair[1], 1000.0, true)
	print("--- 중력파: 꺼지면(제자리) 막히고, 켜져서 다가오면 건넌다 ---")
	check("r2WV1", "r2V2", 640.0, false)
	check("r2V2", "r2WV1", 640.0, false)
	shifted("r2WV1", func() -> void:
		check("r2WV1", "r2V2", 640.0, true)
		check("r2V2", "r2WV1", 640.0, true)
	)
	print("--- 위층 중력파(항상 움직임): 다가왔을 때만 ---")
	check("r2C3", "r2CW", 640.0, true)
	check("r2CW", "r2C4", 640.0, false)
	shifted("r2CW", func() -> void: check("r2CW", "r2C4", 640.0, true))
	check("r2DW", "r2D4", 640.0, true)
	check("r2D3", "r2DW", 640.0, false)
	shifted("r2DW", func() -> void: check("r2D3", "r2DW", 640.0, true))
	check("r2K6", "r2KW", 640.0, true)
	check("r2KW", "r2K7", 640.0, false)
	shifted("r2KW", func() -> void: check("r2KW", "r2K7", 640.0, true))
	print("--- 중력건 없이는 못 건너야 하는 곳 ---")
	check("r2E3", "r2E4", 640.0, false)
	check("r2W1", "r2WH", 640.0, false)
	check("r2WH", "r2W2", 640.0, false)
	check("r2C2", "r2CH", 640.0, false)
	check("r2D2", "r2DH", 640.0, false)
	check_up("r2KMid", "r2K5", false)
	check("r2KMid", "r2K5", 640.0, false)
	check("r2ZMid", "r2Z4", 640.0, false)
	print("--- 부표 퍼즐: 클램프에 물리기 전엔 못 건너고, 물린 뒤엔 건넌다 ---")
	check("r2U3", "r2RelayE", 640.0, false)
	check("r2RelayE", "r2U3", 640.0, false)
	var buoy: GamePlatform = rings.find_platform("r2BuoyE")
	var cfg: Dictionary = Act2Map.SOCKETS[0]
	buoy.home["angle"] = float(cfg["deg"]) * PI / 180.0
	buoy.home["radius"] = float(cfg["radius"])
	buoy.weight = "fixed"
	buoy.reset()
	act2.append(buoy)
	check("r2U3", "r2BuoyE", 640.0, true)
	check("r2BuoyE", "r2RelayE", 640.0, true)
	check("r2RelayE", "r2BuoyE", 640.0, true)
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)


func shifted(name: String, body: Callable) -> void:
	var wv: GamePlatform = rings.find_platform(name)
	wv.angle += GimmickTuning.WAVE_SHIFT / wv.radius
	body.call()
	wv.angle -= GimmickTuning.WAVE_SHIFT / wv.radius


func report(from_name: String, to_name: String, ok: bool, want: bool, how: String) -> void:
	var good: bool = ok == want
	if not good:
		fails += 1
	print("%s %-12s -> %-12s  %s  %s" % ["  " if good else "XX", from_name, to_name, "건넘" if ok else "못 건넘", how])


func find(name: String) -> GamePlatform:
	var p: GamePlatform = rings.find_platform(name)
	if name.contains("-"):
		# 파편 고리의 조각: 고리의 오른쪽 끝(내릴 자리)에 놓고 본다
		if not act2.has(p):
			act2.append(p)
		for orbit in rings.orbits:
			if (orbit["cars"] as Array).has(p):
				p.angle = float(orbit["middle"]) + (float(orbit["span"]) * 0.5) / float(orbit["radius"])
	return p


func check(from_name: String, to_name: String, hole: float, want: bool) -> void:
	var a: GamePlatform = find(from_name)
	var b: GamePlatform = find(to_name)
	var dir: float = signf(Easing.wrap_angle(b.angle - a.angle))
	var ok: bool = false
	var how: String = ""
	for run in RUNUP:
		for hold in HOLDS:
			for letgo in LETGO:
				if attempt(a, b, dir, hole, run, hold, letgo):
					ok = true
					how = "run %d hold %.2f letgo %.2f" % [run, hold, letgo]
					break
			if ok:
				break
		if ok:
			break
	report(from_name, to_name, ok, want, how)


func check_up(from_name: String, to_name: String, want: bool) -> void:
	# a에 서서 b 가운데 쪽 자리에서 위로 뛴다(겹친 발판)
	var a: GamePlatform = rings.find_platform(from_name)
	var b: GamePlatform = rings.find_platform(to_name)
	var ok: bool = false
	var how: String = ""
	var lim: float = a.length * 0.5 / a.radius - 0.002
	for x in [0.0, -30.0, 30.0, -55.0, 55.0]:
		for steer in [0.0, 1.0, -1.0]:
			var off: float = clampf(Easing.wrap_angle(b.angle - a.angle) + float(x) / a.radius, -lim, lim)
			if attempt_up(a, b, a.angle + off, float(steer)):
				ok = true
				how = "x %d steer %d" % [x, steer]
				break
		if ok:
			break
	report(from_name, to_name, ok, want, how)


func attempt_up(a: GamePlatform, b: GamePlatform, angle: float, steer: float) -> bool:
	var body: PolarPhysics.GhostBody = PolarPhysics.GhostBody.new()
	body.angle_around = angle
	body.radius = a.radius
	body.peak = a.radius
	body.grounded = true
	body.standing_on = a
	body.jump_buffer = PolarPhysics.JUMP_BUFFER_TIME
	var t: float = 0.0
	while t < 3.0:
		PolarPhysics.step_body(body, PolarPhysics.STEP, 640.0, {"direction": steer if t > 0.1 else 0.0, "jump_held": t < 0.35}, act2)
		t += PolarPhysics.STEP
		if body.grounded and body.standing_on == b:
			return true
		if t > 0.2 and body.grounded and body.standing_on == a:
			return false
	return false


func attempt(a: GamePlatform, b: GamePlatform, dir: float, hole: float, run: float, hold: float, letgo: float) -> bool:
	var body: PolarPhysics.GhostBody = PolarPhysics.GhostBody.new()
	var edge: float = a.end if dir > 0.0 else a.start
	body.angle_around = edge - dir * run / a.radius
	body.radius = a.radius
	body.peak = a.radius
	body.grounded = true
	body.standing_on = a
	body.speed_around = dir * PolarPhysics.RUN_SPEED
	body.coyote = PolarPhysics.COYOTE_TIME
	var t: float = 0.0
	var jumped: bool = false
	var left_ground: float = -1.0
	while t < 4.0:
		var on_a: bool = body.grounded and body.standing_on == a
		if on_a and not jumped and absf(Easing.wrap_angle(body.angle_around - edge)) * a.radius < 4.0:
			body.jump_buffer = PolarPhysics.JUMP_BUFFER_TIME
			jumped = true
		if jumped and left_ground < 0.0 and not body.grounded:
			left_ground = t
		var air: float = t - left_ground if left_ground >= 0.0 else 0.0
		var steer: float = dir if (left_ground < 0.0 or air < letgo) else 0.0
		var holding: bool = jumped and (left_ground < 0.0 or air < hold)
		PolarPhysics.step_body(body, PolarPhysics.STEP, hole, {"direction": steer, "jump_held": holding}, act2)
		t += PolarPhysics.STEP
		if body.grounded and body.standing_on == b:
			return true
		if body.grounded and body.standing_on != a and body.standing_on != null:
			return false
		if body.radius < minf(a.radius, b.radius) - 600.0:
			return false
		if jumped and left_ground < 0.0 and t > 1.5:
			return false
	return false
