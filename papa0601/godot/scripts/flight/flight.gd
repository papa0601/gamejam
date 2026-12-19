class_name Flight
extends RefCounted
## 추격 뒤의 자유 비행. FLOOR 위로는 블랙홀의 힘이 약해서 짧은 점프 대신 길게 날고, 중력건으로 당긴 속도가 그대로 남는다.
## 되살아나는 자리는 PORT. 발판은 길이 아니라 흩뿌린 것이고(scatter), 멀리 보이는 출구(EXITS)가 목적지다.

const FORK: String = "blockJ"
const PORT: String = "skyport"
const FLOOR: float = 2300.0
const FULL: float = 2420.0

const HOLE: float = 1750.0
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
const DRAIN: float = 0.6
const GRAB_COST: float = 0.3
const REST_CHARGE: float = 0.7

const SPREAD: Array[float] = [-62.0, 46.0]
const HEIGHTS: Array[float] = [2640.0, 6400.0]
const SPACING: Array[float] = [470.0, 620.0]
## 발판이 있는 하늘의 양 끝을 이만큼(도) 넘으면 안쪽으로 밀려 온다
const EDGE: float = 6.0
const EDGE_PUSH: float = 1500.0
const CLEAR: float = 420.0
const CELL_EVERY: int = 3
## 출구 빛기둥 아래에 엇갈리게 놓는 디딤 발판 [안쪽으로, 옆으로]
const STAIRS: Array[Array] = [[480.0, 230.0], [1000.0, -260.0], [1540.0, 200.0], [2100.0, -230.0]]

## turn = 비행 시작 발판에서 잰 각도(도)
const EXITS: Array[Dictionary] = [
	{"name": "exitHome", "turn": 7.0, "radius": 6600.0},
	{"name": "exitAhead", "turn": 38.0, "radius": 5700.0},
	{"name": "exitBehind", "turn": -27.0, "radius": 5700.0},
	{"name": "exitFar", "turn": -55.0, "radius": 6200.0},
]

## 추격을 끝내고 마지막 발판(FORK)에 닿아야 하늘이 열린다
static var open: bool = false
## 하늘로 솟아오르는 중. 처음 발판을 밟거나 총을 쓸 때까지는 평소 걸음 빠르기로만 옆으로 움직인다
static var entering: bool = false
static var middle_angle: float = 0.0
## 네 출구까지 발판이 끊기지 않는 배치만 골랐다(가장 먼 한 걸음이 700쯤)
static var sky_seed: int = 120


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


static func inside(radius: float) -> bool:
	return open and radius > FLOOR


## 흩뿌린 발판들의 설정(rings.gd가 쓰는 모양). 씨앗이 고정이라 늘 같은 하늘이다.
static func scatter(port_angle: float) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = sky_seed
	middle_angle = port_angle
	var taken: Array[Vector2] = [_at(port_angle, 2475.0)]
	var out: Array[Dictionary] = []
	for gate in EXITS:
		var middle: float = port_angle + deg_to_rad(float(gate["turn"]))
		taken.append(_at(middle, float(gate["radius"])))
		for i in range(STAIRS.size()):
			var r: float = float(gate["radius"]) - float(STAIRS[i][0])
			var a: float = middle + float(STAIRS[i][1]) * signf(float(gate["turn"])) / r
			taken.append(_at(a, r))
			out.append({"name": "%sStep%d" % [gate["name"], i], "radius": r, "step": true, "fork": PORT, "arc": [a - 85.0 / r, a + 85.0 / r]})
	var low: float = HEIGHTS[0] * HEIGHTS[0]
	var high: float = HEIGHTS[1] * HEIGHTS[1]
	for attempt in range(4000):
		var radius: float = sqrt(rng.randf_range(low, high))
		var angle: float = port_angle + deg_to_rad(rng.randf_range(SPREAD[0], SPREAD[1]))
		var spot: Vector2 = _at(angle, radius)
		var apart: float = lerpf(SPACING[0], SPACING[1], (radius - HEIGHTS[0]) / (HEIGHTS[1] - HEIGHTS[0]))
		var free: bool = true
		for i in range(taken.size()):
			if taken[i].distance_to(spot) < (CLEAR if i == 0 else apart):
				free = false
				break
		if not free:
			continue
		taken.append(spot)
		var index: int = out.size()
		var cfg: Dictionary = {"name": "sky%d" % index, "radius": radius, "step": true, "fork": PORT}
		var pick: float = rng.randf()
		var long_len: float = rng.randf_range(120.0, 230.0)
		if pick < 0.16:
			cfg["weight"] = "light"
			long_len = 75.0
		elif pick < 0.34:
			cfg["junk"] = 1.6
			long_len = 95.0
		elif pick < 0.48:
			cfg["weight"] = "heavy"
			long_len = 190.0
		if index % CELL_EVERY == 0:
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


static func _at(angle: float, radius: float) -> Vector2:
	return Vector2(sin(angle), -cos(angle)) * radius
