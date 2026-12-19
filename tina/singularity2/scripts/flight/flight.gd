class_name Flight
extends RefCounted
## 추격 뒤의 자유 비행. FLOOR 위로는 블랙홀의 힘이 약해서 짧은 점프 대신 길게 날고, 중력건으로 당긴 속도가 그대로 남는다.
## 되살아나는 자리는 PORT. 발판은 블랙홀을 도는 고리에 얹혀 있고(scatter), 멀리 보이는 출구(EXITS)가 목적지다.

const FORK: String = "blockJ"
const PORT: String = "skyport"
const REST: String = "rest"
const FLOOR: float = 2300.0
const FULL: float = 2420.0

const HOLE: float = 1750.0
## 쉼터를 밟으면 블랙홀이 그 아래 이만큼까지 따라 부푼다(떨어지면 금방 다시 시작하게)
const REST_GAP: float = 1400.0
const HOLE_SPEED: float = 700.0
## 쉼터를 못 밟았어도 가장 높이 밟은 곳에서 이만큼 아래까지는 따라온다
const TOP_GAP: float = 2600.0
## 블랙홀 위 파편 띠: 높이, 파편 사이, 도는 빠르기. 떨어지다 하나 잡으면 펜로즈로 되살아날 수 있다
const BELT_UP: float = 430.0
const BELT_SPACING: float = 460.0
const BELT_SPEED: float = 230.0
const BELT_COUNT: int = 9
## 마지막 발판부터는 펜로즈가 궤도 밖까지 쏘아 올린다(블랙홀에 가까울수록 더)
const BIG_LIFT: Array[float] = [650.0, 1000.0]
const PULL: float = 340.0
const MAX_FALL: float = 480.0
const THRUST: float = 620.0
const BRAKE: float = 1300.0
const SIDE_SPEED: float = 560.0

const REEL_SPEED: float = 740.0
const REEL_ACCEL: float = 2300.0
const REEL_RANGE: float = 660.0
const DRAIN: float = 0.3
const GRAB_COST: float = 0.15
const REST_CHARGE: float = 0.7

const SPREAD: Array[float] = [-46.0, 34.0]
## 공전 고리: 가장 안쪽 높이, 고리 사이, 한 고리 안의 발판 사이, 높낮이 흔들림
const LANES: int = 24
const LANE_FROM: float = 2800.0
const LANE_GAP: float = 500.0
## 고리 사이를 넓고 좁게(비율), 같은 고리의 발판도 서로 다른 높이로(이웃 고리까지 거리의 비율)
const LANE_UNEVEN: Array[float] = [0.75, 1.3]
const LANE_SWAY: Array[float] = [0.05, 0.3]
## 제자리에 있는 출구와는 이만큼 높이를 띄운다
const GATE_CLEAR: float = 130.0
const LANE_SPACING: float = 930.0
const LANE_MARGIN: float = 1300.0
const ORBIT_SPEED: float = 190.0
const REST_LANES: Array[int] = [5, 11, 17]
## 발판이 있는 하늘의 양 끝을 이만큼(도) 넘으면 안쪽으로 밀려 온다
const EDGE: float = 6.0
const EDGE_PUSH: float = 1500.0
const CELL_EVERY: int = 3
## 높이별 발판 비율(누적) [가벼운 조각, 무너지는 것, 무거운 것]
const BANDS: Array[Array] = [[0.14, 0.28, 0.42], [0.10, 0.52, 0.62], [0.32, 0.44, 0.72]]

## turn = 비행 시작 발판에서 잰 각도(도)
## [merge 2A] 네 출구(라그랑주 목표)의 반경은 tina gravity_config.r_target(같은 단위로 그대로), 각도는 papa turn 유지
static var EXITS: Array[Dictionary] = TinaLagrange.exits([
	{"name": "exitHome", "turn": 5.0, "lagrange": "L2"},
	{"name": "exitAhead", "turn": 28.0, "lagrange": "L4"},
	{"name": "exitBehind", "turn": -20.0, "lagrange": "L5"},
	{"name": "exitFar", "turn": -40.0, "lagrange": "L3"},
])

## 추격을 끝내고 마지막 발판(FORK)에 닿아야 하늘이 열린다
static var open: bool = false
## 하늘로 솟아오르는 중. 처음 발판을 밟거나 총을 쓸 때까지는 평소 걸음 빠르기로만 옆으로 움직인다
static var entering: bool = false
## 마지막으로 밟은 쉼터(없으면 비행 시작 발판에서 되살아난다)
static var rest: GamePlatform = null
static var middle_angle: float = 0.0
## 공전 고리들 [{radius, from, wide, speed}]
static var lanes: Array[Dictionary] = []
## 이번에 밟은 가장 높은 곳. 블랙홀이 그 아래로 따라온다
static var sky_seed: int = 2
static var top: float = 0.0
## 블랙홀 바로 위를 도는 파편 띠가 있는가(비행 구간에서만)
static var belt: bool = false


static func amount(radius: float) -> float:
	return clampf((radius - FLOOR) / (FULL - FLOOR), 0.0, 1.0) if open else 0.0


## 하늘의 옆 끝을 벗어나면 안쪽으로 미는 방향(안쪽이면 0)
static func edge_push(angle: float) -> float:
	var off: float = rad_to_deg(Easing.wrap_angle(angle - middle_angle))
	if off > SPREAD[1] + EDGE:
		return -1.0
	if off < SPREAD[0] - EDGE:
		return 1.0
	return 0.0


static func hole_size() -> float:
	var size: float = maxf(HOLE, top - TOP_GAP)
	return maxf(size, float(rest.home["radius"]) - REST_GAP) if rest != null else size


static func inside(radius: float) -> bool:
	return open and radius > FLOOR


## 공전 고리마다 발판을 놓은 설정(rings.gd가 쓰는 모양). 씨앗이 고정이라 늘 같은 하늘에서 시작한다.
## 고리 사이와 발판 사이가 일정해서, 서로 다른 빠르기로 돌아도 바로 위 고리에는 늘 닿을 발판이 있다.
static func scatter(port_angle: float) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sky_seed
	middle_angle = port_angle
	lanes.clear()
	var out: Array[Dictionary] = []
	var heights: Array[float] = _lane_heights(rng)
	for k in range(LANES):
		var lane_r: float = heights[k]
		var room_up: float = (heights[k + 1] if k + 1 < LANES else lane_r + LANE_GAP) - lane_r
		var room_down: float = lane_r - (heights[k - 1] if k > 0 else lane_r - LANE_GAP * 0.6)
		var from_a: float = port_angle + deg_to_rad(SPREAD[0] - EDGE) - LANE_MARGIN / lane_r
		var wide: float = deg_to_rad(SPREAD[1] - SPREAD[0] + EDGE * 2.0) + LANE_MARGIN * 2.0 / lane_r
		var count: int = int(round(wide * lane_r / LANE_SPACING))
		# 안쪽일수록 빨리 돈다. 고리마다 조금씩 달라 서로 스쳐 지나간다
		var speed: float = ORBIT_SPEED * sqrt(LANE_FROM / lane_r) * rng.randf_range(0.75, 1.3)
		lanes.append({"radius": lane_r, "from": from_a, "wide": wide, "speed": speed})
		var rests_at: Dictionary = {}
		if k in REST_LANES:
			for e in range(EXITS.size()):
				var want: float = port_angle + deg_to_rad(float(EXITS[e]["turn"]) * lane_r / float(EXITS[e]["radius"]))
				var slot: int = int((want - from_a) / wide * float(count))
				while rests_at.has(slot):
					slot += 1
				rests_at[slot] = e
		for i in range(count):
			# 이웃끼리 높고 낮게 엇갈리되, 가끔은 어긋나게
			var high: bool = (i % 2 == 0) != (rng.randf() < 0.25)
			var sway: float = rng.randf_range(LANE_SWAY[0], LANE_SWAY[1])
			var radius: float = _off_gates(lane_r + sway * (room_up if high else -room_down))
			var angle: float = from_a + wide * (float(i) + 0.5) / float(count) + rng.randf_range(-90.0, 90.0) / lane_r
			var index: int = out.size()
			var cfg: Dictionary = {"name": "sky%d" % index, "radius": radius, "step": true, "fork": PORT, "lane": k, "turn_rate": speed / lane_r}
			var pick: float = rng.randf()
			var long_len: float = rng.randf_range(120.0, 230.0)
			# 높이마다 하늘이 다르다: 아래는 고루, 가운데는 무너지는 파편밭, 위는 가벼운 조각과 긴 잔해
			var band: Array = BANDS[mini(2, k * 3 / LANES)]
			if rests_at.has(i):
				cfg["name"] = "%s%d_%d" % [REST, rests_at[i], REST_LANES.find(k)]
				long_len = 340.0
			elif pick < float(band[0]):
				cfg["weight"] = "light"
				long_len = 75.0
			elif pick < float(band[1]):
				cfg["junk"] = 1.6
				long_len = 95.0
			elif pick < float(band[2]):
				cfg["weight"] = "heavy"
				long_len = 190.0
			if rests_at.has(i):
				pass
			elif index % CELL_EVERY == 0:
				cfg["cell"] = [[-long_len * 0.5 + rng.randf_range(-160.0, 160.0), rng.randf_range(150.0, 270.0)]]
			elif index % CELL_EVERY == 1 and not cfg.has("junk") and not cfg.has("weight"):
				cfg["part"] = [-long_len * 0.5]
			cfg["arc"] = [angle - long_len * 0.5 / radius, angle + long_len * 0.5 / radius]
			out.append(cfg)
	for gate in EXITS:
		var r: float = float(gate["radius"])
		var middle: float = port_angle + deg_to_rad(float(gate["turn"]))
		out.append({
			"name": gate["name"], "radius": r, "fork": PORT, "step": true,
			"arc": [middle - 130.0 / r, middle + 130.0 / r],
		})
	return out


## 고리들의 높이. 사이는 들쭉날쭉하지만 맨 아래와 맨 위는 정해 둔다
static func _lane_heights(rng: RandomNumberGenerator) -> Array[float]:
	var gaps: Array[float] = []
	var total: float = 0.0
	for k in range(LANES - 1):
		gaps.append(rng.randf_range(LANE_UNEVEN[0], LANE_UNEVEN[1]))
		total += gaps[k]
	var out: Array[float] = [LANE_FROM]
	for gap in gaps:
		out.append(out[-1] + gap * LANE_GAP * float(LANES - 1) / total)
	return out


static func _off_gates(radius: float) -> float:
	for gate in EXITS:
		var off: float = radius - float(gate["radius"])
		if absf(off) < GATE_CLEAR:
			return float(gate["radius"]) + (GATE_CLEAR if off > 0.0 else -GATE_CLEAR)
	return radius


## 펜로즈로 to_r까지 오르는 데 드는 빠르기. 블랙홀의 힘과 비행 구간의 약한 힘이 섞이는 곳까지 더해 셈한다
static func speed_to_reach(hole_size: float, from_r: float, to_r: float) -> float:
	var total: float = 0.0
	var slice: float = (to_r - from_r) / 40.0
	for i in range(40):
		var r: float = from_r + slice * (float(i) + 0.5)
		total += lerpf(Gravity.black_hole_pull(hole_size, r), PULL, amount(r)) * slice
	return sqrt(maxf(0.0, 2.0 * total))
