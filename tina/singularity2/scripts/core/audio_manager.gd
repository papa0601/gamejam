extends Node

## 오토로드 AudioManager (GDD §9-6). 사운드는 BGM 1곡 + 중력총 합성음 2가지(scripts/gravgun/gravgun_audio.gd) + 효과음 WAV(SFX_FILES).
## 이 노드는 소리를 합성하지 않는다. 버스를 만들고, BGM을 심리스 루프로 틀고, BGM DSP·덕킹·펜로즈 암전과 EventBus 효과음 재생을 처리한다.
##
## 버스 (시작 시 AudioServer에 만든다. 이미 있으면 그대로 쓴다):
##   Master (HardLimiter, ceiling audio.master_ceiling_db)
##   ├ WorldMix (암전 제어 서브버스) ← BGM (HPF 24dB → LPF 24dB → Amplify(덕킹) → Reverb)
##   ├ Gravgun (HUD 대역: HPF 500 Hz → LPF 3000 Hz). 중력총 효과음 AudioStreamPlayer.bus = "Gravgun"
##   └ Sfx (효과음 WAV. WorldMix 밖이라 펜로즈 암전 중에도 들린다. 게인 = sfx_volume)
## 구역·상태별 필터 값: data/audio_dsp_states.csv (참고 자료 docs/reference/audio_blackhole_direction.md 표).
## 주파수는 로그 보간 k = 1 - exp(-speed · raw_delta), cur = exp(lerp(log(cur), log(target), k)).
## 시간 분리(§9-3): 모든 오디오 타이머·보간은 _process의 실시간 delta(raw_delta)를 쓴다. Engine.time_scale은 건드리지 않는다.
## 디버그 토글: dsp_enabled(false = BGM 원음 바이패스), dsp_extreme(false = 강함 / true = 극한).
## 입력: EventBus(altitude_changed, beam_started/ended, player_landed, platforms_fused, penrose_leap_charged, hitstop_requested)
##       player_jumped, penrose_debris_picked, item_picked, penrose_leap_fired, log_buoy_read, ending_triggered, platform_shattered (효과음)
##       dive_state_changed(dive_charge, skim_active, skim_left: 다이빙 응축 덕킹·필터, 유예 중 최대)
##       + bind_player(player)로 받은 플레이어의 질의(charging, grounded_platform().is_shelter(), fall_speed()).

const BUS_WORLD_MIX := &"WorldMix"
const BUS_BGM := &"BGM"
const BUS_GRAVGUN := &"Gravgun"
const BUS_SFX := &"Sfx"
## 효과음 키 → 파일(config.sfx_dir 기준). 여러 개면 번갈아 튼다.
## jump ← player_jumped, land ← player_landed, fusion ← platforms_fused, pickup ← penrose_debris_picked·item_picked,
## overheat ← beam_ended(reason overheat), radio ← log_buoy_read, ending ← ending_triggered, shatter ← platform_shattered,
## penrose_blackout ← penrose_leap_fired(penrose) 후 히트스톱이 풀릴 때, penrose_push ← penrose_leap_fired(push),
## dive_riser ← dive_state_changed (응축 시작부터 재생, 유예 중 반복, 유예가 끝나면 정지)
const SFX_FILES := {
	&"jump": ["sfx_jump_1.wav", "sfx_jump_2.wav"],
	&"land": ["sfx_land_1.wav", "sfx_land_2.wav"],
	&"fusion": ["sfx_fusion.wav"],
	&"pickup": ["sfx_pickup.wav"],
	&"overheat": ["sfx_overheat.wav"],
	&"radio": ["sfx_radio.wav"],
	&"ending": ["sfx_ending_chord.wav"],
	&"shatter": ["sfx_shatter.wav"],
	&"penrose_blackout": ["sfx_penrose_blackout_1.wav", "sfx_penrose_blackout_2.wav"],
	&"penrose_push": ["sfx_penrose_push_1.wav", "sfx_penrose_push_2.wav"],
	&"dive_riser": ["sfx_dive_riser.wav"],
}
## BGM 버스 효과 순서
enum Fx { HPF, LPF, AMP, REVERB }

var config: AudioConfig
var config_override: AudioConfig ## 테스트: _ready 전에 넣으면 GameData 대신 이 값을 쓴다(예: BGM 경로 없음 폴백)
var states: Dictionary = {}
var gravity: GravityConfig

var dsp_enabled := true:
	set(value):
		dsp_enabled = value
		_apply_bypass()
var dsp_extreme := false

var bgm_available := false
var bgm_stream: AudioStream
var bgm_players: Array[AudioStreamPlayer] = []
var _active := 0
var _fade := -1.0 ## 크로스페이드 진행(초). <0 이면 없음

## 현재 DSP 값(보간 중)과 목표
var current := {"hpf": 20.0, "lpf": 22000.0, "q": 0.85, "duck": 0.0, "wet": 0.03, "dry": 1.0}
var target := current.duplicate()

## 입력 상태
var player_r := 1150.0
var player_theta := 0.0
var beam_active := false
var dive_charge := 0.0
var skim_active := false
var _impact_left := 0.0
var _player: Node

## 암전 상태: 0 = 없음, 1 = 공격, 2 = 유지, 3 = 복귀
var blackout_phase := 0
var blackout_time := 0.0
var _blackout_hold := 0.0
var _blackout_recover := 0.0
var world_mix_db := 0.0

## 효과음
var sfx_streams: Dictionary = {} ## key → Array[AudioStream]
var sfx_players: Dictionary = {} ## key → AudioStreamPlayer
var _sfx_turn: Dictionary = {} ## key → 다음 변형 번호(번갈아)
var last_sfx: StringName = &"" ## 테스트·디버그: 마지막으로 튼 효과음 키
var last_sfx_stream: AudioStream
var _last_hitstop := 0.0
var _blackout_sfx_left := -1.0 ## 펜로즈 충격음 대기(실시간 초). <0 이면 없음
var riser_active := false
var _riser_armed := true ## 유예가 끝나 끊은 뒤에는 응축이 0으로 돌아올 때까지 다시 틀지 않는다

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var data: GameDataSet = GameData.data if has_node("/root/GameData") else null
	config = config_override if config_override != null else (data.audio if data != null and data.audio != null else AudioConfig.new())
	states = data.audio_states if data != null else {}
	gravity = data.gravity if data != null and data.gravity != null else GravityConfig.new()
	ensure_buses()
	SaveService.progress_changed.connect(_apply_saved_bus_gains)
	_connect_events()
	_load_bgm()
	_load_sfx()
	_recompute_target(0.0)
	current = target.duplicate()
	_apply_dsp()
	play_bgm()

func _exit_tree() -> void:
	# 종료 시 재생 중인 MP3 playback이 AudioServer에 남지 않게 스트림을 놓는다(누수 경고 방지).
	stop_bgm()
	for p in bgm_players:
		p.stream = null
	bgm_stream = null
	for p in sfx_players.values():
		p.stop()
		p.stream = null
	sfx_streams.clear()
	for pair in _event_links():
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])

# ── 버스 ─────────────────────────────────────────────────────────────────
## 버스와 효과를 만든다. 몇 번 불러도 같은 결과(이미 있으면 효과만 확인).
func ensure_buses() -> void:
	var master := AudioServer.get_bus_index(&"Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		AudioServer.add_bus_effect(master, _make_limiter())
	var world := _ensure_bus(BUS_WORLD_MIX, &"Master")
	var bgm := _ensure_bus(BUS_BGM, BUS_WORLD_MIX)
	if AudioServer.get_bus_effect_count(bgm) != Fx.size():
		while AudioServer.get_bus_effect_count(bgm) > 0:
			AudioServer.remove_bus_effect(bgm, 0)
		var hpf := AudioEffectHighPassFilter.new()
		hpf.db = AudioEffectFilter.FILTER_24DB
		var lpf := AudioEffectLowPassFilter.new()
		lpf.db = AudioEffectFilter.FILTER_24DB
		var reverb := AudioEffectReverb.new()
		reverb.room_size = config.reverb_room
		reverb.damping = config.reverb_damping
		AudioServer.add_bus_effect(bgm, hpf)
		AudioServer.add_bus_effect(bgm, lpf)
		AudioServer.add_bus_effect(bgm, AudioEffectAmplify.new())
		AudioServer.add_bus_effect(bgm, reverb)
	var gun := _ensure_bus(BUS_GRAVGUN, &"Master")
	if AudioServer.get_bus_effect_count(gun) == 0:
		var g_hpf := AudioEffectHighPassFilter.new()
		g_hpf.cutoff_hz = config.gravgun_hpf_hz
		var g_lpf := AudioEffectLowPassFilter.new()
		g_lpf.cutoff_hz = config.gravgun_lpf_hz
		AudioServer.add_bus_effect(gun, g_hpf)
		AudioServer.add_bus_effect(gun, g_lpf)
	_ensure_bus(BUS_SFX, &"Master")
	AudioServer.set_bus_volume_db(world, world_mix_db)
	_apply_saved_bus_gains()
	_apply_bypass()

func _apply_saved_bus_gains() -> void:
	_set_bus_gain(&"Master", "master_volume")
	_set_bus_gain(BUS_BGM, "music_volume")
	_set_bus_gain(BUS_GRAVGUN, "sfx_volume")
	if AudioServer.get_bus_index(BUS_SFX) >= 0:
		_set_bus_gain(BUS_SFX, "sfx_volume")

func _set_bus_gain(bus_name: StringName, option: String) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	var value: Variant = SaveService.options.get(option)
	var gain := float(value) if value is float or value is int else float(SaveService.DEFAULT_OPTIONS[option])
	gain = clampf(gain, 0.0, 1.0)
	AudioServer.set_bus_mute(index, gain == 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(gain) if gain > 0.0 else -80.0)

func _ensure_bus(bus_name: StringName, send: StringName) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, send)
	return index

func _make_limiter() -> AudioEffect:
	if ClassDB.class_exists(&"AudioEffectHardLimiter"):
		var hard: AudioEffect = ClassDB.instantiate(&"AudioEffectHardLimiter")
		hard.set(&"ceiling_db", config.master_ceiling_db)
		return hard
	var limiter := AudioEffectLimiter.new()
	limiter.ceiling_db = config.master_ceiling_db
	return limiter

func _apply_bypass() -> void:
	var bgm := AudioServer.get_bus_index(BUS_BGM)
	if bgm < 0:
		return
	for i in AudioServer.get_bus_effect_count(bgm):
		AudioServer.set_bus_effect_enabled(bgm, i, dsp_enabled)

# ── BGM ──────────────────────────────────────────────────────────────────
func _load_bgm() -> void:
	bgm_available = false
	bgm_stream = null
	if config.bgm_path.is_empty() or not ResourceLoader.exists(config.bgm_path):
		push_warning("AudioManager: BGM 파일이 없습니다(%s). 무음으로 계속합니다. tina/assets/incoming/2026-12-19/에서 복사하고 --import 하세요." % config.bgm_path)
		return
	bgm_stream = ResourceLoader.load(config.bgm_path) as AudioStream
	if bgm_stream == null:
		push_warning("AudioManager: BGM을 AudioStream으로 읽지 못했습니다(%s). 무음으로 계속합니다." % config.bgm_path)
		return
	if "loop" in bgm_stream:
		bgm_stream.set(&"loop", false) # 루프는 두 플레이어 크로스페이드로 직접 한다
	bgm_available = true
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.name = "Bgm%s" % ["A", "B"][i]
		player.bus = BUS_BGM
		player.stream = bgm_stream
		player.volume_db = -80.0
		add_child(player)
		bgm_players.append(player)

func play_bgm() -> void:
	if not bgm_available:
		return
	_active = 0
	_fade = -1.0
	bgm_players[0].volume_db = 0.0
	bgm_players[0].play(0.0)
	bgm_players[1].stop()

func stop_bgm() -> void:
	for p in bgm_players:
		p.stop()
	_fade = -1.0

func is_bgm_playing() -> bool:
	for p in bgm_players:
		if p.playing:
			return true
	return false

func _step_bgm_loop(raw_delta: float) -> void:
	if not bgm_available:
		return
	var a := bgm_players[_active]
	var b := bgm_players[1 - _active]
	var length := bgm_stream.get_length()
	if _fade < 0.0:
		if a.playing and length > config.bgm_crossfade_seconds * 2.0 and a.get_playback_position() >= length - config.bgm_crossfade_seconds:
			_fade = 0.0
			b.volume_db = -80.0
			b.play(0.0)
		elif not a.playing:
			a.volume_db = 0.0
			a.play(0.0) # 길이를 모르거나 아주 짧은 곡: 끝나면 다시
		return
	_fade += raw_delta
	var t := clampf(_fade / config.bgm_crossfade_seconds, 0.0, 1.0)
	# 등전력 크로스페이드
	a.volume_db = linear_to_db(maxf(cos(t * PI * 0.5), 0.0001))
	b.volume_db = linear_to_db(maxf(sin(t * PI * 0.5), 0.0001))
	if t >= 1.0:
		a.stop()
		b.volume_db = 0.0
		_active = 1 - _active
		_fade = -1.0

# ── 효과음 ───────────────────────────────────────────────────────────────
func _load_sfx() -> void:
	for key in SFX_FILES:
		var list: Array[AudioStream] = []
		for file in SFX_FILES[key]:
			var path: String = config.sfx_dir.path_join(file)
			var stream: AudioStream = ResourceLoader.load(path) as AudioStream if ResourceLoader.exists(path) else null
			if stream == null:
				push_warning("AudioManager: 효과음이 없습니다(%s). 그 소리만 무음으로 계속합니다." % path)
				continue
			list.append(stream)
		if list.is_empty():
			continue
		sfx_streams[key] = list
		var player := AudioStreamPlayer.new()
		player.name = "Sfx_%s" % key
		player.bus = BUS_SFX
		player.volume_db = config.dive_riser_volume_db if key == &"dive_riser" else config.sfx_volume_db
		player.max_polyphony = 1 if key == &"dive_riser" else 4
		add_child(player)
		sfx_players[key] = player
		_sfx_turn[key] = 0
	if sfx_players.has(&"dive_riser"):
		sfx_players[&"dive_riser"].finished.connect(_on_riser_finished)

## 효과음 하나를 튼다(변형이 여럿이면 번갈아). 파일이 없으면 기록만 하고 무음.
func play_sfx(key: StringName) -> void:
	last_sfx = key
	last_sfx_stream = null
	var list: Array = sfx_streams.get(key, [])
	if list.is_empty():
		return
	var i: int = _sfx_turn.get(key, 0) % list.size()
	_sfx_turn[key] = i + 1
	var player: AudioStreamPlayer = sfx_players[key]
	if player.stream != list[i]:
		player.stream = list[i]
	last_sfx_stream = list[i]
	player.play()

func stop_sfx(key: StringName) -> void:
	if sfx_players.has(key):
		sfx_players[key].stop()

func _step_sfx(raw_delta: float) -> void:
	if _blackout_sfx_left < 0.0:
		return
	_blackout_sfx_left -= raw_delta
	if _blackout_sfx_left <= 0.0:
		_blackout_sfx_left = -1.0
		play_sfx(&"penrose_blackout")

## 광자고리 접근(dive_charge > 0)에서 시작, 임계 접촉 유예 중엔 끝나도 다시 튼다. 유예가 끝나면 끊는다.
func _update_riser(charge: float, skim: bool) -> void:
	var was_skim := skim_active
	if was_skim and not skim:
		_set_riser(false)
		_riser_armed = false
		return
	if charge <= 0.0 and not skim:
		_set_riser(false)
		_riser_armed = true
		return
	if not riser_active and _riser_armed:
		_set_riser(true)

func _set_riser(on: bool) -> void:
	if on == riser_active:
		return
	riser_active = on
	if on:
		play_sfx(&"dive_riser")
	else:
		stop_sfx(&"dive_riser")

func _on_riser_finished() -> void:
	if riser_active and skim_active:
		play_sfx(&"dive_riser")

func _on_player_jumped(_platform: Node, _efficiency: float, _elastic: bool, _snap: bool) -> void:
	play_sfx(&"jump")

func _on_debris_picked(_debris: Node, _weight: float) -> void:
	play_sfx(&"pickup")

func _on_item_picked(_item_id: StringName) -> void:
	play_sfx(&"pickup")

func _on_log_buoy_read(_log_id: StringName) -> void:
	play_sfx(&"radio")

func _on_ending_triggered(_ending_id: StringName, _lagrange_id: String) -> void:
	play_sfx(&"ending")

func _on_platform_shattered(_platform: Node) -> void:
	play_sfx(&"shatter")

## 펜로즈 도약: 충격음은 히트스톱이 풀리는 순간(hitstop_requested가 먼저 온다). 밖에서 밀기는 바로 가벼운 반동음.
func _on_penrose_leap_fired(kind: StringName, _power: float, _origin: Vector2) -> void:
	if kind == &"penrose":
		if _last_hitstop > 0.0:
			_blackout_sfx_left = _last_hitstop
		else:
			play_sfx(&"penrose_blackout")
	else:
		play_sfx(&"penrose_push")
	_last_hitstop = 0.0

# ── 입력 ─────────────────────────────────────────────────────────────────
func _event_links() -> Array:
	if not has_node("/root/EventBus"):
		return []
	return [
		[EventBus.altitude_changed, _on_altitude_changed],
		[EventBus.beam_started, _on_beam_started],
		[EventBus.beam_ended, _on_beam_ended],
		[EventBus.player_landed, _on_player_landed],
		[EventBus.platforms_fused, _on_platforms_fused],
		[EventBus.dive_state_changed, on_dive_state],
		[EventBus.hitstop_requested, on_hitstop],
		[EventBus.run_restarted, _on_run_restarted],
		[EventBus.player_jumped, _on_player_jumped],
		[EventBus.penrose_debris_picked, _on_debris_picked],
		[EventBus.item_picked, _on_item_picked],
		[EventBus.penrose_leap_fired, _on_penrose_leap_fired],
		[EventBus.log_buoy_read, _on_log_buoy_read],
		[EventBus.ending_triggered, _on_ending_triggered],
		[EventBus.platform_shattered, _on_platform_shattered],
	]

func _connect_events() -> void:
	for pair in _event_links():
		var sig: Signal = pair[0]
		if not sig.is_connected(pair[1]):
			sig.connect(pair[1])

## 조립자가 초기 배치 후 부른다. 반경은 altitude_changed와 같은 GDD 단위다.
func bind_player(player: Node) -> void:
	_player = player
	if player != null:
		player_r = player.r
		player_theta = player.theta
		_recompute_target(0.0)
		current = target.duplicate()
		_apply_dsp()

func _on_altitude_changed(r: float, theta: float) -> void:
	player_r = r
	player_theta = theta

func _on_beam_started(_target: Node, _mode: StringName, _grounded: bool) -> void:
	beam_active = true

func _on_beam_ended(_target: Node, reason: StringName) -> void:
	beam_active = false
	if reason == &"overheat":
		play_sfx(&"overheat")

func _on_player_landed(_platform: Node, mass_class: StringName, _impact_speed: float) -> void:
	play_sfx(&"land")
	if mass_class == &"heavy":
		_impact_left = config.impact_duck_seconds

func _on_platforms_fused(_result: Node, _a: int, _b: int) -> void:
	_impact_left = config.impact_duck_seconds
	play_sfx(&"fusion")

## physics 다이빙 상태(EventBus 중계). 값이 바뀔 때만 오므로 마지막 값을 유지한다.
## skim_active(지평선 임계 접촉 유예) 동안은 응축 처리를 최대로 건다.
func on_dive_state(charge: float, skim: bool, _skim_left: float) -> void:
	_update_riser(charge, skim)
	dive_charge = clampf(charge, 0.0, 1.0)
	skim_active = skim

func _on_run_restarted() -> void:
	beam_active = false
	dive_charge = 0.0
	skim_active = false
	_set_riser(false)
	_riser_armed = true
	_blackout_sfx_left = -1.0
	_last_hitstop = 0.0
	_impact_left = 0.0
	_player = null
	blackout_phase = 0
	world_mix_db = 0.0
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_WORLD_MIX), 0.0)

# ── 펜로즈 암전 (WorldMix) ───────────────────────────────────────────────
## physics의 히트스톱 신호로 WorldMix를 순간 −80 dB → 히트스톱+α 유지 → 서서히 복귀. 모두 실시간.
func on_hitstop(duration: float) -> void:
	if duration <= 0.0:
		return
	_last_hitstop = duration
	blackout_phase = 1
	blackout_time = 0.0
	_blackout_hold = duration + config.blackout_extra_hold
	_blackout_recover = config.blackout_recover if duration >= config.blackout_short_threshold else config.blackout_recover_short

func _step_blackout(raw_delta: float) -> void:
	if blackout_phase == 0:
		return
	blackout_time += raw_delta
	var lin := 1.0
	var floor_lin := db_to_linear(config.blackout_db)
	match blackout_phase:
		1:
			var t := 1.0 if config.blackout_attack <= 0.0 else clampf(blackout_time / config.blackout_attack, 0.0, 1.0)
			lin = lerpf(1.0, floor_lin, t)
			if t >= 1.0:
				blackout_phase = 2
				blackout_time = 0.0
		2:
			lin = floor_lin
			if blackout_time >= _blackout_hold:
				blackout_phase = 3
				blackout_time = 0.0
		3:
			var t := clampf(blackout_time / _blackout_recover, 0.0, 1.0)
			lin = lerpf(floor_lin, 1.0, t * t)
			if t >= 1.0:
				blackout_phase = 0
				lin = 1.0
	world_mix_db = maxf(config.blackout_db, linear_to_db(maxf(lin, 0.000001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(BUS_WORLD_MIX), world_mix_db)

# ── DSP ──────────────────────────────────────────────────────────────────
func _process(delta: float) -> void:
	var raw_delta := delta # Engine.time_scale은 1로 유지된다(§9-3). 슬로우모션·히트스톱과 무관한 실시간
	_impact_left = maxf(0.0, _impact_left - raw_delta)
	_step_bgm_loop(raw_delta)
	_step_blackout(raw_delta)
	_step_sfx(raw_delta)
	var fast := _recompute_target(raw_delta)
	step_dsp(raw_delta, fast)

## 표 값 하나(빈 칸이면 fallback). extreme 열 우선.
func state_value(state_id: StringName, key: String, fallback: float) -> float:
	var row: Dictionary = states.get(state_id, {})
	var column := "%s_%s" % [key, "extreme" if dsp_extreme else "strong"]
	return float(row.get(column, fallback))

func _has_value(state_id: StringName, key: String) -> bool:
	var row: Dictionary = states.get(state_id, {})
	return row.has("%s_%s" % [key, "extreme" if dsp_extreme else "strong"])

static func log_lerp(a: float, b: float, t: float) -> float:
	return exp(lerpf(log(maxf(a, 1.0)), log(maxf(b, 1.0)), clampf(t, 0.0, 1.0)))

## 상태 하나를 가중치 w로 병합한다. 주파수는 로그 보간 후 min/max, 나머지는 선형 보간 후 규칙대로.
func _merge(out: Dictionary, state_id: StringName, w: float, lpf_min := true) -> void:
	if w <= 0.0 or not states.has(state_id):
		return
	if _has_value(state_id, "hpf"):
		out.hpf = maxf(out.hpf, log_lerp(out.hpf, state_value(state_id, "hpf", out.hpf), w))
	if _has_value(state_id, "lpf"):
		var v := log_lerp(out.lpf, state_value(state_id, "lpf", out.lpf), w)
		out.lpf = minf(out.lpf, v) if lpf_min else v
	if _has_value(state_id, "q"):
		out.q = maxf(out.q, lerpf(out.q, state_value(state_id, "q", out.q), w))
	if _has_value(state_id, "duck"):
		out.duck = minf(out.duck, lerpf(out.duck, state_value(state_id, "duck", out.duck), w))
	if _has_value(state_id, "wet"):
		out.wet = maxf(out.wet, lerpf(out.wet, state_value(state_id, "wet", out.wet), w))
	if _has_value(state_id, "dry"):
		out.dry = minf(out.dry, lerpf(out.dry, state_value(state_id, "dry", out.dry), w))

## 고도·각도·플레이어 상태 → 목표 DSP. 빠른 보간이 필요한 상태(쉘터·차징)면 true.
func _recompute_target(_raw_delta: float) -> bool:
	var out := {
		"hpf": state_value(&"base", "hpf", 20.0), "lpf": state_value(&"base", "lpf", 22000.0), "q": state_value(&"base", "q", 0.85),
		"duck": state_value(&"base", "duck", 0.0), "wet": state_value(&"base", "wet", 0.03), "dry": state_value(&"base", "dry", 1.0),
	}
	# 상층 외곽: 에르고스피어 → R_TARGET 고도 비례 pow(t, outer_exponent). 이 상태는 기본값을 대체한다(병합 아님).
	var span := maxf(1.0, gravity.r_target - gravity.r_ergo)
	var t := pow(clampf((player_r - gravity.r_ergo) / span, 0.0, 1.0), config.outer_exponent)
	if t > 0.0 and states.has(&"outer"):
		out.hpf = log_lerp(out.hpf, state_value(&"outer", "hpf", out.hpf), t)
		out.lpf = log_lerp(out.lpf, state_value(&"outer", "lpf", out.lpf), t)
		out.q = lerpf(out.q, state_value(&"outer", "q", out.q), t)
		out.duck = lerpf(out.duck, state_value(&"outer", "duck", out.duck), t)
		out.wet = lerpf(out.wet, state_value(&"outer", "wet", out.wet), t)
		out.dry = lerpf(out.dry, state_value(&"outer", "dry", out.dry), t)
	# 각도 구역 (경계에서 zone_blend_deg에 걸쳐 섞음)
	var deg := rad_to_deg(PolarMath.wrap_angle(player_theta))
	var blend := maxf(1.0, config.zone_blend_deg)
	_merge(out, &"l4", clampf((deg - 35.0) / blend, 0.0, 1.0))
	_merge(out, &"l5", clampf((-35.0 - deg) / blend, 0.0, 1.0))
	_merge(out, &"l3", clampf((absf(deg) - 98.0) / blend, 0.0, 1.0))
	# 플레이어 상태
	var fast := false
	if _player != null and is_instance_valid(_player):
		var in_shelter := false
		if _player.has_method(&"grounded_platform"):
			var p: Node = _player.grounded_platform()
			in_shelter = p != null and p.has_method(&"is_shelter") and p.is_shelter()
		var charging: bool = _player.get(&"charging") == true
		if in_shelter or charging:
			_merge(out, &"shelter", 1.0)
			fast = true
		if _player.has_method(&"fall_speed"):
			var px := WorldScale.px_per_unit if WorldScale.px_per_unit > 0.0 else gravity.world_px_per_unit
			var fall_ratio := float(_player.fall_speed()) / maxf(1.0, config.fall_reference_speed * px)
			var fw := clampf((fall_ratio - config.fall_ratio_start) / maxf(0.01, 1.0 - config.fall_ratio_start), 0.0, 1.0)
			_merge(out, &"fall", fw)
	# 중력총 홀드 빔: 감산 덕킹
	if beam_active:
		out.duck += config.beam_duck_db
	# 고중량 착지·강착 합성: 순간 덕킹
	if _impact_left > 0.0:
		out.duck += config.impact_duck_extreme_db if dsp_extreme else config.impact_duck_strong_db
		fast = true
	# 블랙홀 초근접 응축: dive_charge 비례 최우선(병합 규칙 없이 덮어 쓴다)
	var dive := 1.0 if skim_active else dive_charge
	if dive > 0.0 and states.has(&"dive"):
		out.lpf = log_lerp(out.lpf, state_value(&"dive", "lpf", out.lpf), dive)
		out.q = lerpf(out.q, state_value(&"dive", "q", out.q), dive)
		out.duck = lerpf(out.duck, state_value(&"dive", "duck", out.duck), dive)
		out.wet = lerpf(out.wet, state_value(&"dive", "wet", out.wet), dive)
		out.dry = lerpf(out.dry, state_value(&"dive", "dry", out.dry), dive)
	target = out
	return fast

## 현재 값을 목표 쪽으로 보간하고 버스 효과에 적용한다. raw_delta 기준.
func step_dsp(raw_delta: float, fast := false) -> void:
	var k := 1.0 - exp(-(config.fast_smooth_speed if fast else config.smooth_speed) * raw_delta)
	current.hpf = log_lerp(current.hpf, target.hpf, k)
	current.lpf = log_lerp(current.lpf, target.lpf, k)
	for key in ["q", "duck", "wet", "dry"]:
		current[key] = lerpf(current[key], target[key], k)
	_apply_dsp()

func _apply_dsp() -> void:
	var bgm := AudioServer.get_bus_index(BUS_BGM)
	if bgm < 0 or AudioServer.get_bus_effect_count(bgm) < Fx.size():
		return
	var resonance := clampf(current.q * config.q_to_resonance, config.resonance_min, config.resonance_max)
	var hpf := AudioServer.get_bus_effect(bgm, Fx.HPF) as AudioEffectFilter
	var lpf := AudioServer.get_bus_effect(bgm, Fx.LPF) as AudioEffectFilter
	var amp := AudioServer.get_bus_effect(bgm, Fx.AMP) as AudioEffectAmplify
	var reverb := AudioServer.get_bus_effect(bgm, Fx.REVERB) as AudioEffectReverb
	hpf.cutoff_hz = current.hpf
	hpf.resonance = resonance
	lpf.cutoff_hz = current.lpf
	lpf.resonance = resonance
	amp.volume_db = current.duck
	reverb.wet = current.wet
	reverb.dry = current.dry

## 디버그·테스트 요약
func describe() -> String:
	return "DSP %s%s  HPF %d  LPF %d  Q %.2f  duck %.1f dB  wet %d%%  WorldMix %.0f dB  BGM %s" % [
		"on" if dsp_enabled else "off", " 극한" if dsp_extreme else "", roundi(current.hpf), roundi(current.lpf), current.q,
		current.duck, roundi(current.wet * 100.0), world_mix_db, "재생" if is_bgm_playing() else ("없음" if not bgm_available else "정지")]
