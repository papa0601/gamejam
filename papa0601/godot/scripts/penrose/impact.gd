class_name Impact
extends RefCounted

var scene: Node
var freeze: float = 0.0
var _stretch_tween: Tween = null
var _pop_tween: Tween = null


func _init(game_scene: Node) -> void:
	scene = game_scene


func holds(dt: float) -> bool:
	if freeze <= 0.0:
		return false
	freeze -= dt
	return true


func play(result: Dictionary, player: Player) -> void:
	var kind: String = result["kind"]
	var power: float = float(result["power"])
	var hold: float = lerpf(PenroseTuning.HIT_STOP[0], PenroseTuning.HIT_STOP[1], power) if (kind == "penrose" and power >= PenroseTuning.HIT_STOP_POWER) else 0.0
	freeze = hold

	player.stretch = Vector2(1.0 + 0.3 * power, 1.0 - 0.28 * power)
	kill_stretch_tween()
	_stretch_tween = scene.create_tween()
	if hold > 0.0:
		_stretch_tween.tween_interval(hold)
	_stretch_tween.tween_property(player, "stretch", Vector2.ONE, 0.52).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	if kind == "penrose":
		scene.sound.play_hit()
		if _pop_tween != null and _pop_tween.is_valid():
			_pop_tween.kill()
		_pop_tween = scene.create_tween()
		if hold > 0.0:
			_pop_tween.tween_interval(hold)
		_pop_tween.tween_callback(func() -> void:
			scene.shake_camera(0.12 + 0.18 * power, 0.003 + 0.011 * power)
			scene.sound.play_pop(power)
		)

	if hold == 0.0:
		return

	scene.play_impact_zoom(hold, 1.0 + 0.09 * power)


func kill_stretch_tween() -> void:
	if _stretch_tween != null and _stretch_tween.is_valid():
		_stretch_tween.kill()
		_stretch_tween = null


func reset() -> void:
	freeze = 0.0
	kill_stretch_tween()
	if _pop_tween != null and _pop_tween.is_valid():
		_pop_tween.kill()
		_pop_tween = null
	scene.reset_camera_zoom()
