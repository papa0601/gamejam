class_name Act2Map
extends RefCounted

# =====================================================================
#  2막: 에르고 링 붕괴
#  블랙홀을 한 바퀴 두른 발전 링. 각도(deg)는 절대값으로 0이 위, 시계 방향이 +.
#  deg는 발판 가운데, long은 길이(px). 셀과 부품의 x는 발판 가운데 기준.
#  간격은 1막(130~190px)보다 넓은 150~265px. 그보다 먼 곳은 특수 발판, 중력건, 퍼즐이 필요하다.
#  hub: 다시 시작하는 자리. power: 그 전원이 들어와야 움직이는 발판.
#  unlock: 그 코어를 뽑아야 나타나는 발판. shield: 차폐 외벽(중력건이 듣지 않는다).
#  아래층(1800~2200)은 빠르지만 붕괴 4~5단계에 삼켜지고, 위층(2450~2650)은 멀지만 끝까지 남는다.
#  배치는 점프 도달 거리 표와 tests/reach_test.gd로 검산했다.
# =====================================================================

const ROUTE: Array[Dictionary] = [
	# 착지 갑판 → 관제실: 넓어진 간격 익히기
	{"name": "r2Dock", "deg": 0.00, "radius": 1900, "long": 460, "hub": true},
	{"name": "r2A1", "deg": 14.48, "radius": 1975, "long": 110, "step": true},
	{"name": "r2A2", "deg": 23.20, "radius": 2050, "long": 100, "step": true, "cell": [[0, 120]]},
	{"name": "r2A3", "deg": 31.47, "radius": 2125, "long": 110, "step": true, "junk": 1.7},
	{"name": "r2Control", "deg": 43.11, "radius": 2200, "long": 380, "hub": true},

	# 관제실 → α 수집로: 파편 고리(궤도 고리 전원)
	{"name": "r2B1", "deg": 55.22, "radius": 2120, "long": 100, "step": true},
	{"name": "r2O1", "deg": 70.34, "radius": 2040, "long": 100, "orbit": {"span": 760, "rush": 1.2}, "power": "orbit"},
	{"name": "r2B2", "deg": 88.85, "radius": 1960, "long": 110, "step": true},
	{"name": "r2O2", "deg": 102.19, "radius": 1880, "long": 90, "orbit": {"span": 560, "rush": 1.5}, "power": "orbit"},
	{"name": "r2Alpha", "deg": 124.03, "radius": 1800, "long": 420, "hub": true, "cell": [[-150, 110]]},

	# α → 발사탑 기단: 쉘터로 튀어 올라 중력건으로 잡기
	{"name": "r2E1", "deg": 138.94, "radius": 1880, "long": 110, "step": true},
	{"name": "r2E2", "deg": 153.40, "radius": 1860, "long": 430, "shelter": {"sink": 16.0}},
	{"name": "r2E3", "deg": 164.84, "radius": 2200, "long": 150, "step": true, "cell": [[60, 120]]},
	{"name": "r2E4", "deg": 178.23, "radius": 2330, "long": 130, "step": true, "weight": "heavy"},
	{"name": "r2Shuttle", "deg": 189.77, "radius": 2450, "long": 460, "hub": true},

	# 발사탑 기단 → β 수집로: 파편 고리 또는 무거운 블록을 중력건으로 건너기
	{"name": "r2W1", "deg": 201.46, "radius": 2360, "long": 120, "step": true, "weight": "heavy", "cell": [[-20, 120]]},
	{"name": "r2O3", "deg": 213.60, "radius": 2280, "long": 90, "orbit": {"span": 640, "rush": 1.3}, "power": "orbit"},
	{"name": "r2W2", "deg": 228.65, "radius": 2190, "long": 120, "step": true, "weight": "heavy", "cell": [[20, 120]]},
	{"name": "r2W3", "deg": 237.18, "radius": 2100, "long": 110, "step": true, "junk": 1.6},
	{"name": "r2W4", "deg": 245.95, "radius": 2010, "long": 110, "step": true},
	{"name": "r2W5", "deg": 255.13, "radius": 1920, "long": 110, "step": true, "cell": [[0, 120]]},
	{"name": "r2Beta", "deg": 269.61, "radius": 1830, "long": 420, "hub": true, "cell": [[150, 110]]},
	{"name": "r2WH", "deg": 215.00, "radius": 2200, "long": 150, "step": true, "weight": "heavy"},
	{"name": "r2Archive", "deg": 212.42, "radius": 2560, "long": 280, "weight": "heavy"},

	# β → 착지 갑판: 중력파(중력파 발생기 전원). 꺼지면 오른쪽 틈이 360px로 벌어진다
	{"name": "r2V1", "deg": 285.00, "radius": 1820, "long": 120, "step": true},
	{"name": "r2WV1", "deg": 295.09, "radius": 1850, "long": 130, "wave": true, "step": true, "power": "wave"},
	{"name": "r2V2", "deg": 310.04, "radius": 1860, "long": 120, "step": true, "cell": [[0, 115]]},
	{"name": "r2V3", "deg": 320.47, "radius": 1870, "long": 100, "step": true, "junk": 1.4},
	{"name": "r2WV2", "deg": 330.08, "radius": 1880, "long": 130, "wave": true, "step": true, "power": "wave"},
	{"name": "r2V4", "deg": 344.94, "radius": 1890, "long": 130, "step": true},

	# 투석기 착지대(서쪽)와 놓쳤을 때 받아 주는 낮은 발판
	{"name": "r2T1", "deg": 288.00, "radius": 2040, "long": 240, "hub": true, "cell": [[0, 120]]},
	{"name": "r2Catch1", "deg": 279.50, "radius": 1365, "long": 380, "step": true, "shelter": {"sink": 0.0}},

	# 하부 순환로 → γ 심부 코어: 붕괴 2단계에서 삼켜진다
	{"name": "r2L1", "deg": 17.14, "radius": 1740, "long": 110, "step": true},
	{"name": "r2L2", "deg": 30.31, "radius": 1590, "long": 100, "step": true, "junk": 1.5},
	{"name": "r2L3", "deg": 44.55, "radius": 1450, "long": 110, "step": true},
	{"name": "r2L4", "deg": 60.08, "radius": 1330, "long": 120, "step": true, "cell": [[0, 110]]},
	{"name": "r2L5", "deg": 75.52, "radius": 1270, "long": 100, "step": true, "junk": 1.3},
	{"name": "r2Catch2", "deg": 92.55, "radius": 1300, "long": 220, "step": true},
	{"name": "r2L6", "deg": 110.69, "radius": 1250, "long": 100, "step": true},
	{"name": "r2L7", "deg": 125.74, "radius": 1280, "long": 110, "step": true, "junk": 1.2},
	{"name": "r2L8", "deg": 141.71, "radius": 1230, "long": 100, "step": true, "part": [0]},
	{"name": "r2Gamma", "deg": 165.04, "radius": 1200, "long": 420, "hub": true, "shelter": {"sink": 0.0, "dive": true}},
	{"name": "r2G1", "deg": 181.57, "radius": 1630, "long": 130, "step": true, "cell": [[0, 120]]},
	{"name": "r2G2", "deg": 171.71, "radius": 2090, "long": 130, "step": true, "weight": "heavy"},

	# 투석기 착지대(동쪽)와 α로 내려가는 무거운 블록
	{"name": "r2T2", "deg": 95.00, "radius": 2350, "long": 240, "hub": true, "cell": [[0, 120]]},
	{"name": "r2BH", "deg": 108.00, "radius": 2100, "long": 120, "step": true, "weight": "heavy"},

	# α 코어를 뽑으면 펼쳐지는 비상 승강 블록(쉘터를 건너뛰는 지름길)
	{"name": "r2Lift1", "deg": 150.00, "radius": 2150, "long": 140, "step": true, "weight": "heavy", "unlock": "alpha"},
	{"name": "r2Lift2", "deg": 158.00, "radius": 2240, "long": 120, "step": true, "weight": "heavy", "unlock": "alpha"},

	# 관제실 → 동쪽 중계소: 부표 블록을 당겨 클램프에 물리면 다리가 된다(동쪽 중계소는 차폐 외벽)
	{"name": "r2U1", "deg": 53.79, "radius": 2300, "long": 110, "step": true},
	{"name": "r2U2", "deg": 60.65, "radius": 2400, "long": 110, "step": true, "junk": 1.6},
	{"name": "r2U3", "deg": 67.47, "radius": 2500, "long": 130, "step": true, "cell": [[0, 45]]},
	{"name": "r2RelayE", "deg": 83.45, "radius": 2490, "long": 420, "hub": true, "shield": true, "cell": [[140, 45]]},
	{"name": "r2BuoyE", "deg": 74.23, "radius": 2330, "long": 130, "weight": "light", "step": true},

	# 동쪽 중계소 퍼즐: 아래 턱의 표시 자리에서 코일을 위로 밀어 회로 소켓에 넣는다. 턱은 동쪽 착지대와 이어진다
	{"name": "r2RelayEL", "deg": 87.80, "radius": 2370, "long": 160, "step": true, "cell": [[10, 45]]},
	{"name": "r2CoilE", "deg": 91.25, "radius": 2515, "long": 70, "weight": "light", "step": true},

	# 동쪽 상층 회랑: 동쪽 착지대 → 상층 회랑 → 발사탑 기단(늦게까지 남는 높은 길)
	{"name": "r2C1", "deg": 103.30, "radius": 2450, "long": 110, "step": true},
	{"name": "r2CO1", "deg": 115.60, "radius": 2550, "long": 100, "orbit": {"span": 760, "rush": 1.1}},
	{"name": "r2C2", "deg": 130.22, "radius": 2600, "long": 120, "step": true, "cell": [[0, 120]]},
	{"name": "r2CH", "deg": 143.11, "radius": 2650, "long": 130, "step": true, "weight": "heavy", "cell": [[0, 120]]},
	{"name": "r2Gallery", "deg": 152.83, "radius": 2620, "long": 320, "hub": true},
	{"name": "r2C3", "deg": 162.38, "radius": 2600, "long": 110, "step": true, "junk": 1.4},
	{"name": "r2CW", "deg": 169.44, "radius": 2600, "long": 130, "wave": true, "step": true},
	{"name": "r2C4", "deg": 180.34, "radius": 2540, "long": 120, "step": true, "cell": [[0, 115]]},

	# β → 서쪽 착지대 → 서쪽 중계소
	{"name": "r2X1", "deg": 282.70, "radius": 1935, "long": 100, "step": true},
	{"name": "r2Y1", "deg": 297.23, "radius": 2150, "long": 110, "step": true},
	{"name": "r2Y2", "deg": 304.27, "radius": 2260, "long": 110, "step": true, "junk": 1.5},
	{"name": "r2RelayW", "deg": 314.61, "radius": 2370, "long": 400, "hub": true, "shield": true, "cell": [[150, 45]]},

	# 서쪽 중계소 퍼즐: 멀리 떠 있는 코일을 당겨 오고, 아래 턱에서 위로 밀어 소켓에 넣는다
	{"name": "r2CoilW", "deg": 329.34, "radius": 2200, "long": 70, "weight": "light", "step": true},
	{"name": "r2RelayWL", "deg": 318.94, "radius": 2250, "long": 160, "step": true, "cell": [[10, 45]]},

	# 서쪽 상층 회랑: 서쪽 중계소 → 서쪽 회랑 → 기록 보관소
	{"name": "r2D1", "deg": 304.58, "radius": 2480, "long": 110, "step": true},
	{"name": "r2DO1", "deg": 292.34, "radius": 2560, "long": 100, "orbit": {"span": 760, "rush": 1.1}},
	{"name": "r2D2", "deg": 277.76, "radius": 2600, "long": 120, "step": true, "cell": [[0, 120]]},
	{"name": "r2DH", "deg": 264.83, "radius": 2640, "long": 130, "step": true, "weight": "heavy", "cell": [[0, 120]]},
	{"name": "r2Spur", "deg": 255.07, "radius": 2610, "long": 320, "hub": true},
	{"name": "r2D3", "deg": 245.50, "radius": 2600, "long": 110, "step": true, "junk": 1.4},
	{"name": "r2DW", "deg": 234.92, "radius": 2600, "long": 130, "wave": true, "step": true},
	{"name": "r2D4", "deg": 227.78, "radius": 2610, "long": 120, "step": true, "cell": [[0, 115]]},
	{"name": "r2D5", "deg": 220.19, "radius": 2600, "long": 110, "step": true},

	# 기록 보관소 ↔ 발사탑 기단
	{"name": "r2A6", "deg": 201.89, "radius": 2505, "long": 130, "step": true},

	# 발사탑: 코어를 직결하면 블랙홀이 쫓아 올라온다. 꼭대기 발사대까지 오른다
	{"name": "r2K1", "deg": 186.26, "radius": 2560, "long": 120, "step": true},
	{"name": "r2K2", "deg": 192.01, "radius": 2665, "long": 110, "step": true},
	{"name": "r2K3", "deg": 186.59, "radius": 2770, "long": 110, "step": true, "junk": 1.4},
	{"name": "r2K4", "deg": 191.81, "radius": 2875, "long": 110, "step": true, "cell": [[0, 110]]},
	{"name": "r2KMid", "deg": 185.33, "radius": 2980, "long": 260, "hub": true, "cell": [[60, 115]]},
	{"name": "r2K5", "deg": 192.58, "radius": 3200, "long": 130, "step": true, "weight": "heavy"},
	{"name": "r2K6", "deg": 187.86, "radius": 3305, "long": 110, "step": true},
	{"name": "r2KW", "deg": 193.10, "radius": 3410, "long": 130, "wave": true, "step": true},
	{"name": "r2K7", "deg": 201.06, "radius": 3460, "long": 110, "step": true},
	{"name": "r2Pad", "deg": 195.01, "radius": 3570, "long": 340, "hub": true},

	# 숨은 구조물: 축퇴 안정탑(관리자 권한이 있어야 작동). 착지 갑판에서 반시계 방향 위
	{"name": "r2H1", "deg": 355.48, "radius": 2010, "long": 110, "step": true},
	{"name": "r2H2", "deg": 348.37, "radius": 2120, "long": 110, "step": true},
	{"name": "r2H3", "deg": 341.36, "radius": 2230, "long": 110, "step": true, "junk": 1.5},
	{"name": "r2AnchorBase", "deg": 331.13, "radius": 2340, "long": 380, "hub": true},

	# 안정탑: 기단에서 재기동하면 블랙홀이 쫓아 올라온다. 꼭대기 천정 제어실까지 오른다
	{"name": "r2Z1", "deg": 334.31, "radius": 2450, "long": 120, "step": true},
	{"name": "r2Z2", "deg": 328.31, "radius": 2555, "long": 110, "step": true},
	{"name": "r2ZO", "deg": 337.42, "radius": 2655, "long": 90, "orbit": {"span": 520, "rush": 1.3}},
	{"name": "r2Z3", "deg": 348.61, "radius": 2735, "long": 110, "step": true},
	{"name": "r2ZMid", "deg": 341.81, "radius": 2840, "long": 260, "hub": true, "cell": [[-60, 115]]},
	{"name": "r2Z4", "deg": 334.23, "radius": 3060, "long": 130, "step": true, "weight": "heavy"},
	{"name": "r2Z5", "deg": 339.16, "radius": 3165, "long": 110, "step": true, "junk": 1.3},
	{"name": "r2Z6", "deg": 334.57, "radius": 3270, "long": 110, "step": true, "cell": [[0, 110]]},
	{"name": "r2Zenith", "deg": 340.96, "radius": 3380, "long": 340, "hub": true},
]

const START: String = "r2Dock"

# 거점 이름표
const HUBS: Dictionary = {
	"r2Dock": {"name": "착지 갑판", "color": 0xa9d4ff},
	"r2Control": {"name": "관제실", "color": 0xf4f8ff},
	"r2Alpha": {"name": "α 수집로", "color": 0xffb45c},
	"r2Beta": {"name": "β 수집로", "color": 0x6fd8ff},
	"r2Gamma": {"name": "γ 심부 코어", "color": 0xff6a8a},
	"r2Shuttle": {"name": "발사탑 기단", "color": 0x7dffb0},
	"r2T1": {"name": "서쪽 투석 착지대", "color": 0xffd36b},
	"r2T2": {"name": "동쪽 투석 착지대", "color": 0xffd36b},
	"r2Archive": {"name": "기록 보관소", "color": 0xd6a8ff},
	"r2RelayE": {"name": "동쪽 중계소", "color": 0x8ff3c8},
	"r2RelayW": {"name": "서쪽 중계소", "color": 0x8ff3c8},
	"r2Gallery": {"name": "동쪽 상층 회랑", "color": 0xc9d2e6},
	"r2Spur": {"name": "서쪽 상층 회랑", "color": 0xc9d2e6},
	"r2KMid": {"name": "발사탑 중층", "color": 0x7dffb0},
	"r2Pad": {"name": "발사대", "color": 0x7dffb0},
	"r2AnchorBase": {"name": "축퇴 안정탑 기단", "color": 0xffc46b},
	"r2ZMid": {"name": "안정탑 중층", "color": 0xffc46b},
	"r2Zenith": {"name": "천정 제어실", "color": 0xffc46b},
}
# 시설 그림(창문과 지붕)을 그리지 않는 거점
const BARE_HUBS: Array[String] = ["r2T1", "r2T2", "r2KMid", "r2ZMid"]

# 상호작용 장치(E). x는 발판 가운데 기준 px.
const DEVICES: Array[Dictionary] = [
	{"on": "r2Dock", "x": 120.0, "kind": "log", "id": "dock"},
	{"on": "r2Control", "x": -70.0, "kind": "power", "id": "control"},
	{"on": "r2Control", "x": 95.0, "kind": "log", "id": "control"},
	{"on": "r2Alpha", "x": -30.0, "kind": "core", "id": "alpha"},
	{"on": "r2Alpha", "x": 135.0, "kind": "sling", "id": "alpha"},
	{"on": "r2Beta", "x": 30.0, "kind": "core", "id": "beta"},
	{"on": "r2Beta", "x": -135.0, "kind": "sling", "id": "beta"},
	{"on": "r2Gamma", "x": -130.0, "kind": "core", "id": "gamma"},
	{"on": "r2Shuttle", "x": 60.0, "kind": "launch_base", "id": "launch"},
	{"on": "r2Shuttle", "x": -160.0, "kind": "power", "id": "shuttle"},
	{"on": "r2Archive", "x": 0.0, "kind": "blackbox", "id": "archive"},
	{"on": "r2RelayE", "x": -90.0, "kind": "relay", "id": "east"},
	{"on": "r2RelayW", "x": -70.0, "kind": "relay", "id": "west"},
	{"on": "r2Gallery", "x": 0.0, "kind": "log", "id": "gallery"},
	{"on": "r2Spur", "x": 0.0, "kind": "log", "id": "spur"},
	{"on": "r2Pad", "x": 20.0, "kind": "shuttle", "id": "shuttle"},
	{"on": "r2AnchorBase", "x": 10.0, "kind": "anchor_base", "id": "anchor"},
	{"on": "r2Zenith", "x": 20.0, "kind": "anchor", "id": "anchor"},
]

# 중력건 퍼즐: 가벼운 블록(block)을 밀거나 당겨 소켓 자리에 넣는다.
# 가까이 오면(magnet) 소켓이 끌어당기고, catch 안에 들어오면 물린다.
# lock: 물린 블록은 그 자리에 고정되어 발판이 된다. relay: 그 중계소의 회로가 이어진다.
const SOCKETS: Array[Dictionary] = [
	{"id": "bridgeE", "block": "r2BuoyE", "deg": 70.81, "radius": 2497.0, "lock": true, "catch": 40.0, "magnet": 120.0,
		"name": "부표 클램프", "line": "부표 블록이 클램프에 물렸습니다. 이제 밟고 건널 수 있습니다"},
	{"id": "relayE", "block": "r2CoilE", "deg": 96.76, "radius": 2772.0, "relay": "east", "lock": true, "catch": 48.0, "magnet": 135.0,
		"name": "동쪽 중계소 회로 연결", "line": "발사탑으로 가는 전력선 하나가 살아났습니다"},
	# 받침대(hold): 당겨 온 코일을 중계소 오른쪽 끝 바로 옆에 붙잡아 둔다. 중력건으로 잡으면 놓아준다.
	{"id": "cradleW", "block": "r2CoilW", "deg": 320.68, "radius": 2367.0, "hold": true, "catch": 30.0, "magnet": 95.0},
	{"id": "relayW", "block": "r2CoilW", "deg": 322.82, "radius": 2528.0, "relay": "west", "lock": true, "catch": 48.0, "magnet": 150.0,
		"name": "서쪽 중계소 회로 연결", "line": "발사탑으로 가는 전력선 하나가 살아났습니다"},
]
# 미는 자리 표시(바닥에 그린다). x는 발판 가운데 기준 px.
const MARKS: Array[Dictionary] = [
	{"on": "r2RelayEL", "x": 10.0, "socket": "relayE"},
	{"on": "r2RelayWL", "x": 10.0, "socket": "relayW"},
]
const RELAYS: Dictionary = {
	"east": {"name": "동쪽 중계소", "socket": "relayE"},
	"west": {"name": "서쪽 중계소", "socket": "relayW"},
}
const RELAYS_NEEDED: int = 2

# 중력 투석기: 블랙홀 회전 방향(시계)으로 링 반대편까지 던진다.
# 최저점에서 Space를 누르면 착지대(target), 놓치면 낮은 비상 발판(fallback)으로 떨어진다.
const SLINGS: Dictionary = {
	"alpha": {"target": "r2T1", "fallback": "r2Catch1"},
	"beta": {"target": "r2T2", "fallback": "r2Catch2"},
}
const SLING_LIMIT: float = 1450.0

const CORES: Dictionary = {
	"alpha": {"name": "α 코어", "color": 0xffb45c},
	"beta": {"name": "β 코어", "color": 0x6fd8ff},
	"gamma": {"name": "γ 코어", "color": 0xff6a8a},
}
const CORES_NEEDED: int = 2

# 블랙홀의 크기와 붕괴 일정(2막 경과 시간 기준, 초). size + SWALLOW_MARGIN 아래의 발판이 삼켜진다.
# 붕괴 사이에도 CREEP(px/초)만큼 계속 부푼다.
const START_SIZE: float = 640.0
const SWALLOW_MARGIN: float = 90.0
const CREEP: float = 0.9
const SURGES: Array[Dictionary] = [
	{"at": 70.0, "size": 1000.0, "warn": 8.0, "swell": 3.5,
		"name": "붕괴 1단계", "line": "블랙홀이 부풀어 오릅니다. 붉은 선 아래의 발판은 삼켜집니다"},
	{"at": 150.0, "size": 1300.0, "warn": 10.0, "swell": 4.0,
		"name": "붕괴 2단계 — 하부 순환로", "line": "하부 순환로와 γ 심부 코어가 곧 지평선에 닿습니다"},
	{"at": 240.0, "size": 1500.0, "warn": 10.0, "swell": 4.0,
		"name": "붕괴 3단계 — 투석기 정지", "line": "블랙홀이 너무 커져 중력 투석기 궤도가 사라집니다"},
	{"at": 330.0, "size": 1720.0, "warn": 12.0, "swell": 4.5,
		"name": "붕괴 4단계 — α 수집로", "line": "α 수집로와 낮은 길이 삼켜집니다. 높은 곳으로!"},
	{"at": 420.0, "size": 2060.0, "warn": 12.0, "swell": 5.0,
		"name": "붕괴 5단계 — 아래층 전체", "line": "착지 갑판, β 수집로, 서쪽 착지대가 삼켜집니다. 상층 회랑만 남습니다"},
	{"at": 520.0, "size": 2400.0, "warn": 14.0, "swell": 5.0,
		"name": "최종 붕괴", "line": "발사탑 기단이 지평선에 닿습니다. 그 전에 코어를 직결하세요"},
]
const GAMMA_ADVANCE: float = 25.0

# 마지막 등반: 기단에서 시작하면 블랙홀이 주인공을 쫓아 올라온다.
# 멀리 떨어져 있으면(FAR_GAP) 빠르게, 가까우면 RISE로. 쓰러지면 그 탑의 마지막 거점 HEAD 아래로 물러난다.
const FINALE_RISE: float = 44.0
const FINALE_FAR_GAP: float = 720.0
const FINALE_FAR_SPEED: float = 150.0
const FINALE_HEAD: float = 640.0
const FINALES: Dictionary = {
	"launch": {"base": "r2Shuttle", "top": "r2Pad", "name": "발사 시퀀스",
		"line": "발사탑이 깨어났습니다. 블랙홀이 쫓아 올라옵니다 — 꼭대기 발사대로!", "color": 0x7dffb0},
	"anchor": {"base": "r2AnchorBase", "top": "r2Zenith", "name": "안정장치 재기동",
		"line": "안정탑이 깨어났습니다. 블랙홀이 쫓아 올라옵니다 — 꼭대기 천정 제어실로!", "color": 0xffc46b},
}

# 1막 출구 → 2막 수송: 캡슐이 닫히고 솟아오르고, 빛 속에서 링으로 내려앉는다(초).
const RIDE_CLOSE: float = 0.45
const RIDE_UP: float = 1.25
const RIDE_DOWN: float = 1.7
const RIDE_OPEN: float = 0.35
const RIDE_RISE: float = 720.0
const RIDE_DROP: float = 700.0
const RIDE_LAND_X: float = -60.0

# 시설 기록. 단말(E)이나 사건 때 왼쪽 아래에 뜬다.
const LOGS: Dictionary = {
	"arrive": {"title": "에르고 링 · 착지 갑판", "lines": [
		"[자동 방송] 에르고 링 비상. 축퇴 안정장치 3기 중 3기 정지.",
		"[자동 방송] 생존자는 링 반대편 위의 발사탑으로 이동하십시오.",
		"[알림] E 키로 단말과 장치를 조작할 수 있다.",
	]},
	"authority": {"title": "관리자 인증", "lines": [
		"[인증] 관리자 전용선 하차 확인. 관측실 기록 원본의 서명과 일치.",
		"[인증] 축퇴 안정탑 제어 권한이 부여되었습니다.",
		"[관제] 안정탑은 착지 갑판에서 반시계 방향 위에 있습니다.",
	]},
	"dock": {"title": "착지 갑판 단말", "lines": [
		"[정비 기록] 셔틀 '귀향'호는 발사탑 꼭대기 발사대에 묶여 있다.",
		"[정비 기록] 점화 조건: 수집 코어 2기 직결 + 동·서 중계소 회로 복구.",
		"[관제] 수집 코어는 셋. α(동쪽 아래), β(서쪽 아래), γ(하부 순환로 끝).",
		"[관제] 아래층은 빠르지만 먼저 가라앉는다. 위층 회랑은 멀어도 끝까지 남는다.",
	]},
	"control": {"title": "관제실", "lines": [
		"[관제] 남은 전력으로는 한쪽만 돌릴 수 있다.",
		"[관제] 궤도 고리를 돌리면 동쪽(α)으로 가는 파편 고리가 움직인다.",
		"[관제] 중력파 발생기를 켜면 서쪽(β)으로 가는 중력파 발판이 움직인다.",
		"[관제] 동쪽 중계소는 이 위. 부표 블록을 중력건으로 당겨 클램프에 물리면 다리가 된다.",
	]},
	"relay_east": {"title": "동쪽 중계소", "lines": [
		"[중계소] 회로 코일 이탈. 코일을 소켓에 다시 넣어야 한다.",
		"[중계소] 차폐 외벽: 중력건이 벽에는 듣지 않는다. 코일만 움직인다.",
		"[낙서] \"위로 밀려면 아래에서 밀어라. 표시된 턱에 서라.\"",
	]},
	"relay_west": {"title": "서쪽 중계소", "lines": [
		"[중계소] 회로 코일이 링 밖으로 떠내려갔다.",
		"[낙서] \"당기면 내 옆으로 오고, 밀면 나에게서 멀어진다. 순서를 생각해.\"",
	]},
	"relay_done": {"title": "중계소", "lines": [
		"[중계소] 회로 정상. 발사탑으로 전력 송출 중.",
	]},
	"alpha": {"title": "α 수집로", "lines": [
		"[α] 코어 분리 확인. 수집로 비상 승강 블록 전개.",
		"[α] 중력 투석기: 블랙홀을 스치며 링 반대편(서쪽 착지대)으로 직행.",
		"[낙서] \"가장 깊이 내려갔을 때 Space. 놓치면 아래로 떨어진다.\"",
	]},
	"beta": {"title": "β 수집로", "lines": [
		"[β] 코어 분리 확인. 냉각수 배관 파열 — 수집로 출력 급감.",
		"[β] 중력 투석기: 블랙홀을 스치며 링 반대편(동쪽 착지대)으로 직행.",
		"[β] 투석 궤도는 블랙홀이 일정 크기를 넘으면 계산할 수 없다.",
	]},
	"gamma": {"title": "γ 심부 코어", "lines": [
		"[γ] 이 구역은 설계 수명이 지났다. 코어를 뽑으면 블랙홀이 출렁인다.",
		"[γ] 붕괴 일정이 앞당겨졌다.",
		"[낙서] \"쉘터에서 웅크렸다 튀어 올라, 총으로 위의 무거운 블록을 잡아라.\"",
	]},
	"gallery": {"title": "동쪽 상층 회랑", "lines": [
		"[회랑] 정비용 높은 길. 아래층이 모두 가라앉아도 이 길은 발사탑까지 이어진다.",
		"[낙서] \"무거운 블록은 당기면 내가 끌려간다. 셀부터 챙겨.\"",
	]},
	"spur": {"title": "서쪽 상층 회랑", "lines": [
		"[회랑] 서쪽 중계소 ↔ 기록 보관소 ↔ 발사탑 기단.",
		"[회랑] 중력파 발판은 깜빡인 뒤 움직인다. 가까워질 때까지 기다려라.",
	]},
	"launch_base": {"title": "발사탑 기단", "lines": [
		"[발사탑] 셔틀 '귀향'호는 꼭대기 발사대에 있다.",
		"[발사탑] 코어를 직결하면 발사 시퀀스가 시작된다. 링의 남은 중력이 한꺼번에 풀린다.",
		"[발사탑] 경고: 시퀀스가 시작되면 블랙홀이 탑을 따라 올라온다.",
	]},
	"anchor_locked": {"title": "축퇴 안정탑 기단", "lines": [
		"[안정탑] 수동 재기동 제어반. 관리자 권한이 필요합니다.",
		"[안정탑] 등록된 관리자: 관측실 담당 연구원(실종).",
		"[낙서] \"관측실 기록 원본을 가진 사람만 이 탑을 깨울 수 있다.\"",
	]},
	"anchor_base": {"title": "축퇴 안정탑 기단", "lines": [
		"[안정탑] 관리자 확인. 코어 2기를 넣으면 안정장치를 다시 걸 수 있다.",
		"[안정탑] 재기동하면 블랙홀이 마지막으로 크게 출렁인다. 꼭대기 천정 제어실에서 닻을 내려라.",
	]},
	"archive": {"title": "기록 보관소 · 블랙박스", "lines": [
		"[블랙박스] 사고 직전, 출력 시험을 위해 안정장치를 일부러 껐다.",
		"[블랙박스] 경보는 꺼져 있었다. 보고서에는 '설비 노후화'라고 적힐 예정이었다.",
		"[블랙박스] 원본 확보. 결말에 기록이 남는다.",
	]},
}

# 시간에 따라 일어나는 사건. log가 있으면 기록창에, cap이 있으면 화면 위에 뜬다.
const EVENTS: Array[Dictionary] = [
	{"at": 1.5, "log": "arrive"},
	{"at": 35.0, "shake": 0.004, "cap": {"name": "외곽 수집판 이탈", "line": "발전 링의 바깥 판이 떨어져 나갔습니다. 블랙홀이 조금씩 부풀고 있습니다", "color": 0xff9a4a}},
	{"at": 120.0, "say": {"title": "자동 방송", "lines": ["[자동 방송] 축퇴 안정장치 재가동 실패. 링 하강 속도 증가.", "[자동 방송] 하부 순환로 인원은 즉시 상층으로 이동하십시오."]}},
	{"at": 290.0, "say": {"title": "자동 방송", "lines": ["[자동 방송] 외부 구조 신호 없음.", "[자동 방송] 아래층 인원은 상층 회랑으로 대피하십시오."]}},
	{"at": 470.0, "say": {"title": "자동 방송", "lines": ["[자동 방송] 최종 붕괴까지 1분.", "[자동 방송] 발사탑 기단이 마지막 탈출 지점입니다."]}},
]

const ENDINGS: Dictionary = {
	"full": {"title": "탈출 성공", "name": "과충전 도약", "color": 0xffd36b,
		"lines": "세 코어의 빛이 셔틀을 블랙홀의 회전에서 떼어 냈다.\n무너지는 에르고 링을 내려다보며, 당신은 가장 먼 궤도로 날아올랐다."},
	"two": {"title": "탈출 성공", "name": "귀향", "color": 0x7dffb0,
		"lines": "두 코어로 겨우 점화한 셔틀이 링을 박차고 올랐다.\n등 뒤에서 에르고 링이 지평선 너머로 접혀 들어갔다."},
	"anchor": {"title": "숨은 결말", "name": "닻 내림", "color": 0xffc46b,
		"lines": "관측실의 서명으로 안정장치를 다시 걸었다. 링이 떨어지기를 멈췄다.\n블랙홀은 천천히 제 크기로 가라앉았고, 당신은 꺼지지 않는 링 위에 남았다."},
	"fail": {"title": "탈출 실패", "name": "링 추락", "color": 0xff6a5a,
		"lines": "마지막 탈출 지점이 지평선 너머로 사라졌다.\n에르고 링은 아무도 태우지 않은 채 블랙홀 속으로 접혀 들어갔다."},
}
const BLACKBOX_LINE: String = "블랙박스 원본도 함께였다. 이번 사고는 '설비 노후화'로 끝나지 않는다."
const ANCHOR_BLACKBOX_LINE: String = "안정탑의 송신기가 블랙박스 원본을 링 바깥으로 되풀이해 보내고 있다."
