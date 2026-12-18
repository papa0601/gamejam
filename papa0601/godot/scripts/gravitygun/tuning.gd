class_name GunTuning
extends RefCounted

const LIMITS: Array[Dictionary] = [
	{"height": 450.0, "up": 0.0, "side": 0.35, "down": 1.0},
	{"height": 750.0, "up": 0.15, "side": 0.35, "down": 1.0},
	{"height": 800.0, "up": 0.4, "side": 0.7, "down": 1.0},
	{"height": 1050.0, "up": 0.6, "side": 0.7, "down": 1.0},
	{"height": 1100.0, "up": 1.0, "side": 1.0, "down": 1.0},
]
const WEAK_RANGE: float = 0.6

const JAM_UP: float = 0.3
const JAM_SLOPE: float = 0.5

const RANGE: Dictionary = {"fixed": 340.0, "wave": 600.0, "heavy": 600.0, "light": 740.0}
const BREAK_RANGE: float = 1.25
const AIM_SLACK: float = 110.0
const STICKY_TIME: float = 0.14

const PLATFORM_SPEED: Dictionary = {"fixed": 0.0, "heavy": 12.0, "light": 460.0}
const PLATFORM_ACCEL: Dictionary = {"fixed": 0.0, "heavy": 40.0, "light": 1700.0}
const CATCH_SPEED: float = 820.0
const DOCK_GAP: float = 16.0
const DOCK_DROP: float = 3.0
const HOVER_FALL: float = 240.0

const REEL_SPEED: float = 660.0
const REEL_ACCEL: float = 3600.0
const REEL_SIDE: float = 0.55
const REEL_HOP: float = 230.0
const REEL_SAG: float = 0.25

const RECOIL_ACCEL: Dictionary = {"fixed": 2900.0, "heavy": 2900.0, "light": 1300.0}
const RECOIL_SPEED: float = 520.0

const CHARGE: float = 1.0
const DRAIN_GROUND: float = 0.2
const DRAIN_AIR: float = 0.6
