class_name Rings
extends RefCounted

const RAD: float = PI / 180.0

const ROUTE: Array[Dictionary] = [
	# 1. 점프와 펜로즈
	{"name": "wreck", "radius": 400, "after": 0, "width": 26, "part": [42]},
	{"name": "first", "radius": 460, "after": 33, "width": 29},
	{"name": "stepA1", "radius": 475, "gap": 80, "long": 120, "step": true},
	{"name": "stepA2", "radius": 505, "gap": 100, "long": 100, "step": true},
	{"name": "stepA3", "radius": 605, "gap": 80, "long": 90, "step": true},
	{"name": "second", "radius": 540, "gap": 140, "long": 230, "part": [-28]},
	{"name": "ledge", "radius": 600, "after": 38, "width": 24},
	{"name": "orbitB", "radius": 620, "gap": 50, "long": 130, "orbit": {"span": 810}},
	{"name": "third", "radius": 610, "gap": 150, "long": 300},
	{"name": "perchA", "radius": 720, "gap": -250, "long": 80, "part": [-40], "aside": true, "step": true},

	# 2. 중력건
	{"name": "beyond", "radius": 780, "after": 72, "width": 17.5, "part": [-15]},
	{"name": "blockA", "radius": 830, "after": 59.5, "width": 20, "weight": "heavy", "cell": [[85, 110]]},
	{"name": "stepC1", "radius": 860, "gap": 170, "long": 100, "step": true, "cell": [[480, 185]]},
	{"name": "orbitC1", "radius": 910, "gap": 90, "long": 95, "orbit": {"span": 870}},
	{"name": "orbitC2", "radius": 820, "gap": -250, "long": 90, "orbit": {"span": 900}},
	{"name": "stepC4", "radius": 760, "gap": 100, "long": 80, "step": true},

	# 3. 쉘터
	{"name": "shelterA", "radius": 560, "after": 11, "width": 36, "shelter": {"sink": 0.0}},
	{"name": "landing", "radius": 550, "after": 2, "width": 40, "part": [-28]},
	{"name": "shelf", "radius": 590, "after": 42, "width": 24},
	{"name": "stepD1", "radius": 585, "gap": 130, "long": 95, "step": true, "junk": 2.2},
	{"name": "stepD2", "radius": 560, "gap": 150, "long": 85, "step": true, "junk": 1.8},
	{"name": "stepD3", "radius": 600, "gap": 130, "long": 85, "step": true, "junk": 1.5},
	{"name": "shelterB", "radius": 590, "gap": 150, "long": 430, "shelter": {"sink": 16.0}},
	{"name": "highB", "radius": 800, "after": 14, "width": 13, "cell": [[430, 195]]},
	{"name": "orbitE1", "radius": 875, "gap": 70, "long": 90, "orbit": {"span": 600}},
	{"name": "orbitE2", "radius": 780, "gap": -220, "long": 80, "orbit": {"span": 930}},
	{"name": "orbitE3", "radius": 870, "gap": -220, "long": 80, "orbit": {"span": 600}},
	{"name": "stepE4", "radius": 740, "gap": 110, "long": 85, "step": true, "junk": 1.4},
	{"name": "shelterC", "radius": 560, "after": 11, "width": 34, "shelter": {"sink": 26.0, "dive": true}},
	{"name": "blockS", "radius": 1030, "after": 62, "width": 14, "weight": "heavy", "part": [-18]},
	{"name": "raftA", "radius": 1100, "after": 38, "width": 4.5, "weight": "light"},
	{"name": "raftB", "radius": 1140, "after": 17, "width": 4.5, "weight": "light"},

	# 4. 조각 합치기
	{"name": "blockC", "radius": 1170, "after": 13, "width": 17.4, "weight": "heavy", "cell": [[-110, 60]], "wide": true},
	{"name": "chipA", "radius": 1060, "gap": 40, "long": 75, "weight": "light", "aside": true, "step": true},
	{"name": "chipB", "radius": 975, "gap": 60, "long": 75, "weight": "light", "aside": true, "step": true},
	{"name": "blockM", "radius": 1250, "gap": 695, "long": 290, "cell": [[-100, 60]], "wide": true},
	{"name": "chipC", "radius": 1145, "gap": 40, "long": 75, "weight": "light", "aside": true, "step": true},
	{"name": "chipD", "radius": 1060, "gap": 70, "long": 75, "weight": "light", "aside": true, "step": true},
	{"name": "chipE", "radius": 985, "gap": 20, "long": 75, "weight": "light", "aside": true, "step": true},
	{"name": "blockN", "radius": 1335, "gap": 710, "long": 280},
	{"name": "sideA", "radius": 1418, "gap": -740, "long": 90, "aside": true, "step": true, "veiled": true},
	{"name": "sideB", "radius": 1520, "gap": -603, "long": 90, "aside": true, "step": true, "veiled": true},
	{"name": "orbitS", "radius": 1570, "gap": -470, "long": 100, "aside": true, "veiled": true, "orbit": {"span": 870, "rush": 1.6}},
	{"name": "lab", "radius": 1610, "gap": 600, "long": 380, "aside": true, "veiled": true},

	# 5. 중력파 & 무너지는 발판
	{"name": "waveA", "radius": 1190, "gap": 170, "long": 170, "wave": true, "step": true},
	{"name": "netA", "radius": 1080, "gap": -195, "long": 490, "aside": true, "step": true},
	{"name": "blockW", "radius": 1205, "gap": 330, "long": 260},
	{"name": "junkA", "radius": 1245, "gap": 165, "long": 85, "step": true, "junk": 1.3},
	{"name": "junkB", "radius": 1195, "gap": 190, "long": 80, "step": true, "junk": 1.2},
	{"name": "junkC", "radius": 1260, "gap": 160, "long": 80, "step": true, "junk": 1.1},
	{"name": "blockV", "radius": 1215, "gap": 195, "long": 250},
	{"name": "waveB", "radius": 1225, "gap": 175, "long": 130, "wave": true, "step": true},
	{"name": "stepF1", "radius": 1250, "gap": 330, "long": 150},
	{"name": "waveC", "radius": 1230, "gap": 190, "long": 120, "wave": true, "step": true},
	{"name": "waveD", "radius": 1250, "gap": 170, "long": 130, "wave": true, "step": true},
	{"name": "blockX", "radius": 1250, "gap": 335, "long": 270},
	{"name": "perchX", "radius": 1360, "gap": -230, "long": 80, "part": [-40], "aside": true, "step": true},
	{"name": "waveE", "radius": 1270, "after": 57, "width": 11, "wave": true, "step": true},
	{"name": "stepF2", "radius": 1300, "gap": 335, "long": 80, "step": true},
	{"name": "waveF", "radius": 1290, "gap": 190, "long": 130, "wave": true, "step": true},

	# 6. 추격
	{"name": "blockD", "radius": 1290, "gap": 335, "long": 330},
	{"name": "stepG1", "radius": 1345, "gap": 160, "long": 110, "step": true},
	{"name": "orbitG", "radius": 1410, "gap": 80, "long": 100, "orbit": {"span": 870, "rush": 1.6}},
	{"name": "stepG2", "radius": 1480, "gap": 60, "long": 95, "step": true, "junk": 1.8, "cell": [[95, 135]]},
	{"name": "blockE", "radius": 1560, "gap": 180, "long": 290, "part": [-20]},
	{"name": "blockF", "radius": 1540, "after": 28, "width": 18},
	{"name": "stepH1", "radius": 1600, "gap": 180, "long": 85, "step": true},
	{"name": "orbitH1", "radius": 1660, "gap": 40, "long": 95, "orbit": {"span": 580, "rush": 1.7}},
	{"name": "orbitH2", "radius": 1735, "gap": -230, "long": 90, "orbit": {"span": 580, "rush": 1.7}},
	{"name": "blockG", "radius": 1785, "gap": 190, "long": 290, "part": [-20]},
	{"name": "blockH", "radius": 1885, "after": 38, "width": 9, "weight": "heavy"},
	{"name": "waveG", "radius": 1905, "gap": 175, "long": 150, "wave": true, "step": true},
	{"name": "stepI1", "radius": 1955, "gap": 330, "long": 85, "step": true, "junk": 1.8, "cell": [[95, 140]]},
	{"name": "stepI2", "radius": 2005, "gap": 190, "long": 80, "step": true},
	{"name": "waveH", "radius": 1995, "gap": 190, "long": 150, "wave": true, "step": true},
	{"name": "blockI", "radius": 2015, "gap": 330, "long": 270},
	{"name": "shelterD", "radius": 1905, "gap": 70, "long": 420, "shelter": {"sink": 0.0, "dive": true}},
	{"name": "blockJ", "radius": 2035, "after": 28, "width": 11, "part": [-22, -375]},

	# 7. 자유 비행
	# 큰 펜로즈로 닿는 바깥 궤도. 그 위의 발판과 출구는 flight/flight.gd가 흩뿌린다
	{"name": "skyport", "radius": 2475, "after": 10, "width": 8, "wide": true, "fork": "blockJ"},
]

const GUN_AFTER: float = 45.0
const GUN_RADIUS: float = 725.0
const SHELTER_DEBRIS_X: float = -38.0
const SHELTER_DEBRIS_UP: float = 60.0

var _by_name: Dictionary = {}
var _named: int = 0
var platforms: Array[GamePlatform] = []
var debris_spots: Array[Dictionary] = []
var cell_spots: Array[Dictionary] = []
var orbits: Array[Dictionary] = []
var gun_spot: Dictionary = {}
var _edge: float = 0.0


func _init() -> void:
	build()


static func _shards_for(span: float, long_len: float) -> int:
	return int(ceil(PI / asin(minf(1.0, (GimmickTuning.ORBIT_GAP + long_len) / span))))


func build() -> void:
	platforms.clear()
	debris_spots.clear()
	cell_spots.clear()
	orbits.clear()
	_by_name.clear()
	_named = 0

	_edge = -13.0 * RAD
	for entry in ROUTE:
		_place(entry)
	for entry in Flight.scatter(find_platform(Flight.PORT).angle):
		_place(entry)

	# 2막: 블랙홀을 한 바퀴 두르는 발전 링. 각도는 절대값(도), 0이 위, 시계 방향이 +.
	for entry in Act2Map.ROUTE:
		var radius: float = float(entry["radius"])
		var long_len: float = float(entry["long"])
		var orbit_cfg: Variant = entry.get("orbit", null)
		var length: float = float(orbit_cfg["span"]) + long_len if orbit_cfg != null else long_len
		var middle: float = float(entry["deg"]) * RAD
		_add_entry(entry, middle - length * 0.5 / radius, middle + length * 0.5 / radius, middle, 2)

	var third: GamePlatform = find_platform("third")
	gun_spot = {
		"angle": third.end + GUN_AFTER * RAD,
		"radius": GUN_RADIUS,
	}


func _place(entry: Dictionary) -> void:
	var radius: float = float(entry["radius"])
	var start_a: float
	if entry.has("arc"):
		start_a = float(entry["arc"][0])
	elif entry.has("gap"):
		start_a = _edge + float(entry["gap"]) / radius
	else:
		start_a = _edge + float(entry["after"]) * RAD

	var orbit_cfg: Variant = entry.get("orbit", null)
	var has_long: bool = entry.has("long")
	var long_len: float = float(entry.get("long", 0.0))
	var length: float = float(orbit_cfg["span"]) + long_len if orbit_cfg != null else long_len
	var end_a: float
	if entry.has("arc"):
		end_a = float(entry["arc"][1])
	elif orbit_cfg != null or has_long:
		end_a = start_a + length / radius
	else:
		end_a = start_a + float(entry["width"]) * RAD

	if not bool(entry.get("aside", false)):
		_edge = end_a
	_add_entry(entry, start_a, end_a, end_a, 1)


# anchor: 셀과 부품 위치의 기준 각도. 1막은 발판 끝, 2막은 발판 가운데.
func _add_entry(entry: Dictionary, start_a: float, end_a: float, anchor: float, act: int) -> void:
	var radius: float = float(entry["radius"])
	var long_len: float = float(entry.get("long", 0.0))
	var orbit_cfg: Variant = entry.get("orbit", null)
	if orbit_cfg != null:
		var span: float = float(orbit_cfg["span"])
		var count: int = _shards_for(span, long_len)
		var cars: Array[GamePlatform] = []
		for i in range(count):
			var cfg: Dictionary = entry.duplicate()
			cfg["name"] = "%s-%d" % [entry["name"], i]
			cfg["radius"] = radius
			cfg["arc"] = [start_a, start_a + long_len / radius]
			cfg["step"] = true
			cfg["act"] = act
			var car: GamePlatform = GamePlatform.new(cfg)
			cars.append(car)
			platforms.append(car)
		orbits.append({
			"name": entry["name"],
			"radius": radius,
			"middle": (start_a + end_a) * 0.5,
			"span": span,
			"long": long_len,
			"rush": float(orbit_cfg.get("rush", 1.0)),
			"cars": cars,
			"power": String(entry.get("power", "")),
			"act": act,
		})
		return

	var p_cfg: Dictionary = entry.duplicate()
	p_cfg["radius"] = radius
	p_cfg["arc"] = [start_a, end_a]
	p_cfg["act"] = act
	var platform: GamePlatform = GamePlatform.new(p_cfg)
	platforms.append(platform)

	for x in entry.get("part", []):
		debris_spots.append({
			"angle": anchor + float(x) / radius,
			"radius": radius,
			"heavy": false,
			"floor": platform if act == 2 or platform.turn_rate != 0.0 else null,
			"act": act,
		})
	for c in entry.get("cell", []):
		cell_spots.append({
			"angle": anchor + float(c[0]) / radius,
			"radius": radius + float(c[1]),
			"floor": platform,
		})
	var shelter_cfg: Variant = entry.get("shelter", null)
	if shelter_cfg == null:
		return
	if bool(shelter_cfg.get("dive", false)):
		debris_spots.append({
			"angle": end_a + SHELTER_DEBRIS_X / radius,
			"radius": radius + SHELTER_DEBRIS_UP,
			"heavy": false,
			"floor": platform,
			"act": act,
		})
	var roof_arc: Array = [
		end_a + GimmickTuning.SHELTER_TUBE[0] / radius,
		end_a + GimmickTuning.SHELTER_TUBE[1] / radius,
	]
	platforms.append(GamePlatform.new({
		"name": "%sRoof" % entry["name"],
		"radius": radius + GimmickTuning.SHELTER_ROOF,
		"arc": roof_arc,
		"step": true,
		"act": act,
	}))


func find_platform(platform_name: String) -> GamePlatform:
	# 발판이 수백 개라 이름으로 바로 찾는다. 만드는 도중에는 새로 생긴 것만 더한다
	while _named < platforms.size():
		if not _by_name.has(platforms[_named].name):
			_by_name[platforms[_named].name] = platforms[_named]
		_named += 1
	return _by_name.get(platform_name, null)


static func is_over(platform: GamePlatform, angle: float, half_width: float, ahead: float = 0.0) -> bool:
	if platform.loose or platform.is_behind_in(ahead):
		return false
	var offset: float = angle - platform.angle_in(ahead)
	var wrapped: float = atan2(sin(offset), cos(offset))
	return absf(wrapped) <= (platform.length * 0.5 + half_width) / platform.radius
