class_name AmbienceAudio
extends Node

const HEAR_RANGE: float = 700.0
const DRONE_VOLUME: float = 0.085
const FOLLOW: float = 0.15
const BEAT_FAR: float = 0.95
const BEAT_NEAR: float = 0.42
const SAMPLE_RATE: int = 22050

var sound_ref: SoundSynth
var _drone_player: AudioStreamPlayer
var _thump_player: AudioStreamPlayer
var _thump_wav: AudioStreamWAV
var _bus_idx: int = -1
var _lowpass: AudioEffectLowPassFilter
var _started: bool = false
var _gain: float = 0.0
var _cutoff: float = 120.0
var _now: float = 0.0
var _next_beat: float = 0.0


func _ready() -> void:
	_bus_idx = AudioServer.get_bus_index(&"Ambience")
	if _bus_idx >= 0 and AudioServer.get_bus_effect_count(_bus_idx) > 0:
		var fx: AudioEffect = AudioServer.get_bus_effect(_bus_idx, 0)
		if fx is AudioEffectLowPassFilter:
			_lowpass = fx

	_drone_player = AudioStreamPlayer.new()
	_drone_player.bus = &"Ambience" if _bus_idx >= 0 else &"Music"  # [singularity3] 드론 = 배경음 카테고리
	_drone_player.stream = _build_drone_wav()
	add_child(_drone_player)

	_thump_player = AudioStreamPlayer.new()
	_thump_player.bus = &"Effects"  # [singularity3] 심장 소리 = 효과음
	_thump_wav = _build_heartbeat_wav()
	add_child(_thump_player)


func _build_drone_wav() -> AudioStreamWAV:
	# 10 seconds -> exact integer cycles for 41Hz (410), 55.3Hz (553), 82.1Hz (821) => seamless loop!
	var n: int = SAMPLE_RATE * 10
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(n * 2)
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	for i in range(n):
		var t: float = float(i) * inv_sr
		var s1: float = sin(t * 41.0 * TAU)
		var f2: float = fposmod(t * 55.3, 1.0)
		var s2: float = 4.0 * absf(f2 - 0.5) - 1.0
		var s3: float = 2.0 * fposmod(t * 82.1, 1.0) - 1.0
		var mix_v: float = clampf((s1 + s2 + s3) * 0.33, -1.0, 1.0)
		bytes.encode_s16(i * 2, clampi(int(round(mix_v * 32767.0)), -32768, 32767))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = n
	wav.data = bytes
	return wav


func _build_heartbeat_wav() -> AudioStreamWAV:
	var n: int = int(ceil(0.4 * SAMPLE_RATE))
	var buf: PackedFloat32Array = PackedFloat32Array()
	buf.resize(n)
	_add_thump(buf, 0.0, 0.22)
	_add_thump(buf, 0.14, 0.13)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		bytes.encode_s16(i * 2, clampi(int(round(clampf(buf[i], -1.0, 1.0) * 32767.0)), -32768, 32767))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _add_thump(buf: PackedFloat32Array, delay: float, volume: float) -> void:
	var start_i: int = int(round(delay * SAMPLE_RATE))
	var count: int = int(ceil(0.2 * SAMPLE_RATE))
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var phase: float = 0.0
	var freq_ratio: float = 36.0 / 78.0
	var gain_ratio: float = 0.0001 / volume
	for i in range(count):
		var idx: int = start_i + i
		if idx >= buf.size():
			break
		var t: float = float(i) * inv_sr
		var freq: float = 78.0 * pow(freq_ratio, minf(1.0, t / 0.12))
		var gain: float = volume * pow(gain_ratio, minf(1.0, t / 0.18))
		buf[idx] += sin(phase * TAU) * gain
		phase += freq * inv_sr


func unlock() -> void:
	if not _started:
		_started = true
		_drone_player.play()


func draw_audio(dt: float, gap: float, chasing: bool, quiet: bool) -> void:
	if not _started:
		return
	_now += dt
	var near: float = clampf(1.0 - gap / HEAR_RANGE, 0.0, 1.0)
	var is_muted: bool = sound_ref != null and sound_ref.muted
	var target_loud: float = 0.0 if (quiet or is_muted) else DRONE_VOLUME * (0.25 + 0.75 * near * near)
	var target_cutoff: float = 90.0 + 420.0 * near * near * near
	var blend: float = 1.0 - exp(-dt / FOLLOW)
	_gain += (target_loud - _gain) * blend
	_cutoff += (target_cutoff - _cutoff) * blend
	if _bus_idx >= 0:
		AudioServer.set_bus_volume_db(_bus_idx, linear_to_db(maxf(0.0001, _gain * 3.0)))
	if _lowpass != null:
		_lowpass.cutoff_hz = _cutoff

	if not chasing or target_loud == 0.0 or _now < _next_beat:
		return
	_next_beat = _now + BEAT_FAR + (BEAT_NEAR - BEAT_FAR) * near
	_thump_player.stream = _thump_wav
	_thump_player.play()
