class_name Act2
extends RefCounted

# =====================================================================
#  2막: 에르고 링 붕괴
#  관측실 기록을 찾고 L3 출구(관리자 전용선)로 나가면 끊김 없이 이어진다. 폭주를 멈추러 되돌아가는 특별 결말이다.
#  링 곳곳을 돌아다니며 탈출 조건을 채운다.
#  - 보통 결말: 코어 2기 + 동·서 중계소 회로(중력건 퍼즐) → 발사탑 기단에서 직결 → 꼭대기 발사대까지 등반.
#  - 숨은 결말: L3로 들어와 관리자 권한이 있으면, 축퇴 안정탑 기단에서 코어 2기로 재기동 → 천정 제어실까지 등반.
#  - 관제실/발사탑 기단의 분배기로 궤도 고리와 중력파 발생기 중 한쪽에만 전력을 보낸다(루트 분기).
#  - 블랙홀은 계속 조금씩 부풀고, 정해진 때마다 크게 부풀어 낮은 발판을 삼킨다. 늦으면 그 길은 영영 사라진다.
#  - α와 β의 중력 투석기는 블랙홀을 스치며 링 반대편까지 던진다(스윙 점프).
#  죽으면 마지막으로 밟은 거점에서 다시 시작하지만, 시간과 삼켜진 발판은 되돌아오지 않는다.
# =====================================================================

const ANCHORED: String = "anchor"
const DEVICE_REACH: float = 44.0
const LAUNCH_TIME: float = 3.2
const PANEL_UP: float = 160.0
const FAIL_DELAY: float = 2.6
const POD_HALF: float = 24.0
const POD_UP: float = 66.0

var scene: Node
var world: Node2D
var hud: Act2Hud
var sling: Sling
var sockets: Act2Sockets
var art: Graphics2D
var devices: Array[Dictionary] = []

var active: bool = false
var entering: bool = false
var ride_clock: float = 0.0
var ride_swapped: bool = false
var ride_from: Dictionary = {}
var ride_top: Dictionary = {}
var ride_to: Dictionary = {}
var launching: float = -1.0
var ending_key: String = ""
var time: float = 0.0
var stage: int = 0
var surging: int = -1
var power: String = ""
var cores: Dictionary = {}
var unlocked: Dictionary = {}
var swallowed: Dictionary = {}
var finale_swallowed: Dictionary = {}
var fired: Dictionary = {}
var blackbox: bool = false
var authority: bool = false
var finale: String = ""
var failed: bool = false
var exit_info: Dictionary = {}
var deaths_before: int = 0
var near: Variant = null


func _init(game_scene: Node, world_node: Node2D, ui_parent: Node) -> void:
	scene = game_scene
	world = world_node
	art = Graphics2D.new()
	art.only_seen = true
	world.add_child(art)
	sling = Sling.new(scene, world, ui_parent)
	sockets = Act2Sockets.new(scene)
	hud = Act2Hud.new(scene, ui_parent)
	for d in Act2Map.DEVICES:
		var dev: Dictionary = d.duplicate()
		dev["platform"] = scene.rings.find_platform(String(d["on"]))
		var glow: Sprite2D = scene.assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
		glow.visible = false
		world.add_child(glow)
		dev["glow"] = glow
		devices.append(dev)
	scene.orbits.halted_cb = func(orbit: Dictionary) -> bool:
		return active and int(orbit.get("act", 1)) == 2 and String(orbit.get("power", "")) != "" and String(orbit["power"]) != power
	scene.wave.halted_cb = func(p: GamePlatform) -> bool:
		return active and p.act == 2 and p.power != "" and p.power != power


# ---------------------------------------------------------------- 진행 상태
var core_count: int:
	get:
		var n: int = 0
		for v in cores.values():
			if bool(v):
				n += 1
		return n

var relay_count: int:
	get:
		var n: int = 0
		for id in Act2Map.RELAYS.keys():
			if relay_on(String(id)):
				n += 1
		return n


func relay_on(id: String) -> bool:
	return sockets.is_solved(String(Act2Map.RELAYS[id]["socket"]))


func launch_ready() -> bool:
	return core_count >= Act2Map.CORES_NEEDED and relay_count >= Act2Map.RELAYS_NEEDED


func next_surge() -> Variant:
	if stage >= Act2Map.SURGES.size():
		return null
	return Act2Map.SURGES[stage]


func surge_pending() -> bool:
	return surging >= 0


func sling_ready() -> bool:
	return float(scene.hole.size) < Act2Map.SLING_LIMIT


var time_scale: float:
	get:
		return sling.time_scale if active else 1.0

var view_reach: float:
	get:
		if entering:
			return float(scene.player.radius) + 120.0
		if not active or not sling.active or sling.target == null:
			return 0.0
		return maxf(sling.from_radius, sling.target.radius) + 80.0

var danger: float:
	get:
		return sling.danger if active else 0.0

var busy: bool:
	get:
		return entering or launching >= 0.0 or (active and sling.active)


# ---------------------------------------------------------------- 1막 → 2막: 수송 캡슐
func begin_from_exit(ending: Dictionary) -> void:
	if entering or active:
		return
	exit_info = ending.duplicate()
	authority = String(ending.get("exit", "")) == "exitFar"
	entering = true
	ride_clock = 0.0
	ride_swapped = false
	var pl: Player = scene.player
	scene.gun.release(pl, true)
	ride_from = {"angle": pl.angle_around, "radius": pl.radius}
	_place_rider(pl, ride_from)
	scene.sound.play_tone("square", 0.12, 180.0, 120.0, 0.08)
	scene.delay_call(0.18, func() -> void: scene.sound.play_tone("triangle", 0.5, 220.0, 660.0, 0.07))
	scene.captions.show_caption({
		"name": EndingsData.BACK_NAME if authority else String(ending["name"]),
		"line": "기록의 서명이 확인됐습니다. 폭주를 멈추러, 다시 안으로" if authority else "수송 캡슐이 닫힙니다",
		"color": int(ending["color"]),
	})


func _step_ride(player: Player) -> bool:
	ride_clock += PolarPhysics.STEP
	var t: float = ride_clock
	var up_end: float = Act2Map.RIDE_CLOSE + Act2Map.RIDE_UP
	var pos: Dictionary = ride_from
	if not ride_swapped:
		if t >= Act2Map.RIDE_CLOSE:
			var u: float = clampf((t - Act2Map.RIDE_CLOSE) / Act2Map.RIDE_UP, 0.0, 1.0)
			if t - PolarPhysics.STEP < Act2Map.RIDE_CLOSE:
				_launch_pod()
			var e: float = u * u * u
			pos = {"angle": float(ride_from["angle"]) + 0.05 * e, "radius": float(ride_from["radius"]) + Act2Map.RIDE_RISE * e}
		if t >= up_end:
			_swap()
			pos = ride_top
	else:
		var d: float = t - up_end
		if d < Act2Map.RIDE_DOWN:
			var e2: float = 1.0 - pow(1.0 - d / Act2Map.RIDE_DOWN, 3.0)
			pos = {
				"angle": lerpf(float(ride_top["angle"]), float(ride_to["angle"]), e2),
				"radius": lerpf(float(ride_top["radius"]), float(ride_to["radius"]), e2),
			}
		elif d < Act2Map.RIDE_DOWN + Act2Map.RIDE_OPEN:
			pos = ride_to
		else:
			_release(player)
			return false
	_place_rider(player, pos)
	return true


func _place_rider(player: Player, pos: Dictionary) -> void:
	player.angle_around = float(pos["angle"])
	player.radius = float(pos["radius"])
	player.peak = player.radius
	player.fall_speed = 0.0
	player.speed_around = 0.0
	player.grounded = false
	player.locked = true
	player.tilt = 0.0


func _launch_pod() -> void:
	# 캡슐이 솟아오르는 순간: 1막 시설이 등 뒤에서 무너져 내린다.
	scene.sound.play_tone("sawtooth", 1.3, 70.0, 520.0, 0.08)
	scene.shake_camera(1.0, 0.006)
	for p in scene.rings.platforms:
		if p.act == 1 and p.radius != INF:
			p.collapse()


func _swap() -> void:
	ride_swapped = true
	scene.fade_in(0.8, Color(0.86, 0.95, 1.0))
	scene.sound.play_tone("triangle", 0.9, 1200.0, 300.0, 0.07)
	_begin_state()
	scene.restart()
	var dock: GamePlatform = scene.rings.find_platform(Act2Map.START)
	ride_to = {"angle": dock.angle + Act2Map.RIDE_LAND_X / dock.radius, "radius": dock.radius}
	ride_top = {"angle": float(ride_to["angle"]) - 0.06, "radius": dock.radius + Act2Map.RIDE_DROP}
	_arrive_caption()


func _release(player: Player) -> void:
	entering = false
	player.locked = false
	player.radius = float(ride_to["radius"]) + 2.0
	player.peak = player.radius
	player.fall_speed = 40.0
	player.grounded = false
	scene.sound.play_land(0.6)
	scene.sound.play_tone("square", 0.1, 140.0, 200.0, 0.06)


func _arrive_caption() -> void:
	scene.captions.show_caption({"name": "에르고 링", "line": "코어 2기를 모아 안정탑을 깨우세요. 폭주를 멈출 수 있는 건 당신뿐입니다", "color": 0xffc46b})
	if authority:
		scene.delay_call(4.6, func() -> void:
			if active:
				scene.captions.show_caption({"name": "축퇴 안정탑", "line": "착지 갑판에서 왼쪽 위. 코어는 아래쪽 α(오른쪽)와 β(왼쪽)에 있습니다", "color": 0xffc46b})
				var lg: Dictionary = Act2Map.LOGS["authority"]
				hud.say(String(lg["title"]), lg["lines"])
		)


func skip_to(with_authority: bool = false) -> void:
	# 테스트용: 1막을 건너뛰고 2막부터.
	if scene.opening.pickup.state != "done":
		scene.opening.pickup.enter("done")
		scene.opening.pickup.time_scale = 1.0
	var pick: int = 3 if with_authority else 0
	exit_info = EndingsData.ENDINGS[pick].duplicate()
	authority = with_authority
	entering = false
	enter()


func _begin_state() -> void:
	active = true
	launching = -1.0
	ending_key = ""
	time = 0.0
	stage = 0
	surging = -1
	power = ""
	cores = {}
	unlocked = {}
	swallowed = {}
	finale_swallowed = {}
	fired = {}
	blackbox = false
	finale = ""
	failed = false
	near = null
	deaths_before = scene.ending.deaths
	scene.ending.resume()
	scene.hole.enter_scripted(Act2Map.START_SIZE)
	scene.booster.act = 2
	scene.opening.checkpoint = scene.rings.find_platform(Act2Map.START)
	scene.opening.learned = true
	scene.opening.climbed = true
	sling.reset()
	sockets.reset_all()
	hud.close_card()
	hud.hide_all()


func enter() -> void:
	entering = false
	_begin_state()
	scene.restart(Color.BLACK)
	scene.fade_in(1.4, Color.BLACK)
	_arrive_caption()


func leave() -> void:
	active = false
	entering = false
	launching = -1.0
	finale = ""
	scene.booster.act = 1
	sling.reset()
	sockets.reset_all()
	hud.hide_all()
	art.clear()
	for dev in devices:
		(dev["glow"] as Sprite2D).visible = false


func restart_act() -> void:
	scene.ending.resume()
	enter()


# ---------------------------------------------------------------- 세계 상태
func is_shown(p: GamePlatform) -> bool:
	if p.act != 2:
		return false
	var base: String = p.name.trim_suffix("Roof")
	if swallowed.has(p.name) or swallowed.has(base) or finale_swallowed.has(p.name) or finale_swallowed.has(base):
		return false
	if p.unlock != "" and not bool(unlocked.get(p.unlock, false)):
		return false
	return true


func reveal() -> void:
	for p in scene.rings.platforms:
		if is_shown(p):
			if p.radius == INF:
				p.reset()
		else:
			p.vanish()
	var cp: GamePlatform = scene.opening.checkpoint
	if cp == null or cp.act != 2 or not is_shown(cp) or cp.radius == INF:
		scene.opening.checkpoint = _nearest_hub(cp)


func _nearest_hub(from: GamePlatform) -> GamePlatform:
	# 거점이 삼켜졌을 때: 살아 있는 거점 가운데 가장 가까운 곳
	var start: GamePlatform = scene.rings.find_platform(Act2Map.START)
	var origin: GamePlatform = from if (from != null and from.act == 2) else start
	var safe: float = float(scene.hole.size) + Act2Map.SWALLOW_MARGIN + 30.0
	var best: GamePlatform = null
	var best_d: float = INF
	for hub_name in Act2Map.HUBS.keys():
		var p: GamePlatform = scene.rings.find_platform(String(hub_name))
		if p == null or not is_shown(p) or float(p.home["radius"]) < safe:
			continue
		var d: float = absf(Easing.wrap_angle(float(p.home["angle"]) - float(origin.home["angle"]))) * float(origin.home["radius"]) + absf(float(p.home["radius"]) - float(origin.home["radius"]))
		if d < best_d:
			best = p
			best_d = d
	return best if best != null else start


func on_restart() -> void:
	if not active:
		return
	sling.reset()
	near = null
	scene.gun.charge(0.5)
	if finale != "":
		# 마지막 등반 중 쓰러지면: 블랙홀이 탑의 마지막 거점 아래로 물러나고, 그사이 삼켜진 발판은 돌아온다
		finale_swallowed.clear()
		var cp: GamePlatform = scene.opening.checkpoint
		var hole: Chase = scene.hole
		hole.size = minf(float(hole.size), float(cp.home["radius"]) - Act2Map.FINALE_HEAD)
		hole.warning = 0.0
		hole.swell_from = hole.size
		hole.swell_to = hole.size
		reveal()


func swallow_check(p: GamePlatform) -> void:
	if p.act != 2 or p.radius == INF or p.collapsing > 0.0:
		return
	var line: float = float(scene.hole.size) + Act2Map.SWALLOW_MARGIN
	if p.radius >= line:
		return
	p.collapse()
	if float(p.home["radius"]) >= line:
		return
	if finale != "":
		finale_swallowed[p.name] = true
		return
	swallowed[p.name] = true
	if Act2Map.HUBS.has(p.name):
		scene.captions.show_caption({"name": String(Act2Map.HUBS[p.name]["name"]) + " 추락", "line": "지평선으로 떨어졌습니다. 이 길은 더 이상 쓸 수 없습니다", "color": 0xff6a5a})
		hud.say("붕괴 경보", ["[경보] %s — 지평선으로 추락." % String(Act2Map.HUBS[p.name]["name"])])


# ---------------------------------------------------------------- 매 스텝
# true를 돌려주면 주인공을 직접 옮겼거나 묶어 둔 것(물리 이동을 건너뛴다)
func step(dt: float, player: Player) -> bool:
	if entering:
		return _step_ride(player)
	if not active or scene.ending.done:
		return false
	if launching >= 0.0:
		launching += PolarPhysics.STEP
		player.locked = true
		player.modulate.a = maxf(0.0, 1.0 - launching / 0.6)
		if ending_key == "anchor":
			var hole: Chase = scene.hole
			hole.size = lerpf(float(hole.size), Act2Map.START_SIZE, 1.0 - exp(-1.2 * PolarPhysics.STEP))
			hole.swell_from = hole.size
			hole.swell_to = hole.size
		if launching >= LAUNCH_TIME:
			_finish(ending_key)
		return true
	time += dt
	_step_events()
	if finale != "":
		_step_finale(dt, player)
	else:
		_step_surges(dt)
	for cfg in sockets.step(dt, self):
		_socket_done(cfg)
	var carried: bool = sling.step(dt, player)
	near = null if (carried or not player.alive) else _find_device(player)
	if finale == "" and not failed:
		_check_fail()
	return carried


func _step_events() -> void:
	for i in range(Act2Map.EVENTS.size()):
		var ev: Dictionary = Act2Map.EVENTS[i]
		if fired.has(i) or time < float(ev["at"]):
			continue
		fired[i] = true
		if ev.has("log"):
			var lg: Dictionary = Act2Map.LOGS[String(ev["log"])]
			hud.say(String(lg["title"]), lg["lines"])
		if ev.has("say"):
			hud.say(String(ev["say"]["title"]), ev["say"]["lines"])
		if ev.has("cap"):
			scene.captions.show_caption(ev["cap"])
		if ev.has("shake"):
			scene.shake_camera(1.2, float(ev["shake"]))
			scene.sound.play_tone("sawtooth", 1.2, 90.0, 30.0, 0.1)


func _step_surges(dt: float) -> void:
	var hole: Chase = scene.hole
	if surging >= 0:
		if hole.warning <= 0.0 and not hole.swelling:
			stage = surging + 1
			surging = -1
			hole.size = maxf(float(hole.size), float(hole.swell_to))
			if stage == 3:
				hud.say("자동 방송", ["[자동 방송] 중력 투석기 궤도 계산 불가. 투석기 정지."])
		return
	if hole.warning <= 0.0 and not hole.swelling:
		# 붕괴 사이에도 조금씩 부푼다
		hole.size += Act2Map.CREEP * dt
		hole.swell_from = hole.size
		hole.swell_to = hole.size
	var next: Variant = next_surge()
	if next == null:
		return
	if time >= float(next["at"]) - float(next["warn"]):
		surging = stage
		hole.surge(float(next["size"]), float(next["warn"]), float(next["swell"]))
		scene.captions.show_caption({"name": String(next["name"]), "line": String(next["line"]), "color": 0xff6a5a})
		hud.say("붕괴 경보", ["[경보] %s. %d초 뒤 블랙홀이 팽창합니다." % [String(next["name"]), int(next["warn"])], "[경보] 붉게 깜빡이는 발판에서 벗어나십시오."])


func _step_finale(dt: float, player: Player) -> void:
	# 마지막 등반: 블랙홀이 주인공을 쫓아 탑을 올라온다
	var hole: Chase = scene.hole
	if hole.warning > 0.0 or hole.swelling or not player.alive:
		return
	var gap: float = player.radius - float(hole.size)
	var rate: float = Act2Map.FINALE_FAR_SPEED if gap > Act2Map.FINALE_FAR_GAP else Act2Map.FINALE_RISE
	hole.size += rate * dt
	hole.swell_from = hole.size
	hole.swell_to = hole.size


func _check_fail() -> void:
	# 마지막 탈출 지점이 모두 삼켜졌거나, 코어 2기를 더는 모을 수 없으면 실패
	var launch_gone: bool = swallowed.has("r2Shuttle")
	var anchor_gone: bool = swallowed.has("r2AnchorBase") or not authority
	var reachable: int = core_count
	var core_hubs: Dictionary = {"alpha": "r2Alpha", "beta": "r2Beta", "gamma": "r2Gamma"}
	for id in core_hubs.keys():
		if not bool(cores.get(id, false)) and not swallowed.has(String(core_hubs[id])):
			reachable += 1
	if not ((launch_gone and anchor_gone) or reachable < Act2Map.CORES_NEEDED):
		return
	failed = true
	scene.captions.show_caption({"name": "멈추지 못했다", "line": "안정탑이 지평선 너머로 사라졌습니다" if launch_gone else "코어를 더 모을 수 없습니다", "color": 0xff5a4a})
	scene.sound.play_tone("sawtooth", 2.0, 120.0, 30.0, 0.12)
	scene.delay_call(FAIL_DELAY, func() -> void:
		if active and failed and not scene.ending.done:
			_finish("fail")
	)


# ---------------------------------------------------------------- 장치
func _device_spot(dev: Dictionary) -> Dictionary:
	var p: GamePlatform = dev["platform"]
	return {"angle": p.angle + float(dev["x"]) / p.radius, "radius": p.radius}


func _find_device(player: Player) -> Variant:
	if not player.grounded or player.standing_on == null:
		return null
	for dev in devices:
		var p: GamePlatform = dev["platform"]
		if p != player.standing_on or p.radius == INF:
			continue
		var spot: Dictionary = _device_spot(dev)
		if absf(Easing.wrap_angle(player.angle_around - float(spot["angle"]))) * p.radius < DEVICE_REACH:
			return dev
	return null


func device_text(dev: Dictionary) -> String:
	match String(dev["kind"]):
		"log":
			return "단말 읽기"
		"power":
			if power == "orbit":
				return "전력 분배 → 중력파 발생기로 돌리기"
			elif power == "wave":
				return "전력 분배 → 궤도 고리로 돌리기"
			return "전력 분배 → 궤도 고리 가동"
		"core":
			var id: String = dev["id"]
			return ("%s (비어 있음)" if bool(cores.get(id, false)) else "%s 분리하기") % String(Act2Map.CORES[id]["name"])
		"sling":
			return "중력 투석기 탑승" if sling_ready() else "중력 투석기 (정지됨)"
		"relay":
			var rid: String = dev["id"]
			return "%s 회로 정상" % String(Act2Map.RELAYS[rid]["name"]) if relay_on(rid) else "코일 재배치 (처음 자리로)"
		"launch_base":
			if finale == "launch":
				return "발사 시퀀스 진행 중 — 위로!"
			return "코어 직결 (코어 %d/%d · 중계소 %d/%d)" % [core_count, Act2Map.CORES_NEEDED, relay_count, Act2Map.RELAYS_NEEDED]
		"shuttle":
			return "셔틀 점화" if finale == "launch" else "셔틀 (발사 시퀀스 대기)"
		"anchor_base":
			if not authority:
				return "안정탑 제어반 (관리자 권한 없음)"
			if finale == "anchor":
				return "재기동 진행 중 — 위로!"
			return "안정장치 재기동 (코어 %d/%d)" % [core_count, Act2Map.CORES_NEEDED]
		"anchor":
			return "닻 내리기" if finale == "anchor" else "천정 제어반 (잠김)"
		"blackbox":
			return "블랙박스 (회수함)" if blackbox else "블랙박스 회수"
	return ""


func device_color(dev: Dictionary) -> int:
	match String(dev["kind"]):
		"core":
			return int(Act2Map.CORES[String(dev["id"])]["color"])
		"sling":
			return 0xffd36b if sling_ready() else 0xff5a4a
		"launch_base", "shuttle":
			return 0x7dffb0 if (launch_ready() or finale == "launch") else 0xf4f8ff
		"relay":
			return 0x8ff3c8 if relay_on(String(dev["id"])) else 0xf4f8ff
		"anchor_base", "anchor":
			return 0xffc46b if authority else 0xff6a5a
		"power":
			return 0xffd98a if power != "wave" else 0x82f6f4
		"blackbox":
			return 0xd6a8ff
	return 0x9fd8ff


func on_interact() -> void:
	if not active or busy or scene.ending.done or near == null:
		return
	_use(near)


func on_space() -> void:
	if active:
		sling.on_space()


func _deny(title: String, lines: Array, cap: Dictionary = {}) -> void:
	scene.sound.play_tone("square", 0.2, 220.0, 150.0, 0.06)
	hud.say(title, lines)
	if not cap.is_empty():
		scene.captions.show_caption(cap)


func _use(dev: Dictionary) -> void:
	var kind: String = dev["kind"]
	var id: String = dev.get("id", "")
	match kind:
		"log":
			var lg: Dictionary = Act2Map.LOGS[id]
			hud.say(String(lg["title"]), lg["lines"])
			scene.sound.play_tone("triangle", 0.12, 660.0, 880.0, 0.06)
		"power":
			power = "wave" if power == "orbit" else "orbit"
			var orbit_on: bool = power == "orbit"
			scene.sound.play_tone("sawtooth", 0.5, 80.0, 320.0, 0.08)
			scene.delay_call(0.25, func() -> void: scene.sound.play_tone("triangle", 0.3, 440.0, 660.0, 0.07))
			scene.shake_camera(0.3, 0.003)
			scene.captions.show_caption({
				"name": "궤도 고리 가동" if orbit_on else "중력파 발생기 가동",
				"line": "동쪽(α)의 파편 고리가 돌기 시작합니다. 서쪽 중력파 발판은 멈춥니다" if orbit_on else "서쪽(β)의 중력파 발판이 움직입니다. 파편 고리는 멈춥니다",
				"color": 0xffd98a if orbit_on else 0x82f6f4,
			})
		"core":
			if bool(cores.get(id, false)):
				hud.say("수집로", ["[수집로] 코어 슬롯이 비어 있다."])
				return
			cores[id] = true
			_core_taken(id)
		"sling":
			if not sling_ready():
				_deny("자동 방송", ["[자동 방송] 투석기 정지."], {"name": "투석기 정지", "line": "블랙홀이 너무 커서 궤도를 계산할 수 없습니다. 다른 길로 가세요", "color": 0xff5a4a})
				return
			var cfg: Dictionary = Act2Map.SLINGS[id]
			var target: GamePlatform = scene.rings.find_platform(String(cfg["target"]))
			var fallback: GamePlatform = scene.rings.find_platform(String(cfg["fallback"]))
			if fallback != null and (fallback.radius == INF or not is_shown(fallback)):
				fallback = null
			sling.start(dev["platform"], float(dev["x"]), target, fallback, scene.player)
			scene.captions.show_caption({"name": "중력 투석기", "line": "가장 깊이 내려가 금색 고리가 겹칠 때 Space!", "color": 0xffd36b})
		"relay":
			if relay_on(id):
				var done: Dictionary = Act2Map.LOGS["relay_done"]
				hud.say(String(done["title"]), done["lines"])
				return
			sockets.recall(String(Act2Map.RELAYS[id]["socket"]))
			var lr: Dictionary = Act2Map.LOGS["relay_" + id]
			hud.say(String(lr["title"]), lr["lines"])
			scene.sound.play_tone("triangle", 0.3, 330.0, 520.0, 0.07)
			scene.captions.show_caption({"name": "코일 재배치", "line": "코일이 처음 자리로 돌아왔습니다. 중력건으로 소켓에 넣으세요", "color": 0x8ff3c8})
		"launch_base":
			if finale != "":
				return
			if not launch_ready():
				var lb: Dictionary = Act2Map.LOGS["launch_base"]
				var missing: Array = []
				if core_count < Act2Map.CORES_NEEDED:
					missing.append("코어 %d/%d" % [core_count, Act2Map.CORES_NEEDED])
				for rid in Act2Map.RELAYS.keys():
					if not relay_on(String(rid)):
						missing.append(String(Act2Map.RELAYS[rid]["name"]) + " 회로")
				_deny(String(lb["title"]), lb["lines"] + ["[발사탑] 부족: " + ", ".join(PackedStringArray(missing))],
					{"name": "직결 불가", "line": "부족: " + ", ".join(PackedStringArray(missing)), "color": 0xff9a4a})
				return
			_start_finale("launch")
		"shuttle":
			if finale != "launch":
				_deny("발사대", ["[발사대] 셔틀 '귀향'호 대기 중. 기단에서 코어를 직결해야 점화할 수 있다."])
				return
			_launch("full" if core_count >= 3 else "two")
		"anchor_base":
			if not authority:
				var al: Dictionary = Act2Map.LOGS["anchor_locked"]
				_deny(String(al["title"]), al["lines"], {"name": "관리자 권한 없음", "line": "이 탑은 관측실 기록을 가진 사람만 깨울 수 있습니다", "color": 0xff6a5a})
				return
			if finale != "":
				return
			if core_count < Act2Map.CORES_NEEDED:
				var ab: Dictionary = Act2Map.LOGS["anchor_base"]
				_deny(String(ab["title"]), ab["lines"] + ["[안정탑] 현재 코어 %d/%d." % [core_count, Act2Map.CORES_NEEDED]])
				return
			_start_finale("anchor")
		"anchor":
			if finale != "anchor":
				_deny("천정 제어실", ["[천정] 닻 제어반 잠김. 기단에서 안정장치를 재기동해야 한다." if authority else "[천정] 관리자 권한이 필요합니다."])
				return
			_launch("anchor")
		"blackbox":
			if blackbox:
				return
			blackbox = true
			var lg3: Dictionary = Act2Map.LOGS["archive"]
			hud.say(String(lg3["title"]), lg3["lines"])
			scene.captions.show_caption({"name": "블랙박스 원본", "line": "가지고 나가면 결말이 달라집니다", "color": 0xd6a8ff})
			scene.sound.play_tone("triangle", 0.5, 392.0, 784.0, 0.08)


func _chime(pitches: Array[float]) -> void:
	for i in range(pitches.size()):
		var pitch: float = pitches[i]
		scene.delay_call(float(i) * 0.1, func() -> void: scene.sound.play_tone("triangle", 0.4, pitch, pitch, 0.08))


func _core_taken(id: String) -> void:
	var info: Dictionary = Act2Map.CORES[id]
	_chime([392.0, 523.0, 659.0, 784.0])
	scene.shake_camera(0.5, 0.004)
	var line: String = "코어 하나 더"
	if core_count >= Act2Map.CORES_NEEDED:
		line = "코어는 충분합니다. 착지 갑판 왼쪽 위, 안정탑으로!" if authority else "코어는 충분합니다. 중계소 회로를 살리고 발사탑으로!" if relay_count < Act2Map.RELAYS_NEEDED else "발사탑 기단에서 직결할 수 있습니다!"
	scene.captions.show_caption({"name": "%s 확보 (%d/%d)" % [String(info["name"]), core_count, Act2Map.CORES_NEEDED], "line": line, "color": int(info["color"])})
	var lg: Dictionary = Act2Map.LOGS[id]
	hud.say(String(lg["title"]), lg["lines"])
	if id == "alpha":
		unlocked["alpha"] = true
		reveal()
	elif id == "gamma":
		# 심부 코어를 뽑으면 블랙홀이 출렁이고 붕괴 일정이 앞당겨진다
		time += Act2Map.GAMMA_ADVANCE
		if surging < 0:
			scene.hole.surge(float(scene.hole.size) + 70.0, 0.6, 1.6)
			surging = -2
			scene.delay_call(2.4, func() -> void:
				if surging == -2:
					surging = -1
			)


func _socket_done(cfg: Dictionary) -> void:
	_chime([523.0, 659.0, 988.0])
	scene.shake_camera(0.35, 0.003)
	var line: String = String(cfg["line"])
	if cfg.has("relay") and relay_count >= Act2Map.RELAYS_NEEDED:
		line = "두 중계소 모두 연결! 발사탑 전력 복구 — " + ("코어를 직결하세요" if core_count >= Act2Map.CORES_NEEDED else "이제 코어를 모으세요")
	scene.captions.show_caption({"name": String(cfg["name"]), "line": line, "color": 0x8ff3c8})
	if cfg.has("relay"):
		var done: Dictionary = Act2Map.LOGS["relay_done"]
		hud.say(String(done["title"]), done["lines"])


func _start_finale(kind: String) -> void:
	finale = kind
	var info: Dictionary = Act2Map.FINALES[kind]
	surging = -1
	scene.hole.surge(float(scene.hole.size) + 90.0, 1.4, 1.6)
	scene.captions.show_caption({"name": String(info["name"]), "line": String(info["line"]), "color": int(info["color"])})
	hud.say(String(info["name"]), ["[%s] 코어 직결. 링에 남은 중력이 풀린다." % String(info["name"]), "[경보] 블랙홀이 탑을 따라 올라온다. 멈추지 마라."])
	_chime([262.0, 330.0, 392.0, 523.0])
	scene.sound.play_tone("sawtooth", 2.4, 50.0, 180.0, 0.12)
	scene.shake_camera(1.6, 0.007)


func _launch(key: String) -> void:
	launching = 0.0
	ending_key = key
	scene.sound.play_escape()
	scene.shake_camera(LAUNCH_TIME, 0.008)
	if key == "anchor":
		scene.sound.play_tone("triangle", 3.0, 880.0, 110.0, 0.08)
		scene.captions.show_caption({"name": "닻 내림", "line": "축퇴 안정장치가 다시 맞물립니다. 블랙홀이 가라앉습니다", "color": 0xffc46b})
	else:
		scene.sound.play_tone("sawtooth", 3.0, 60.0, 900.0, 0.08)
		scene.captions.show_caption({"name": "점화", "line": "셔틀 '귀향'호가 발사대를 박차고 오릅니다", "color": 0x7dffb0})


func _finish(key: String) -> void:
	launching = -1.0
	var end: Dictionary = Act2Map.ENDINGS[key]
	var lines: String = String(end["lines"])
	if blackbox and key != "fail":
		lines += "\n" + (Act2Map.ANCHOR_BLACKBOX_LINE if key == "anchor" else Act2Map.BLACKBOX_LINE)
	if key == "anchor":
		scene.ending.seen[ANCHORED] = true
	var record: String = "%s   ·   빨려 들어간 횟수 %d   ·   코어 %d/3" % [
		Ending.clock_text(scene.ending.time_elapsed), scene.ending.deaths, core_count,
	]
	scene.ending.finish_custom(String(end["title"]), String(end["name"]), int(end["color"]), lines, record, "Space  에르고 링에서 다시      R  처음부터 다시")


# ---------------------------------------------------------------- 그리기
func _at(p: GamePlatform, x: float, up: float) -> Vector2:
	var a: float = p.angle + x / p.radius
	return Vector2(sin(a) * (p.radius + up), -cos(a) * (p.radius + up))


func _polar(a: float, r: float) -> Vector2:
	return Vector2(sin(a) * r, -cos(a) * r)


func _line(p: GamePlatform, up: float, from_x: float, to_x: float, n: int = 12) -> Array:
	var pts: Array = []
	for i in range(n + 1):
		pts.append(_at(p, lerpf(from_x, to_x, float(i) / float(n)), up))
	return pts


func _panel(p: GamePlatform, x: float, up: float, w: float, h: float) -> Array:
	var top: Array = _line(p, up + h, x, x + w, 6)
	top.reverse()
	var pts: Array = _line(p, up, x, x + w, 6)
	pts.append_array(top)
	return pts


func _on_screen(p: GamePlatform) -> bool:
	if p.radius == INF:
		return false
	var here: Vector2 = _polar(float(scene.view["angle"]), float(scene.view["radius"]))
	return _polar(p.angle, p.radius).distance_to(here) < 760.0 / float(scene.view["zoom"]) + p.length * 0.5


func _draw_facility(p: GamePlatform, color: int, view_angle: float) -> void:
	if p.radius == INF or p.collapsing > 0.0 or not _on_screen(p):
		return
	var half: float = p.length * 0.5 - 14.0
	art.fill_style(0x0b1222, 0.72).fill_points(_panel(p, -half, 0.0, half * 2.0, PANEL_UP))
	art.fill_style(0x16203a, 0.9).fill_points(_panel(p, -half, 0.0, half * 2.0, 18.0))
	var windows: int = maxi(2, int(half / 70.0))
	for i in range(windows):
		var wx: float = -half + 24.0 + float(i) * (half * 2.0 - 30.0) / float(windows)
		var ww: float = (half * 2.0 - 30.0) / float(windows) - 24.0
		var pts: Array = _panel(p, wx, 70.0, ww, 56.0)
		art.fill_style(0x050912, 1.0).fill_points(pts)
		art.line_style(2.0, color, 0.35).stroke_points(pts, true)
	art.line_style(6.0, 0xb9a79a, 1.0).stroke_points(_line(p, PANEL_UP, -half - 8.0, half + 8.0))
	art.line_style(2.5, color, 0.8).stroke_points(_line(p, PANEL_UP + 7.0, -half + 20.0, half - 20.0))
	for x in [-half, half]:
		var a: Vector2 = _at(p, x, 18.0)
		var b: Vector2 = _at(p, x, PANEL_UP)
		art.line_style(6.0, 0xb9a79a, 1.0).line_between(a.x, a.y, b.x, b.y)


func _draw_tower(base_name: String, top_name: String, color: int, view_angle: float) -> void:
	# 탑의 뼈대: 기단에서 꼭대기까지 두 기둥과 가로대
	var base: GamePlatform = scene.rings.find_platform(base_name)
	var top: GamePlatform = scene.rings.find_platform(top_name)
	if absf(Easing.wrap_angle(float(base.home["angle"]) - view_angle)) > 0.6:
		return
	var a_mid: float = (float(base.home["angle"]) + Easing.wrap_angle(float(top.home["angle"]) - float(base.home["angle"])) * 0.5)
	var r0: float = float(base.home["radius"]) + 20.0
	var r1: float = float(top.home["radius"]) + 120.0
	var live: float = maxf(r0, float(scene.hole.size) + Act2Map.SWALLOW_MARGIN)
	if live >= r1:
		return
	for side in [-1.0, 1.0]:
		var a: float = a_mid + side * 230.0 / r0
		var p0: Vector2 = _polar(a, live)
		var p1: Vector2 = _polar(a, r1)
		art.line_style(5.0, 0x3a4560, 0.75).line_between(p0.x, p0.y, p1.x, p1.y)
		art.line_style(1.5, color, 0.35).line_between(p0.x, p0.y, p1.x, p1.y)
	var rr: float = r0
	var flip: bool = false
	while rr + 110.0 <= r1:
		if rr >= live:
			var la: Vector2 = _polar(a_mid - 230.0 / r0, rr)
			var lb: Vector2 = _polar(a_mid + 230.0 / r0, rr + 110.0)
			if flip:
				la = _polar(a_mid + 230.0 / r0, rr)
				lb = _polar(a_mid - 230.0 / r0, rr + 110.0)
			art.line_style(2.0, 0x3a4560, 0.55).line_between(la.x, la.y, lb.x, lb.y)
		flip = not flip
		rr += 110.0


func _draw_shield(p: GamePlatform, view_angle: float) -> void:
	# 차폐 외벽: 중력건이 듣지 않는 발판의 빗금
	if p.radius == INF or p.collapsing > 0.0 or not _on_screen(p):
		return
	var half: float = p.length * 0.5
	var x: float = -half + 8.0
	while x < half - 8.0:
		var a: Vector2 = _at(p, x, -4.0)
		var b: Vector2 = _at(p, x + 9.0, -16.0)
		art.line_style(2.0, 0x8a9ac8, 0.55).line_between(a.x, a.y, b.x, b.y)
		x += 18.0
	art.line_style(2.0, 0x8a9ac8, 0.5).stroke_points(_line(p, -2.0, -half, half))


func _draw_marks(t: float) -> void:
	# 미는 자리 표시와, 그 자리에서 코일을 거쳐 소켓으로 이어지는 옅은 안내선
	for m in Act2Map.MARKS:
		if sockets.is_solved(String(m["socket"])):
			continue
		var p: GamePlatform = scene.rings.find_platform(String(m["on"]))
		if p == null or p.radius == INF or p.collapsing > 0.0:
			continue
		var x: float = float(m["x"])
		var pulse: float = 0.5 + 0.5 * sin(t * 3.0)
		var base: Vector2 = _at(p, x, 2.0)
		art.line_style(3.0, 0x8ff3c8, 0.5 + 0.4 * pulse).stroke_points(_line(p, 3.0, x - 18.0, x + 18.0, 4))
		for k in range(3):
			var tip: Vector2 = _at(p, x + 4.0 + 6.0 * float(k), 14.0 + 12.0 * float(k))
			art.fill_style(0x8ff3c8, (0.3 + 0.5 * pulse) * (1.0 - 0.25 * float(k))).fill_circle(tip.x, tip.y, 3.0)
		var it: Dictionary = sockets.item(String(m["socket"]))
		var coil: GamePlatform = it["block"]
		if coil.radius == INF:
			continue
		var c: Vector2 = _polar(coil.angle, coil.radius)
		var s: Vector2 = _polar(float(it["angle"]), float(it["radius"]))
		var feet: Vector2 = base
		if feet.distance_to(c) > 350.0:
			continue
		for seg in [[feet, c], [c, s]]:
			var a0: Vector2 = seg[0]
			var a1: Vector2 = seg[1]
			var n: int = int(a0.distance_to(a1) / 22.0)
			for i in range(n):
				if i % 2 == 0:
					var q0: Vector2 = a0.lerp(a1, float(i) / float(n))
					var q1: Vector2 = a0.lerp(a1, float(i + 1) / float(n))
					art.line_style(1.5, 0x8ff3c8, 0.22).line_between(q0.x, q0.y, q1.x, q1.y)


func _draw_device(dev: Dictionary, t: float) -> void:
	var p: GamePlatform = dev["platform"]
	var glow: Sprite2D = dev["glow"]
	var shown: bool = p.radius != INF and p.collapsing == 0.0
	glow.visible = false
	if not shown:
		return
	var x: float = float(dev["x"])
	var col: int = device_color(dev)
	var kind: String = dev["kind"]
	var pulse: float = 0.5 + 0.5 * sin(t * 3.0 + x)
	match kind:
		"log", "power":
			art.fill_style(0x2a3550, 1.0).fill_points(_panel(p, x - 5.0, 0.0, 10.0, 34.0))
			art.fill_style(0x0d1424, 1.0).fill_points(_panel(p, x - 20.0, 30.0, 40.0, 28.0))
			art.fill_style(col, 0.55 + 0.35 * pulse).fill_points(_panel(p, x - 16.0, 34.0, 32.0, 20.0))
			if kind == "power":
				var l1: Vector2 = _at(p, x - 9.0, 66.0)
				var l2: Vector2 = _at(p, x + 9.0, 66.0)
				art.fill_style(0xffd98a, 1.0 if power == "orbit" else 0.2).fill_circle(l1.x, l1.y, 5.0)
				art.fill_style(0x82f6f4, 1.0 if power == "wave" else 0.2).fill_circle(l2.x, l2.y, 5.0)
		"relay":
			# 중계탑: 기둥과 꼭대기 등. 회로가 살아나면 초록으로
			var on: bool = relay_on(String(dev["id"]))
			art.fill_style(0x2a3550, 1.0).fill_points(_panel(p, x - 7.0, 0.0, 14.0, 92.0))
			art.fill_style(0x0d1424, 1.0).fill_points(_panel(p, x - 22.0, 24.0, 44.0, 26.0))
			art.fill_style(col, 0.5 + 0.3 * pulse).fill_points(_panel(p, x - 18.0, 28.0, 36.0, 18.0))
			var lamp: Vector2 = _at(p, x, 100.0)
			art.fill_style(0x8ff3c8 if on else 0xff6a5a, 1.0).fill_circle(lamp.x, lamp.y, 7.0)
			if on:
				glow.visible = true
				glow.position = lamp
				glow.modulate = Easing.hex_color(0x8ff3c8, 0.7)
				scene.assets.set_glow_size(glow, 140.0, 140.0)
		"launch_base", "anchor_base":
			art.fill_style(0x2a3550, 1.0).fill_points(_panel(p, x - 30.0, 0.0, 60.0, 30.0))
			art.fill_style(0x0d1424, 1.0).fill_points(_panel(p, x - 34.0, 28.0, 68.0, 36.0))
			art.fill_style(col, 0.45 + 0.35 * pulse).fill_points(_panel(p, x - 30.0, 32.0, 60.0, 28.0))
			var lamps: Array = []
			for i in range(Act2Map.CORES_NEEDED):
				lamps.append([0x7dffb0 if i < core_count else 0x3a4a6a, -22.0 + 14.0 * float(i)])
			if kind == "launch_base":
				var rid_list: Array = Act2Map.RELAYS.keys()
				for j in range(rid_list.size()):
					lamps.append([0x8ff3c8 if relay_on(String(rid_list[j])) else 0x3a4a6a, 8.0 + 14.0 * float(j)])
			else:
				lamps.append([0xffc46b if authority else 0xff5a4a, 16.0])
			for lm in lamps:
				var lp: Vector2 = _at(p, x + float(lm[1]), 74.0)
				art.fill_style(int(lm[0]), 1.0).fill_circle(lp.x, lp.y, 5.0)
			if (kind == "launch_base" and finale == "launch") or (kind == "anchor_base" and finale == "anchor"):
				glow.visible = true
				glow.position = _at(p, x, 46.0)
				glow.modulate = Easing.hex_color(col, 0.8)
				scene.assets.set_glow_size(glow, 220.0 + 60.0 * pulse, 220.0 + 60.0 * pulse)
		"anchor":
			# 천정 제어실의 닻: 큰 고리와 세 개의 갈고리
			var c0: Vector2 = _at(p, x, 70.0)
			var spin: float = t * (1.6 if finale == "anchor" else 0.2)
			art.line_style(6.0, col, 0.85).stroke_circle(c0.x, c0.y, 34.0)
			for k in range(3):
				var a: float = spin + TAU * float(k) / 3.0
				art.line_style(4.0, col, 0.85).line_between(c0.x, c0.y, c0.x + cos(a) * 34.0, c0.y + sin(a) * 34.0)
			var f1: Vector2 = _at(p, x - 26.0, 0.0)
			var f2: Vector2 = _at(p, x + 26.0, 0.0)
			art.line_style(4.0, 0xb9a79a, 1.0).line_between(f1.x, f1.y, c0.x, c0.y)
			art.line_between(f2.x, f2.y, c0.x, c0.y)
			if finale == "anchor" or launching >= 0.0:
				glow.visible = true
				glow.position = c0
				glow.modulate = Easing.hex_color(col, 0.8)
				scene.assets.set_glow_size(glow, 200.0 + 80.0 * pulse, 200.0 + 80.0 * pulse)
		"core":
			var taken: bool = bool(cores.get(String(dev["id"]), false))
			art.fill_style(0x33415e, 1.0).fill_points(_panel(p, x - 18.0, 0.0, 36.0, 22.0))
			art.fill_style(0x8a94ab, 1.0).fill_points(_panel(p, x - 22.0, 20.0, 44.0, 5.0))
			var orb: Vector2 = _at(p, x, 52.0 + 5.0 * sin(t * 2.2))
			if not taken:
				glow.visible = true
				glow.position = orb
				glow.modulate = Easing.hex_color(col, 0.8)
				scene.assets.set_glow_size(glow, 150.0 + 40.0 * pulse, 150.0 + 40.0 * pulse)
				art.fill_style(col, 1.0).fill_circle(orb.x, orb.y, 11.0)
				art.fill_style(0xffffff, 0.9).fill_circle(orb.x, orb.y, 4.5)
				art.line_style(2.0, col, 0.7 * (1.0 - pulse)).stroke_circle(orb.x, orb.y, 18.0 + 22.0 * pulse)
			else:
				art.line_style(2.0, col, 0.4).stroke_circle(orb.x, orb.y, 10.0)
		"sling":
			var ready_now: bool = sling_ready()
			var c: Vector2 = _at(p, x, 58.0)
			var r: float = 40.0
			var spin2: float = t * (2.5 if ready_now else 0.3)
			art.line_style(5.0, col, 0.85).stroke_arc(c.x, c.y, r, spin2, spin2 + 2.2)
			art.line_style(5.0, col, 0.85).stroke_arc(c.x, c.y, r, spin2 + PI, spin2 + PI + 2.2)
			art.line_style(2.0, col, 0.35 + 0.3 * pulse).stroke_circle(c.x, c.y, r + 10.0)
			var foot1: Vector2 = _at(p, x - 30.0, 0.0)
			var foot2: Vector2 = _at(p, x + 30.0, 0.0)
			art.line_style(4.0, 0xb9a79a, 1.0).line_between(foot1.x, foot1.y, c.x, c.y)
			art.line_between(foot2.x, foot2.y, c.x, c.y)
			if ready_now:
				glow.visible = true
				glow.position = c
				glow.modulate = Easing.hex_color(col, 0.5)
				scene.assets.set_glow_size(glow, 160.0, 160.0)
		"shuttle":
			var armed: bool = finale == "launch"
			var lift: float = 0.0 if launching < 0.0 else pow(launching, 2.2) * 160.0
			var hull: Array = [
				_at(p, x - 34.0, 10.0 + lift), _at(p, x - 30.0, 120.0 + lift), _at(p, x, 175.0 + lift),
				_at(p, x + 30.0, 120.0 + lift), _at(p, x + 34.0, 10.0 + lift),
			]
			art.fill_style(0xc9d2e6, 1.0).fill_points(hull)
			art.line_style(2.0, 0x4a5a78, 1.0).stroke_points(hull, true)
			var wing_l: Array = [_at(p, x - 30.0, 30.0 + lift), _at(p, x - 58.0, 6.0 + lift), _at(p, x - 30.0, 70.0 + lift)]
			var wing_r: Array = [_at(p, x + 30.0, 30.0 + lift), _at(p, x + 58.0, 6.0 + lift), _at(p, x + 30.0, 70.0 + lift)]
			art.fill_style(0x8a94ab, 1.0).fill_points(wing_l)
			art.fill_points(wing_r)
			var win: Vector2 = _at(p, x, 128.0 + lift)
			art.fill_style(0x0d1424, 1.0).fill_circle(win.x, win.y, 9.0)
			for i in range(3):
				var lamp2: Vector2 = _at(p, x + (float(i) - 1.0) * 16.0, 60.0 + lift)
				art.fill_style(0x7dffb0 if i < core_count else 0x3a4a6a, 1.0).fill_circle(lamp2.x, lamp2.y, 4.5)
			if armed or launching >= 0.0:
				var flame: Vector2 = _at(p, x, lift - 6.0)
				glow.visible = true
				glow.position = flame
				var big: float = 120.0 + (420.0 * minf(1.0, launching) if launching >= 0.0 else 30.0 * pulse)
				glow.modulate = Easing.hex_color(0x7dffb0 if launching < 0.0 else 0xffd8a0, 0.8)
				scene.assets.set_glow_size(glow, big, big * 1.6)
		"blackbox":
			if blackbox:
				return
			var bx: Vector2 = _at(p, x, 40.0 + 4.0 * sin(t * 2.6))
			art.fill_style(0x1a1208, 1.0).fill_circle(bx.x, bx.y, 13.0)
			art.fill_style(col, 1.0).fill_circle(bx.x, bx.y, 9.0)
			art.line_style(2.0, col, 0.8 * (1.0 - pulse)).stroke_circle(bx.x, bx.y, 20.0 + 24.0 * pulse)
			glow.visible = true
			glow.position = bx
			glow.modulate = Easing.hex_color(col, 0.7)
			scene.assets.set_glow_size(glow, 150.0, 150.0)


func _draw_doomed(t: float) -> void:
	# 붕괴선(이 아래는 삼켜진다)과, 곧 삼켜질 발판의 붉은 깜빡임
	var now_line: float = float(scene.hole.size) + Act2Map.SWALLOW_MARGIN
	var line: float = now_line
	if surging >= 0:
		line = float(scene.hole.swell_to) + Act2Map.SWALLOW_MARGIN
	elif finale != "":
		line = now_line + 160.0
	else:
		line = now_line + 50.0
	var blink: float = 0.35 + 0.65 * pow(sin(t * 9.0), 2.0)
	for p in scene.rings.platforms:
		if p.act != 2 or p.radius == INF or p.collapsing > 0.0 or p.radius >= line:
			continue
		var half: float = p.length * 0.5 / p.radius
		var from_a: float = p.angle - PI * 0.5 - half
		art.line_style(10.0, 0xff3b2e, 0.18 * blink).stroke_arc(0.0, 0.0, p.radius + 2.0, from_a, from_a + half * 2.0)
		art.line_style(4.0, 0xff3b2e, 0.9 * blink).stroke_arc(0.0, 0.0, p.radius + 3.0, from_a, from_a + half * 2.0)
	var view_angle: float = float(scene.view["angle"])
	var strong: bool = surging >= 0 or finale != ""
	art.line_style(3.0, 0xff3b2e, (0.35 + 0.4 * blink) if strong else 0.25)
	var draw_at: float = float(scene.hole.swell_to) + Act2Map.SWALLOW_MARGIN if surging >= 0 else now_line
	for i in range(40):
		var a0: float = view_angle - 0.8 + float(i) * 0.04
		art.stroke_arc(0.0, 0.0, draw_at, a0 - PI * 0.5, a0 - PI * 0.5 + 0.022)


func _draw_halted(t: float) -> void:
	# 전력이 끊긴 중력파 발판: 보라색 점선 테두리
	for p in scene.wave.platforms:
		if p.act != 2 or p.radius == INF or p.power == "" or p.power == power:
			continue
		var half: float = p.length * 0.5 / p.radius
		var from_a: float = p.angle - PI * 0.5 - half
		art.line_style(3.0, 0x6f7fa8, 0.5 + 0.2 * sin(t * 2.0)).stroke_arc(0.0, 0.0, p.radius + 2.0, from_a, from_a + half * 2.0)


func _draw_pod(player: Player, t: float) -> void:
	# 수송 캡슐: 닫히고, 솟아오르고, 내려앉아 열린다
	var up_end: float = Act2Map.RIDE_CLOSE + Act2Map.RIDE_UP
	var open: float = 0.0
	var thrust: float = 0.0
	if not ride_swapped:
		open = 1.0 - clampf(ride_clock / Act2Map.RIDE_CLOSE, 0.0, 1.0)
		thrust = clampf((ride_clock - Act2Map.RIDE_CLOSE) / Act2Map.RIDE_UP, 0.0, 1.0)
	else:
		var d: float = ride_clock - up_end
		thrust = 1.0 - clampf(d / Act2Map.RIDE_DOWN, 0.0, 1.0)
		open = clampf((d - Act2Map.RIDE_DOWN) / Act2Map.RIDE_OPEN, 0.0, 1.0)
	var a: float = player.angle_around
	var r: float = player.radius
	var col: int = int(exit_info.get("color", 0xa9d4ff))
	var w: float = POD_HALF / maxf(r, 1.0)
	var lift_side: float = 1.0 - open
	var shell: Array = [
		_polar(a - w, r - 4.0), _polar(a - w * 1.1, r + POD_UP * 0.6), _polar(a - w * 0.6, r + POD_UP), _polar(a, r + POD_UP + 10.0),
		_polar(a + w * 0.6, r + POD_UP), _polar(a + w * 1.1, r + POD_UP * 0.6), _polar(a + w, r - 4.0),
	]
	art.fill_style(0x9fd8ff, 0.12 + 0.18 * lift_side).fill_points(shell)
	art.line_style(3.0, col, 0.4 + 0.5 * lift_side).stroke_points(shell, true)
	for side in [-1.0, 1.0]:
		var door: Array = [
			_polar(a + side * w * 1.15, r - 6.0), _polar(a + side * w * 1.2, r + POD_UP * (0.15 + 0.6 * lift_side)),
		]
		var d0: Vector2 = door[0]
		var d1: Vector2 = door[1]
		art.line_style(6.0, 0xb9a79a, 1.0).line_between(d0.x, d0.y, d1.x, d1.y)
	if thrust > 0.0:
		var flame: Vector2 = _polar(a, r - 10.0)
		for k in range(4):
			var tail: Vector2 = _polar(a + (randf() - 0.5) * w, r - 20.0 - (30.0 + 50.0 * float(k)) * thrust)
			art.fill_style(0xffd8a0 if k == 0 else col, (0.7 - 0.15 * float(k)) * thrust).fill_circle(tail.x, tail.y, 9.0 - float(k))
		art.fill_style(0xffffff, 0.8 * thrust).fill_circle(flame.x, flame.y, 6.0)
		if not ride_swapped:
			for k2 in range(6):
				var streak_a: float = a + (float(k2) - 2.5) * w * 2.2
				var s0: Vector2 = _polar(streak_a, r - 120.0 - 60.0 * float(k2 % 3) - 200.0 * fposmod(t * 2.0 + float(k2) * 0.37, 1.0))
				var s1: Vector2 = _polar(streak_a, r - 40.0 - 200.0 * fposmod(t * 2.0 + float(k2) * 0.37, 1.0))
				art.line_style(2.0, 0xdff4ff, 0.3 * thrust).line_between(s0.x, s0.y, s1.x, s1.y)


func draw_act2(dt: float, player: Player, zoom: float, project: Callable) -> void:
	art.clear()
	hud.draw_hud(dt, self, player, scene.view, project)
	var t: float = scene.clock
	if entering:
		_draw_pod(player, t)
	if not active:
		hud.draw_prompt(dt, null, "", 0xffffff)
		sling.draw_sling(player, zoom, project)
		return
	var view_angle: float = float(scene.view["angle"])
	_draw_tower("r2Shuttle", "r2Pad", 0x7dffb0, view_angle)
	_draw_tower("r2AnchorBase", "r2Zenith", 0xffc46b, view_angle)
	for hub_name in Act2Map.HUBS.keys():
		if Act2Map.BARE_HUBS.has(String(hub_name)):
			continue
		var p: GamePlatform = scene.rings.find_platform(String(hub_name))
		if p != null:
			_draw_facility(p, int(Act2Map.HUBS[hub_name]["color"]), view_angle)
	for p2 in scene.rings.platforms:
		if p2.shield and p2.act == 2:
			_draw_shield(p2, view_angle)
	sockets.draw_sockets(art, t)
	_draw_marks(t)
	for dev in devices:
		if _on_screen(dev["platform"]):
			_draw_device(dev, t)
		else:
			(dev["glow"] as Sprite2D).visible = false
	_draw_halted(t)
	_draw_doomed(t)
	sling.draw_sling(player, zoom, project)
	if near != null and not busy and player.alive:
		var spot: Dictionary = project.call(player.angle_around, player.radius + 96.0)
		hud.draw_prompt(dt, spot, device_text(near), device_color(near))
	else:
		hud.draw_prompt(dt, null, "", 0xffffff)
