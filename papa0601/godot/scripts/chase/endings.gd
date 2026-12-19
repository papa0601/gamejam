class_name EndingsData
extends RefCounted

const ENDINGS: Array[Dictionary] = [
	{
		"exit": "exitHome",
		"name": "L2 귀환",
		"color": 0x4fd8ee,
		"lines": "돌아왔다.\n보고서 첫 줄에 수확률을 적다가, 지운다.",
		"record": "이번에는 ‘설비 노후화’로 고쳐 쓰게 두지 않는다.",
	},
	{
		"exit": "exitAhead",
		"name": "L4 조우",
		"color": 0xc08cff,
		"lines": "앞서 탈출한 동료의 구조선.\n“늦었네. 그래도 왔구나.”",
		"record": "가져온 기록을 건네자, 동료는 한참 말이 없었다.",
	},
	{
		"exit": "exitBehind",
		"name": "L5 표류",
		"color": 0x4fe0a0,
		"lines": "오래된 탐사선 잔해 사이.\n뒤를 보면 블랙홀이 꺼져 가는 불씨처럼 남아 있다.",
		"record": "탐사선의 송신기로 기록을 띄워 보낸다. 누군가는 듣겠지.",
	},
	{
		"exit": "exitFar",
		"name": "L3 완전 이탈",
		"color": 0xffc46b,
		"lines": "더 멀리.\n아무도 이 블랙홀을 다시 찾지 못하게.",
		"record": "가져온 기록도 태운다. 방법을 아는 사람이 남지 않도록.",
	},
]
