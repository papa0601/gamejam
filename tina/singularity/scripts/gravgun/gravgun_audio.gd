class_name GravgunAudio
extends AudioStreamPlayer

## 중력총 효과음 2가지(밀기·당기기)를 단일 루프 신스 하나로 코드 합성한다 (GDD §9-6). 담당: hl-gravgun-designer.
## 이 밖의 소리는 만들지 않는다. 출력 버스 "Gravgun"(AudioManager 소유, 없으면 Master).
## BGM 덕킹은 AudioManager가 EventBus.beam_started/beam_ended로 처리한다. 여기서는 부르지 않는다.
##
## 음색: 톱니파 + 한 옥타브 아래 사인(서브) → 2극 상태변수 로우패스. 홀드 빔의 지속 험(Hum).
##   밀기(LMB): 피치 PUSH_PITCH(1.15~1.25x), 컷오프 상향 / 당기기(RMB): 피치 PULL_PITCH(0.80~0.90x), 컷오프 하향.
##   공중 에너지 잔량 < WARN_RATIO: LFO 떨림(진폭 트레몰로 + 피치 비브라토).
## 시간: 신스 상태는 _process의 raw delta로만 움직인다(§9-3: 오디오는 sim_delta를 쓰지 않는다).
## 상태: IDLE(정지) → ATTACK/HOLD(재생) → RELEASE(감쇠) → IDLE(stop()). 테스트는 update_voice()·render()를 직접 부른다.

enum State { IDLE, PLAYING, RELEASING }
enum Voice { NONE, PUSH, PULL }

const BUS := &"Gravgun"
const MIX_RATE := 22050.0
const BUFFER_SECONDS := 0.08

const BASE_HZ := 92.0 ## 기준 피치(1.0x)
const PUSH_PITCH := 1.20
const PULL_PITCH := 0.85
const BASE_CUTOFF := 900.0
const PUSH_CUTOFF := 2400.0 ## 컷오프 상향
const PULL_CUTOFF := 520.0 ## 컷오프 하향
const RESONANCE := 0.35 ## 0~1
const SUB_MIX := 0.45
const AIR_CUTOFF_FLOOR := 0.6 ## 공중 빔: 잔량 0에서 컷오프 × 0.6 (잔량에 따라 어두워짐)
const GLIDE_SECONDS := 0.05 ## 피치·컷오프 미끄러짐
const ATTACK_SECONDS := 0.03
const RELEASE_SECONDS := 0.12
const WARN_RATIO := GravgunGaugeSpec.WARN_RATIO
const WARN_LFO_HZ := 9.0
const WARN_TREMOLO := 0.55 ## 진폭 깊이
const WARN_VIBRATO := 0.03 ## ±3% 피치
const OUTPUT_GAIN := 0.32
const VOLUME_DB := -1.0 ## 2026-12-19 오너 피드백: BGM 대비 너무 작아 -8 → -1

var gun: Node ## GravityGun. 없으면 update_voice()로 직접 구동(테스트)
var state := State.IDLE
var voice := Voice.NONE
var warn := false
var envelope := 0.0 ## 0~1
var pitch_scale_now := 1.0
var cutoff_now := BASE_CUTOFF
var target_pitch := 1.0
var target_cutoff := BASE_CUTOFF

var _phase := 0.0
var _sub_phase := 0.0
var _lfo_phase := 0.0
var _lp := 0.0
var _bp := 0.0
var _playback: AudioStreamGeneratorPlayback

func _init() -> void:
	name = "GravgunAudio"
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = MIX_RATE
	gen.buffer_length = BUFFER_SECONDS
	stream = gen
	volume_db = VOLUME_DB

func _ready() -> void:
	bus = BUS if AudioServer.get_bus_index(BUS) >= 0 else &"Master"

## GravityGun 상태 → 목소리. mode: GravityGun.Mode(0 없음, 1 척력, 2 인력)
func update_from_gun() -> void:
	if not is_instance_valid(gun):
		return
	var v := Voice.NONE
	if gun.is_beaming():
		v = Voice.PUSH if gun.mode == gun.Mode.REPEL else Voice.PULL
	var ratio: float = clampf(gun.energy / maxf(gun.settings.energy_max, 0.001), 0.0, 1.0)
	set_target(v, not gun.is_player_grounded(), ratio)

## 목표 목소리를 정한다. 시작·정지 전환은 여기서 일어난다.
func set_target(v: Voice, airborne: bool, ratio: float) -> void:
	warn = v != Voice.NONE and airborne and ratio < WARN_RATIO
	if v != Voice.NONE:
		var dim := lerpf(AIR_CUTOFF_FLOOR, 1.0, ratio) if airborne else 1.0
		target_pitch = PUSH_PITCH if v == Voice.PUSH else PULL_PITCH
		target_cutoff = (PUSH_CUTOFF if v == Voice.PUSH else PULL_CUTOFF) * dim
		if state != State.PLAYING:
			if state == State.IDLE:
				# 새로 시작: 목표 값에서 바로 시작(첫 음이 미끄러지지 않게)
				pitch_scale_now = target_pitch
				cutoff_now = target_cutoff
				_lp = 0.0
				_bp = 0.0
			state = State.PLAYING
			_start_stream()
		voice = v
	elif state == State.PLAYING:
		state = State.RELEASING

## raw delta만큼 엔벨로프·글라이드를 진행한다. 반환: 지금 상태.
func advance(raw_dt: float) -> State:
	var k := 1.0 - exp(-raw_dt / GLIDE_SECONDS) if GLIDE_SECONDS > 0.0 else 1.0
	pitch_scale_now = lerpf(pitch_scale_now, target_pitch, k)
	cutoff_now = exp(lerpf(log(cutoff_now), log(target_cutoff), k))
	match state:
		State.PLAYING:
			envelope = minf(1.0, envelope + raw_dt / ATTACK_SECONDS)
		State.RELEASING:
			envelope = maxf(0.0, envelope - raw_dt / RELEASE_SECONDS)
			if envelope <= 0.0:
				state = State.IDLE
				voice = Voice.NONE
				warn = false
				if playing:
					stop()
				_playback = null
	return state

## 한 번에 update + advance (테스트용 편의)
func update_voice(v: Voice, airborne: bool, ratio: float, raw_dt: float) -> State:
	set_target(v, airborne, ratio)
	return advance(raw_dt)

func _process(delta: float) -> void:
	if gun != null:
		update_from_gun()
	advance(delta)
	if state != State.IDLE:
		_fill_buffer()

func _start_stream() -> void:
	if not is_inside_tree():
		return
	if not playing:
		play()
	_playback = get_stream_playback() as AudioStreamGeneratorPlayback

func _fill_buffer() -> void:
	if _playback == null:
		return
	var frames := _playback.get_frames_available()
	if frames > 0:
		_playback.push_buffer(render(frames))

## 샘플 frames개를 만든다(스테레오 동일). 엔벨로프는 블록 동안 고정(advance가 블록 단위로 움직임).
func render(frames: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(frames)
	var hz := BASE_HZ * pitch_scale_now
	var f := clampf(2.0 * sin(PI * minf(cutoff_now, MIX_RATE * 0.2) / MIX_RATE), 0.0, 1.0)
	var q := 1.0 - RESONANCE
	for i in frames:
		var amp := envelope * OUTPUT_GAIN
		var vib := 1.0
		if warn:
			var lfo := sin(_lfo_phase * TAU)
			amp *= 1.0 - WARN_TREMOLO * (0.5 + 0.5 * lfo)
			vib = 1.0 + WARN_VIBRATO * lfo
			_lfo_phase = fposmod(_lfo_phase + WARN_LFO_HZ / MIX_RATE, 1.0)
		var step := hz * vib / MIX_RATE
		_phase = fposmod(_phase + step, 1.0)
		_sub_phase = fposmod(_sub_phase + step * 0.5, 1.0)
		var x := (2.0 * _phase - 1.0) + SUB_MIX * sin(_sub_phase * TAU)
		# Chamberlin 상태변수 필터(로우패스)
		_lp += f * _bp
		var hp := x - _lp - q * _bp
		_bp += f * hp
		var s := clampf(_lp * amp, -1.0, 1.0)
		out[i] = Vector2(s, s)
	return out
