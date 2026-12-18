class_name EndingsData
extends RefCounted

# 1막 갈림길의 출구. 끝이 아니라 2막(에르고 링)으로 가는 탈것이다.
# L2·L4·L5는 평범한 수송 캡슐, 관측실 기록을 찾으면 열리는 L3은 관리자 전용선(2막의 숨은 구조물 권한).
const ENDINGS: Array[Dictionary] = [
	{
		"exit": "exitHome",
		"name": "L2 수송 캡슐",
		"color": 0x4fd8ee,
		"lines": "평범한 화물 수송 캡슐. 에르고 링 착지 갑판으로 간다.",
	},
	{
		"exit": "exitAhead",
		"name": "L4 수송 캡슐",
		"color": 0xc08cff,
		"lines": "평범한 화물 수송 캡슐. 에르고 링 착지 갑판으로 간다.",
	},
	{
		"exit": "exitBehind",
		"name": "L5 수송 캡슐",
		"color": 0x4fe0a0,
		"lines": "평범한 화물 수송 캡슐. 에르고 링 착지 갑판으로 간다.",
	},
	{
		"exit": "exitFar",
		"name": "L3 관리자 전용선",
		"color": 0xffc46b,
		"lines": "관측실 연구원의 전용 캡슐. 타는 사람에게 관리자 권한이 따라간다.",
	},
]
