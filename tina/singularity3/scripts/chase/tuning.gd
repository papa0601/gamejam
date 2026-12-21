class_name ChaseTuning
extends RefCounted

const CALM_SIZE: float = 310.0
const WARN_TIME: float = 3.2
const SWELL_TIME: float = 3.0
const GRACE_TIME: float = 2.0

const STAGES: Array[Dictionary] = [
	{"from": "blockD", "head_start": 700.0, "rise": 14.0},
	{"from": "blockF", "head_start": 620.0, "rise": 25.0},
	{"from": "blockH", "head_start": 740.0, "rise": 16.0},
	{"from": "blockI", "head_start": 620.0, "rise": 31.0},
	{"from": "blockJ", "head_start": 600.0, "rise": 28.0},
]
## 쫓기는 동안은 펜로즈가 이만큼 더 높이 올려 준다(조금 일찍 눌러도 다음 발판에 닿게)
const LIFT: float = 260.0
const FAR_GAP: float = 900.0
const FAR_SPEED: float = 90.0
