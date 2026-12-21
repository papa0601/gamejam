class_name SoundSynth
extends Node

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 20

var muted: bool = false
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _cache: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	for _i in range(POOL_SIZE):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.bus = &"Effects"  # [singularity3] SFX 볼륨(AudioSettings 카테고리)을 따른다
		add_child(p)
		_players.append(p)


func _play_stream(stream: AudioStreamWAV) -> void:
	if muted or stream == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = stream
	p.play()


func _samples_to_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var n: int = samples.size()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var s: int = clampi(int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, s)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	return wav


func _add_tone(buf: PackedFloat32Array, wave_type: String, start_sec: float, length: float, from_hz: float, to_hz: float, volume: float) -> void:
	var start_i: int = int(round(start_sec * SAMPLE_RATE))
	var count: int = maxi(1, int(ceil(length * SAMPLE_RATE)))
	if start_i + count > buf.size():
		buf.resize(start_i + count)
	var ramp_len: float = maxf(0.0001, length * 0.7)
	var freq_ratio: float = maxf(0.0001, to_hz) / maxf(0.0001, from_hz)
	var gain_ratio: float = 0.0001 / maxf(0.0001, volume)
	var phase: float = 0.0
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var inv_len: float = 1.0 / maxf(0.0001, length)
	var inv_ramp: float = 1.0 / ramp_len
	for i in range(count):
		var t: float = float(i) * inv_sr
		var f_t: float = minf(1.0, t * inv_ramp)
		var freq: float = from_hz * pow(freq_ratio, f_t)
		var gain: float = volume * pow(gain_ratio, t * inv_len)
		var sample: float = 0.0
		match wave_type:
			"sine":
				sample = sin(phase * TAU)
			"triangle":
				var f: float = fposmod(phase, 1.0)
				sample = 4.0 * absf(f - 0.5) - 1.0
			"square":
				sample = 1.0 if fposmod(phase, 1.0) < 0.5 else -1.0
			"sawtooth":
				sample = 2.0 * fposmod(phase, 1.0) - 1.0
		buf[start_i + i] += sample * gain
		phase += freq * inv_sr


func _add_wind(buf: PackedFloat32Array, start_sec: float, length: float, from_hz: float, to_hz: float, volume: float) -> void:
	var start_i: int = int(round(start_sec * SAMPLE_RATE))
	var count: int = maxi(1, int(ceil(length * SAMPLE_RATE)))
	if start_i + count > buf.size():
		buf.resize(start_i + count)
	var freq_ratio: float = maxf(0.0001, to_hz) / maxf(0.0001, from_hz)
	var gain_ratio: float = 0.0001 / maxf(0.0001, volume)
	var inv_sr: float = 1.0 / float(SAMPLE_RATE)
	var inv_len: float = 1.0 / maxf(0.0001, length)
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	for i in range(count):
		var t: float = float(i) * inv_sr
		var u: float = t * inv_len
		var freq: float = clampf(from_hz * pow(freq_ratio, u), 20.0, float(SAMPLE_RATE) * 0.45)
		var w0: float = TAU * freq * inv_sr
		var alpha_q: float = sin(w0) * 0.5 # Q = 1.0
		var b0: float = alpha_q
		var b2: float = -alpha_q
		var a0: float = 1.0 + alpha_q
		var a1: float = -2.0 * cos(w0)
		var a2: float = 1.0 - alpha_q
		var x0: float = _rng.randf_range(-1.0, 1.0)
		var y0: float = (b0 * x0 + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = x0
		y2 = y1
		y1 = y0
		var gain: float = volume * pow(gain_ratio, u)
		buf[start_i + i] += y0 * gain


func _get_cached(key: String, builder: Callable) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 160:
		_cache.clear()
	var wav: AudioStreamWAV = builder.call()
	_cache[key] = wav
	return wav


func play_tone(wave_type: String, length: float, from_hz: float, to_hz: float, volume: float) -> void:
	if muted:
		return
	var k: String = "t:%s:%d:%d:%d:%d" % [
		wave_type,
		int(round(length * 100.0)),
		int(round(from_hz * 0.5)),
		int(round(to_hz * 0.5)),
		int(round(volume * 200.0)),
	]
	var wav: AudioStreamWAV = _get_cached(k, func() -> AudioStreamWAV:
		var buf: PackedFloat32Array = PackedFloat32Array()
		_add_tone(buf, wave_type, 0.0, length, from_hz, to_hz, volume)
		return _samples_to_wav(buf)
	)
	_play_stream(wav)


func play_pop(power: float) -> void:
	if muted:
		return
	var q: int = int(round(clampf(power, 0.0, 1.0) * 20.0))
	var qp: float = float(q) / 20.0
	var wav: AudioStreamWAV = _get_cached("pop:%d" % q, func() -> AudioStreamWAV:
		var buf: PackedFloat32Array = PackedFloat32Array()
		var vol: float = 0.12 + 0.2 * qp
		_add_tone(buf, "sine", 0.0, 0.28 + 0.2 * qp, 150.0, 42.0, vol * 1.3)
		_add_tone(buf, "triangle", 0.0, 0.22 + 0.22 * qp, 190.0, 520.0 + 520.0 * qp, vol * 0.8)
		_add_wind(buf, 0.0, 0.25 + 0.45 * qp, 400.0, 1200.0 + 2400.0 * qp, vol * 0.5)
		if qp > 0.5:
			_add_tone(buf, "sine", 0.0, 0.9, 62.0, 30.0, vol * 1.2)
		return _samples_to_wav(buf)
	)
	_play_stream(wav)


func play_hit() -> void:
	play_tone("square", 0.05, 220.0, 70.0, 0.08)


func play_jump() -> void:
	play_tone("triangle", 0.12, 210.0, 400.0, 0.05)


func play_land(force: float) -> void:
	if muted:
		return
	var q: int = int(round(clampf(force, 0.0, 1.0) * 10.0))
	var qf: float = float(q) / 10.0
	var wav: AudioStreamWAV = _get_cached("land:%d" % q, func() -> AudioStreamWAV:
		var buf: PackedFloat32Array = PackedFloat32Array()
		_add_tone(buf, "sine", 0.0, 0.14, 120.0, 46.0, 0.07 + 0.14 * qf)
		_add_wind(buf, 0.0, 0.09, 900.0, 300.0, 0.03 + 0.06 * qf)
		return _samples_to_wav(buf)
	)
	_play_stream(wav)


func play_swallow() -> void:
	if muted:
		return
	var wav: AudioStreamWAV = _get_cached("swallow", func() -> AudioStreamWAV:
		var buf: PackedFloat32Array = PackedFloat32Array()
		_add_tone(buf, "sawtooth", 0.0, 0.5, 240.0, 28.0, 0.1)
		_add_wind(buf, 0.0, 0.5, 1600.0, 120.0, 0.16)
		return _samples_to_wav(buf)
	)
	_play_stream(wav)


func play_start() -> void:
	if muted:
		return
	var wav: AudioStreamWAV = _get_cached("start", func() -> AudioStreamWAV:
		var buf: PackedFloat32Array = PackedFloat32Array()
		var pitches: Array[float] = [110.0, 164.8, 220.0]
		for i in range(pitches.size()):
			_add_tone(buf, "triangle", float(i) * 0.12, 2.2, pitches[i], pitches[i], 0.06)
		return _samples_to_wav(buf)
	)
	_play_stream(wav)


func play_alarm(length: float) -> void:
	if muted:
		return
	var q: int = int(round(length * 10.0))
	var wav: AudioStreamWAV = _get_cached("alarm:%d" % q, func() -> AudioStreamWAV:
		var buf: PackedFloat32Array = PackedFloat32Array()
		var each: float = length / 3.0
		for i in range(3):
			_add_tone(buf, "sawtooth", float(i) * each, each * 0.9, 220.0, 440.0, 0.09)
		return _samples_to_wav(buf)
	)
	_play_stream(wav)


func play_escape() -> void:
	if muted:
		return
	var wav: AudioStreamWAV = _get_cached("escape", func() -> AudioStreamWAV:
		var buf: PackedFloat32Array = PackedFloat32Array()
		var pitches: Array[float] = [196.0, 293.7, 392.0, 493.9, 587.3]
		for i in range(pitches.size()):
			_add_tone(buf, "triangle", float(i) * 0.16, 2.8, pitches[i], pitches[i], 0.07)
		return _samples_to_wav(buf)
	)
	_play_stream(wav)
