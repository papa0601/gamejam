class_name Chase
extends RefCounted

var scene: Node
var rings: Rings
var stages: Array[Dictionary] = []
var platform: GamePlatform
var start_order: int = 0
var start_end: float = 0.0

var size: float = ChaseTuning.CALM_SIZE
var active: bool = false
var warning: float = 0.0
var time_elapsed: float = 0.0
var stage: Dictionary = {}
var swell_from: float = ChaseTuning.CALM_SIZE
var swell_to: float = 0.0
# 2막: 쫓아오지 않고 정해진 때에 정해진 크기로 단계적으로 부푼다(surge).
var scripted: bool = false
var swell_time: float = ChaseTuning.SWELL_TIME


func _init(game_scene: Node, rings_ref: Rings) -> void:
	scene = game_scene
	rings = rings_ref
	for st in ChaseTuning.STAGES:
		var d: Dictionary = st.duplicate()
		d["order"] = rings.platforms.find(rings.find_platform(String(st["from"])))
		stages.append(d)
	platform = rings.find_platform(String(ChaseTuning.STAGES[0]["from"]))
	start_order = int(stages[0]["order"])
	start_end = float(platform.home["angle"]) + float(platform.home["length"]) * 0.5 / float(platform.home["radius"])
	calm()


func calm() -> void:
	scripted = false
	swell_time = ChaseTuning.SWELL_TIME
	size = ChaseTuning.CALM_SIZE
	active = false
	warning = 0.0
	time_elapsed = 0.0
	stage = stages[0]
	swell_from = size
	swell_to = 0.0


func enter_scripted(start_size: float) -> void:
	scripted = true
	active = true
	size = start_size
	warning = 0.0
	swell_time = ChaseTuning.SWELL_TIME
	time_elapsed = swell_time
	swell_from = size
	swell_to = size


func surge(target: float, warn_time: float, swell_length: float) -> void:
	swell_from = size
	swell_to = maxf(size, target)
	swell_time = swell_length
	time_elapsed = 0.0
	warning = warn_time
	scene.shake_camera(minf(warn_time, 3.0), 0.0015)
	scene.sound.play_alarm(minf(warn_time, 3.0))


var threatening: bool:
	get:
		return active and (not scripted or warning > 0.0 or swelling)


func restart(checkpoint: GamePlatform) -> void:
	if checkpoint.name == Flight.PORT:
		_give_up()
		size = Flight.hole_size()
		return
	if scripted:
		return
	if not _in_chase(checkpoint):
		calm()
		return
	active = true
	stage = stage_at(checkpoint)
	size = maxf(ChaseTuning.CALM_SIZE, float(checkpoint.home["radius"]) - float(stage["head_start"]))
	warning = 0.0
	time_elapsed = ChaseTuning.SWELL_TIME - ChaseTuning.GRACE_TIME
	swell_from = size
	swell_to = size


func _in_chase(p: GamePlatform) -> bool:
	if p == null or p.act != 1 or p.name == Flight.PORT or p.fork == Flight.PORT:
		return false
	return rings.platforms.find(p) >= start_order


## 추격 시작 발판(blockD)을 밟지 않고 건너뛰어도 추격 구간에 들어섰으면 시작한다
func _entered(player: Player, checkpoint: GamePlatform) -> GamePlatform:
	if player.grounded and _in_chase(player.standing_on):
		return player.standing_on
	if _in_chase(checkpoint):
		return checkpoint
	if player.angle_around >= start_end and player.radius >= float(platform.home["radius"]):
		return platform
	return null


var swelling: bool:
	get:
		return active and time_elapsed < swell_time and swell_to > size + 4.0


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
	if scripted:
		if warning > 0.0:
			warning -= dt
			if warning <= 0.0:
				_swell()
			return
		if time_elapsed < swell_time:
			time_elapsed += dt
			size = lerpf(swell_from, swell_to, Easing.cubic_in_out(clampf(time_elapsed / swell_time, 0.0, 1.0)))
		return
	if not active:
		var entered: GamePlatform = _entered(player, checkpoint)
		if entered != null:
			_begin(entered)
		return
	if warning > 0.0:
		if _in_chase(checkpoint):
			stage = stage_at(checkpoint)
			swell_to = maxf(swell_to, float(checkpoint.home["radius"]) - float(stage["head_start"]))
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


func _begin(ref: GamePlatform) -> void:
	active = true
	stage = stage_at(ref)
	warning = ChaseTuning.WARN_TIME
	time_elapsed = 0.0
	swell_from = size
	swell_to = maxf(ChaseTuning.CALM_SIZE, float(ref.home["radius"]) - float(stage["head_start"]))
	scene.shake_camera(ChaseTuning.WARN_TIME, 0.0015)
	scene.sound.play_alarm(ChaseTuning.WARN_TIME)
	scene.captions.arrive(platform)
	scene.logs.air(LogData.CHASE)


func _swell() -> void:
	scene.shake_camera(swell_time, 0.005)
	scene.sound.play_tone("sawtooth", swell_time, 38.0, 90.0, 0.16)
