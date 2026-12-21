class_name GamePlatform
extends RefCounted

const LANDING_SHARE: float = 0.7
const SINK_DRAG: float = 1.0
const DRAG: float = 3.2
const DIP_SPRING: float = 60.0
const LOWEST: float = 480.0
const HIGHEST: float = 16000.0
const COLLAPSE_PULL: float = 260.0
const SWALLOWED: float = 270.0

static var reaction_mode: String = "drift"

var name: String = ""
var weight: String = "fixed"
var stone: bool = false
var wave: bool = false
var shelter: Variant = null
var fork: Variant = null
var secret: bool = false
var veiled: bool = false
var wide: bool = false
var junk: float = 0.0
var act: int = 1
var hub: bool = false
var unlock: String = ""
var power: String = ""
var shield: bool = false
var loose: bool = false
var drift: float = 0.0
var behind: bool = false
var depth: float = 0.0
var behind_in: Callable = Callable()
var path: Callable = Callable()
## 블랙홀을 도는 빠르기(라디안/초)와 얹힌 고리(비행 구간)
var turn_rate: float = 0.0
var lane: int = -1

var home: Dictionary = {}
var angle: float = 0.0
var radius: float = 0.0
var length: float = 0.0
var mass: int = 1
var radius_before: float = 0.0
var moved_angle: float = 0.0
var moved_radius: float = 0.0
var speed_around: float = 0.0
var speed_out: float = 0.0
var held: bool = false
var touched: bool = false
var has_rest: bool = false
var rest: float = 0.0
var sinking: bool = false
var collapsing: float = 0.0


func _init(cfg: Dictionary) -> void:
	name = cfg.get("name", "")
	weight = cfg.get("weight", "fixed")
	stone = cfg.get("step", false)
	wave = cfg.get("wave", false)
	shelter = cfg.get("shelter", null)
	fork = cfg.get("fork", null)
	secret = cfg.get("secret", false)
	veiled = cfg.get("veiled", false)
	wide = cfg.get("wide", false)
	junk = float(cfg.get("junk", 0.0))
	turn_rate = float(cfg.get("turn_rate", 0.0))
	lane = int(cfg.get("lane", -1))
	act = int(cfg.get("act", 1))
	hub = bool(cfg.get("hub", false))
	unlock = String(cfg.get("unlock", ""))
	power = String(cfg.get("power", ""))
	shield = bool(cfg.get("shield", false))
	var arc: Array = cfg["arc"]
	var r: float = float(cfg["radius"])
	home = {
		"angle": (float(arc[0]) + float(arc[1])) * 0.5,
		"radius": r,
		"length": (float(arc[1]) - float(arc[0])) * r,
		"mass": 1,
	}
	drift = turn_rate * r
	reset()


func reset() -> void:
	angle = home["angle"]
	radius = home["radius"]
	length = home["length"]
	mass = home["mass"]
	radius_before = radius
	moved_angle = 0.0
	moved_radius = 0.0
	speed_around = 0.0
	speed_out = 0.0
	held = false
	touched = false
	has_rest = false
	rest = 0.0
	sinking = false
	collapsing = 0.0


func collapse() -> void:
	if collapsing == 0.0 and radius != INF:
		collapsing = 20.0


func vanish() -> void:
	reset()
	radius = INF
	radius_before = INF


func angle_in(ahead: float) -> float:
	if ahead > 0.0 and path.is_valid():
		return float(path.call(ahead))
	return angle + turn_rate * ahead


func is_behind_in(ahead: float) -> bool:
	if behind_in.is_valid():
		return bool(behind_in.call(ahead))
	return false


var start: float:
	get:
		return angle - length * 0.5 / radius

var end: float:
	get:
		return angle + length * 0.5 / radius

var grabbable: bool:
	get:
		return collapsing == 0.0 and not behind and not loose and not shield

var movable: bool:
	get:
		return weight != "fixed"

var thrust: float:
	get:
		return by_mass(GimmickTuning.CHIP_THRUST) if weight == "light" else 1.0


func by_mass(values: Array[float]) -> float:
	var idx: int = mini(mass, values.size()) - 1
	return values[maxi(0, idx)]


func landed_on() -> void:
	kick(by_mass(GimmickTuning.CHIP_KICK) * LANDING_SHARE)


func jumped_off() -> void:
	kick(by_mass(GimmickTuning.CHIP_KICK))
	sinking = weight == "light" and reaction_mode == "drift"


func kick(speed: float) -> void:
	if weight != "light":
		return
	if reaction_mode == "bounce" and not has_rest:
		has_rest = true
		rest = radius
	speed_out -= speed


func move_to(target_angle: float) -> void:
	if radius == INF or collapsing > 0.0:
		return
	moved_angle = target_angle - angle
	angle = target_angle


func step(dt: float, ridden: bool) -> void:
	if radius == INF:
		return
	if collapsing > 0.0:
		fall(dt)
		return
	if not movable:
		if turn_rate != 0.0:
			moved_angle = turn_rate * dt
			angle += moved_angle
		return
	if held or ridden:
		sinking = false
	if held:
		has_rest = false
		touched = true
	if not held:
		slow_down(dt)
	held = false

	var prev_angle: float = angle
	var prev_radius: float = radius
	radius_before = prev_radius
	angle += (speed_around * dt) / prev_radius + turn_rate * dt
	radius = clampf(prev_radius + speed_out * dt, LOWEST, HIGHEST)
	moved_angle = angle - prev_angle
	moved_radius = radius - prev_radius


func fall(dt: float) -> void:
	collapsing += COLLAPSE_PULL * dt
	radius_before = radius
	radius -= collapsing * dt
	moved_radius = radius - radius_before
	moved_angle = 0.0
	if radius <= SWALLOWED:
		vanish()


func slow_down(dt: float) -> void:
	speed_around *= exp(-DRAG * dt)
	speed_out *= exp(-(SINK_DRAG if sinking else DRAG) * dt)
	if has_rest:
		speed_out += (rest - radius) * DIP_SPRING * dt
