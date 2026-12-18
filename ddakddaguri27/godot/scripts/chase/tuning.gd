class_name ChaseTuning
extends RefCounted

const CALM_SIZE: float = 310.0
const WARN_TIME: float = 2.6
const SWELL_TIME: float = 2.5
const GRACE_TIME: float = 1.0

const STAGES: Array[Dictionary] = [
	{"from": "blockD", "head_start": 640.0, "rise": 22.0},
	{"from": "blockF", "head_start": 560.0, "rise": 40.0},
	{"from": "blockH", "head_start": 680.0, "rise": 26.0},
	{"from": "blockI", "head_start": 560.0, "rise": 50.0},
	{"from": "blockJ", "head_start": 540.0, "rise": 46.0},
]
const FAR_GAP: float = 760.0
const FAR_SPEED: float = 130.0
