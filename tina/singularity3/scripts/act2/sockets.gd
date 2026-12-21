class_name Act2Sockets
extends RefCounted

# =====================================================================
#  2막 중력건 퍼즐: 주인공이 아니라 사물이 움직인다.
#  가벼운 블록을 중력건으로 밀거나(우클릭) 당겨(좌클릭) 소켓 자리에 넣는다.
#  - 땅에서 밀면 블록은 '주인공 → 블록' 방향으로 곧게 밀려난다. 위로 밀려면 아래에서 밀어야 한다.
#  - 땅에서 당기면 블록은 서 있는 발판 옆(가까운 쪽)으로 와서 붙는다.
#  - 소켓 가까이(magnet) 오면 끌려 들어가고, catch 안에서 물린다. 물린 블록은 고정된 발판이 된다.
#  물린 상태는 쓰러져도 남고, 2막을 처음부터 하면 풀린다.
# =====================================================================

const PULL_IN: float = 900.0
const SETTLE: float = 6.0
const HOLD_PULL: float = 7.0

var scene: Node
var items: Array[Dictionary] = []
var solved: Dictionary = {}


func _init(game_scene: Node) -> void:
	scene = game_scene
	for cfg in Act2Map.SOCKETS:
		var block: GamePlatform = scene.rings.find_platform(String(cfg["block"]))
		items.append({
			"cfg": cfg,
			"block": block,
			"home": block.home.duplicate(),
			"weight": block.weight,
			"angle": float(cfg["deg"]) * PI / 180.0,
			"radius": float(cfg["radius"]),
			"near": 0.0,
		})


func reset_all() -> void:
	# 2막을 처음부터: 블록을 원래 자리와 무게로 되돌린다.
	solved.clear()
	for it in items:
		var b: GamePlatform = it["block"]
		b.home = (it["home"] as Dictionary).duplicate()
		b.weight = String(it["weight"])
		it["near"] = 0.0


func is_solved(id: String) -> bool:
	return bool(solved.get(id, false))


func item(id: String) -> Dictionary:
	for it in items:
		if String(it["cfg"]["id"]) == id:
			return it
	return {}


func recall(id: String) -> void:
	# 블록이 엉뚱한 곳으로 떠내려갔을 때: 처음 자리로 불러온다.
	var it: Dictionary = item(id)
	if it.is_empty() or is_solved(id):
		return
	var b: GamePlatform = it["block"]
	if scene.gun.target == b:
		scene.gun.release(scene.player, true)
	b.reset()


func _distance(it: Dictionary, b: GamePlatform) -> Dictionary:
	var around: float = Easing.wrap_angle(float(it["angle"]) - b.angle) * (b.radius + float(it["radius"])) * 0.5
	var out: float = float(it["radius"]) - b.radius
	return {"around": around, "out": out, "distance": sqrt(around * around + out * out)}


# 매 스텝. 새로 물린 소켓의 cfg 목록을 돌려준다.
func step(dt: float, act2: Act2) -> Array[Dictionary]:
	var done_now: Array[Dictionary] = []
	for it in items:
		var cfg: Dictionary = it["cfg"]
		var id: String = cfg["id"]
		var b: GamePlatform = it["block"]
		if is_solved(id) or b.radius == INF or b.collapsing > 0.0 or not act2.is_shown(b):
			it["near"] = 0.0
			continue
		var d: Dictionary = _distance(it, b)
		var dist: float = float(d["distance"])
		var magnet: float = float(cfg.get("magnet", 120.0))
		it["near"] = clampf(1.0 - dist / magnet, 0.0, 1.0)
		if bool(cfg.get("hold", false)):
			# 받침대: 중력건이 잡고 있지 않을 때만 블록을 제자리로 끌어와 붙잡는다
			if _owner_solved(b) or scene.gun.target == b or dist >= magnet:
				continue
			b.speed_around = float(d["around"]) * HOLD_PULL
			b.speed_out = float(d["out"]) * HOLD_PULL
			continue
		if dist < float(cfg.get("catch", 40.0)):
			_lock(it)
			done_now.append(cfg)
			continue
		if dist < magnet:
			# 자석 클램프: 가까이 온 블록을 소켓 쪽으로 끌어당기고 흔들림을 잡는다
			var pull: float = PULL_IN * (1.0 - dist / magnet) * dt
			b.speed_around += float(d["around"]) / dist * pull - b.speed_around * minf(1.0, SETTLE * dt)
			b.speed_out += float(d["out"]) / dist * pull - b.speed_out * minf(1.0, SETTLE * dt)
	return done_now


func _owner_solved(b: GamePlatform) -> bool:
	# 이 블록이 이미 어느 소켓에 물렸는지
	for it in items:
		if it["block"] == b and is_solved(String(it["cfg"]["id"])):
			return true
	return false


func _lock(it: Dictionary) -> void:
	var cfg: Dictionary = it["cfg"]
	var b: GamePlatform = it["block"]
	solved[String(cfg["id"])] = true
	if scene.gun.target == b:
		scene.gun.release(scene.player, true)
	b.home["angle"] = float(it["angle"])
	b.home["radius"] = float(it["radius"])
	if bool(cfg.get("lock", false)):
		b.weight = "fixed"
	b.reset()


# 2막을 다시 시작하지 않고 쓰러졌을 때: 물린 블록은 소켓에 그대로 둔다(reset이 home을 따름).


func draw_sockets(art: Graphics2D, t: float) -> void:
	for it in items:
		var cfg: Dictionary = it["cfg"]
		var id: String = cfg["id"]
		var b: GamePlatform = it["block"]
		var a: float = float(it["angle"])
		var r: float = float(it["radius"])
		var half: float = (b.length * 0.5 + 10.0) / r
		var col: int = 0x8ff3c8
		if bool(cfg.get("hold", false)):
			# 받침대: 옅은 파란 집게 두 개
			if _owner_solved(b):
				continue
			for side in [-1.0, 1.0]:
				var h0: Vector2 = Vector2(sin(a + side * half) * (r - 8.0), -cos(a + side * half) * (r - 8.0))
				var h1: Vector2 = Vector2(sin(a + side * half * 0.7) * (r - 18.0), -cos(a + side * half * 0.7) * (r - 18.0))
				art.line_style(3.0, 0xa9d4ff, 0.55).line_between(h0.x, h0.y, h1.x, h1.y)
			continue
		if is_solved(id):
			# 물린 클램프: 단단한 테두리와 은은한 빛
			art.line_style(4.0, col, 0.9).stroke_arc(0.0, 0.0, r - 6.0, a - PI * 0.5 - half, a - PI * 0.5 + half)
			for side in [-1.0, 1.0]:
				var e: float = a + side * half
				var p0: Vector2 = Vector2(sin(e) * (r - 6.0), -cos(e) * (r - 6.0))
				var p1: Vector2 = Vector2(sin(e) * (r + 16.0), -cos(e) * (r + 16.0))
				art.line_style(4.0, col, 0.9).line_between(p0.x, p0.y, p1.x, p1.y)
			continue
		var near: float = float(it["near"])
		var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
		var alpha: float = 0.35 + 0.35 * pulse + 0.3 * near
		# 비어 있는 클램프: 점선 고리와 양쪽 집게
		var steps: int = 14
		for i in range(steps):
			if i % 2 == 1:
				continue
			var a0: float = a - half + 2.0 * half * float(i) / float(steps)
			var a1: float = a - half + 2.0 * half * float(i + 1) / float(steps)
			art.line_style(3.0, col, alpha).stroke_arc(0.0, 0.0, r - 6.0, a0 - PI * 0.5, a1 - PI * 0.5)
		for side in [-1.0, 1.0]:
			var e2: float = a + side * half
			var q0: Vector2 = Vector2(sin(e2) * (r - 6.0), -cos(e2) * (r - 6.0))
			var q1: Vector2 = Vector2(sin(e2) * (r + 16.0 + 6.0 * pulse), -cos(e2) * (r + 16.0 + 6.0 * pulse))
			art.line_style(3.0, col, alpha).line_between(q0.x, q0.y, q1.x, q1.y)
		var c: Vector2 = Vector2(sin(a) * (r + 5.0), -cos(a) * (r + 5.0))
		art.line_style(2.0, col, 0.25 + 0.5 * near).stroke_circle(c.x, c.y, float(cfg.get("magnet", 120.0)) * (0.6 + 0.4 * (1.0 - pulse)))
		if near > 0.0 and b.radius != INF:
			var bc: Vector2 = Vector2(sin(b.angle) * b.radius, -cos(b.angle) * b.radius)
			art.line_style(2.0, col, 0.6 * near).line_between(bc.x, bc.y, c.x, c.y)
