class_name AudioConfig
extends Resource

## 오디오 버스·BGM·DSP 상수 (GDD §9-6). 스키마·값 = godot-architect. 구역·상태별 필터 표는 data/audio_dsp_states.csv.
## 사운드는 BGM 1곡, 중력총 합성음 2가지, 효과음 WAV(AudioManager.SFX_FILES)다.
## 시간 값은 모두 실시간(raw_delta) 초. 반경은 GDD 월드 단위.

@export_group("BGM 파일")
## 프로젝트 안 BGM 경로. 원본은 tina/assets/incoming/2026-12-19/. 없으면 경고만 하고 무음으로 계속한다.
@export var bgm_path := "res://assets/audio/bgm_keyframe_audio_think.mp3"
@export var bgm_crossfade_seconds := 1.8 ## 끝나기 이만큼 전에 두 번째 플레이어로 크로스페이드(심리스 루프)

@export_group("효과음 파일")
## 효과음 WAV 폴더(원본 2026-12-19 Downloads, 이름은 용도별로 정리). 파일이 없으면 그 소리만 무음.
@export var sfx_dir := "res://assets/audio/"
@export var sfx_volume_db := -3.0 ## Sfx 버스로 가는 효과음 플레이어 기본 볼륨
@export var dive_riser_volume_db := -6.0

@export_group("버스 레벨")
@export var master_ceiling_db := -0.5 ## Master 리미터 천장
@export var gravgun_hpf_hz := 500.0 ## 중력총 HUD 대역 버스
@export var gravgun_lpf_hz := 3000.0

@export_group("BGM DSP")
@export var smooth_speed := 4.0 ## 로그 보간 속도 k = 1 - exp(-speed · raw_delta)
@export var fast_smooth_speed := 14.0 ## 쉘터·차징 같은 빠른 상태
@export var reverb_room := 0.82
@export var reverb_damping := 0.45
@export var q_to_resonance := 0.45 ## 표의 Q → Godot 필터 resonance (24dB/oct는 같은 biquad 4단이라 Q를 낮춰 건다)
@export var resonance_min := 0.3
@export var resonance_max := 1.1
@export var zone_blend_deg := 15.0 ## 각도 구역 경계에서 이만큼에 걸쳐 섞는다
@export var outer_exponent := 1.15 ## 상층 외곽 고도 비례 pow(t, 이 값)
@export var fall_ratio_start := 0.25 ## 고속 추락 상태 시작
@export var fall_reference_speed := 900.0 ## 이 낙하 속도(GDD 단위/초)에서 fall_ratio = 1

@export_group("덕킹")
@export var beam_duck_db := -3.2 ## 중력총 홀드 빔 중(EventBus.beam_started/beam_ended)
@export var impact_duck_strong_db := -7.5 ## 고중량 착지·강착 합성 순간 덕킹
@export var impact_duck_extreme_db := -9.5
@export var impact_duck_seconds := 0.18

@export_group("펜로즈 암전 (WorldMix)")
@export var blackout_db := -80.0
@export var blackout_attack := 0.01
@export var blackout_extra_hold := 0.06 ## 히트스톱 시간 + 이 값만큼 유지
@export var blackout_recover := 0.42
@export var blackout_recover_short := 0.24 ## 짧은 히트스톱(외부 밀기)
@export var blackout_short_threshold := 0.1 ## 히트스톱이 이보다 짧으면 짧은 복귀

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if bgm_crossfade_seconds <= 0.0 or smooth_speed <= 0.0 or fast_smooth_speed <= 0.0:
		errors.append("audio_config: 크로스페이드·보간 속도 > 0")
	if gravgun_hpf_hz <= 0.0 or gravgun_lpf_hz <= gravgun_hpf_hz:
		errors.append("audio_config: 중력총 대역 0 < HPF < LPF")
	if resonance_min <= 0.0 or resonance_min > resonance_max:
		errors.append("audio_config: 0 < resonance_min ≤ resonance_max")
	if blackout_attack < 0.0 or blackout_recover <= 0.0 or blackout_recover_short <= 0.0:
		errors.append("audio_config: 암전 시간 범위 오류")
	if fall_reference_speed <= 0.0 or fall_ratio_start < 0.0 or fall_ratio_start >= 1.0:
		errors.append("audio_config: fall_ratio 범위 오류")
	return errors
