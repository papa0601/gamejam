class_name TinaSoundBridge
extends SoundSynth

## [singularity2 연결 코드] papa의 이름 있는 소리 이벤트를 tina AudioManager(EventBus 경유)로 보낸다.
## tina에 대응 효과음이 있는 이벤트는 papa 합성음을 내지 않고 EventBus 신호만 쏜다 → AudioManager가 SFX 버스로 재생.
## 대응이 없는 이벤트(play_tone 일반 신호음, 경보, 삼켜짐)는 papa 합성음을 그대로 쓴다.
## cue()는 papa 코드에서 특정 play_tone 자리를 tina 효과음으로 바꿀 때 부른다.

func _bus() -> Node:
	return get_node_or_null(^"/root/EventBus")


func play_jump() -> void:
	var bus := _bus()
	if bus == null:
		super.play_jump()
		return
	bus.player_jumped.emit(null, 1.0, false, false)


func play_land(force: float) -> void:
	var bus := _bus()
	if bus == null:
		super.play_land(force)
		return
	bus.player_landed.emit(null, &"heavy" if force >= 0.8 else &"normal", force)


## 펜로즈 충격(히트스톱 시작). tina는 히트스톱이 풀릴 때 충격음을 내므로 여기서는 소리 없음.
func play_hit() -> void:
	if _bus() == null:
		super.play_hit()


## 히트스톱이 풀린 뒤의 반동. 강하면 펜로즈 암전음, 약하면 밀기 반동음.
func play_pop(power: float) -> void:
	var bus := _bus()
	if bus == null:
		super.play_pop(power)
		return
	var kind: StringName = &"penrose" if power >= PenroseTuning.HIT_STOP_POWER else &"push"
	bus.penrose_leap_fired.emit(kind, power, Vector2.ZERO)


## 타이틀에서 시작: tina BGM을 처음부터 튼다.
func play_start() -> void:
	var am := get_node_or_null(^"/root/AudioManager")
	if am == null:
		super.play_start()
		return
	if not am.is_bgm_playing():
		am.play_bgm()


func play_escape() -> void:
	var bus := _bus()
	if bus == null:
		super.play_escape()
		return
	bus.ending_triggered.emit(&"papa_exit", "")


## papa 코드의 개별 신호음 자리 → tina 효과음. 없는 키면 아무것도 하지 않는다.
func cue(key: StringName) -> void:
	var bus := _bus()
	if bus == null:
		return
	match key:
		&"pickup": bus.item_picked.emit(&"papa_cell")
		&"radio": bus.log_buoy_read.emit(&"papa_log")
		&"fusion": bus.platforms_fused.emit(null, 0, 0)
		&"shatter": bus.platform_shattered.emit(null)
		&"overheat": bus.beam_ended.emit(null, &"overheat")
		_:
			var am := get_node_or_null(^"/root/AudioManager")
			if am != null:
				am.play_sfx(key)
