class_name Chase
extends RefCounted

var scene: Node
var rings: Rings
var stages: Array[Dictionary] = []
var platform: GamePlatform

var size: float = ChaseTuning.CALM_SIZE
var active: bool = false
var warning: float = 0.0
var time_elapsed: float = 0.0
var stage: Dictionary = {}
var swell_from: float = ChaseTuning.CALM_SIZE
var swell_to: float = 0.0


func _init(game_scene: Node, rings_ref: Rings) -> void:
	scene = game_scene
	rings = rings_ref
	for st in ChaseTuning.STAGES:
		var d: Dictionary = st.duplicate()
		d["order"] = rings.platforms.find(rings.find_platform(String(st["from"])))
		stages.append(d)
	platform = rings.find_platform(String(ChaseTuning.STAGES[0]["from"]))
	calm()


func calm() -> void:
	size = ChaseTuning.CALM_SIZE
	active = false
	warning = 0.0
	time_elapsed = 0.0
	stage = stages[0]
	swell_from = size
	swell_to = 0.0


func restart(checkpoint: GamePlatform) -> void:
	if checkpoint.name == Flight.PORT:
		_give_up()
		size = Flight.hole_size()
		return
	if not active:
		return
	stage = stage_at(checkpoint)
	size = maxf(ChaseTuning.CALM_SIZE, float(checkpoint.home["radius"]) - float(stage["head_start"]))
	warning = 0.0
	time_elapsed = ChaseTuning.SWELL_TIME - ChaseTuning.GRACE_TIME
	swell_from = size
	swell_to = size


var swelling: bool:
	get:
		return active and time_elapsed < ChaseTuning.SWELL_TIME and swell_to > size + 4.0


func stage_at(checkpoint: GamePlatform) -> Dictionary:
	var order: int = rings.platforms.find(checkpoint)
	var chosen: Dictionary = stages[0]
	for st in stages:
		if int(st["order"]) <= order:
			chosen = st
	return chosen


## 하늘까지는 쫓아오지 못한다. 그 자리에서 낙사 구역으로 남는다
func _give_up() -> void:
	active = false
	warning = 0.0


func step(dt: float, player: Player, checkpoint: GamePlatform) -> void:
	if checkpoint.name == Flight.PORT:
		_give_up()
		size = move_toward(size, Flight.hole_size(), Flight.HOLE_SPEED * dt)
		return
	if not active:
		if player.grounded and player.standing_on == platform:
			_begin()
		return
	if warning > 0.0:
		warning -= dt
		if warning <= 0.0:
			_swell()
		return
	stage = stage_at(checkpoint)
	time_elapsed += dt
	if time_elapsed < ChaseTuning.SWELL_TIME:
		size = lerpf(swell_from, swell_to, Easing.cubic_in_out(clampf(time_elapsed / ChaseTuning.SWELL_TIME, 0.0, 1.0)))
		return
	var far: bool = player.radius - size > ChaseTuning.FAR_GAP
	size += (ChaseTuning.FAR_SPEED if far else float(stage["rise"])) * dt


func _begin() -> void:
	active = true
	warning = ChaseTuning.WARN_TIME
	time_elapsed = 0.0
	swell_from = size
	swell_to = float(platform.home["radius"]) - float(stage["head_start"])
	scene.shake_camera(ChaseTuning.WARN_TIME, 0.0015)
	scene.sound.play_alarm(ChaseTuning.WARN_TIME)
	scene.logs.air(LogData.CHASE)


func _swell() -> void:
	scene.shake_camera(ChaseTuning.SWELL_TIME, 0.005)
	scene.sound.play_tone("sawtooth", ChaseTuning.SWELL_TIME, 38.0, 90.0, 0.16)
