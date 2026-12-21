extends Node

## [singularity3] 오토로드 AudioSettings — 사용자 볼륨(마스터·BGM·SFX)의 단일 창구.
##
## 왜 따로 두나: 이전에는 AudioManager가 연출용 DSP 버스(BGM·Gravgun·Sfx)에 사용자 볼륨을 직접 걸었고,
## papa 합성음(SoundSynth)·앰비언스는 Master로 바로 나가서 SFX/BGM 슬라이더가 닿지 않았다.
## 이제 "사용자 볼륨 단(카테고리 버스)"과 "연출 단(DSP·덕킹·암전)"을 나눈다. 연출 버스는 자기 카테고리로 보내기만 한다.
##
## 버스 구조 (Master 리미터·DSP 효과는 AudioManager가 만든다):
##   Master                 ← 사용자 master_volume
##   ├ Music                ← 사용자 music_volume
##   │  ├ WorldMix ← BGM    (AudioManager: 필터·덕킹·펜로즈 암전)
##   │  └ Ambience          (AmbienceAudio 드론)
##   └ Effects              ← 사용자 sfx_volume
##      ├ Sfx               (AudioManager 효과음 WAV)
##      ├ Gravgun           (중력총 합성음)
##      └ (SoundSynth 합성음·앰비언스 심장 소리는 Effects로 바로)
##
## 저장: SaveService.options (master_volume / music_volume / sfx_volume, 0..1 선형). 변경 즉시 버스에 반영하고 저장한다.
## 사용: AudioSettings.set_volume(AudioSettings.MASTER, 0.7) / AudioSettings.get_volume(AudioSettings.MUSIC)

signal volume_changed(category: StringName, value: float)

const MASTER := &"Master"
const MUSIC := &"Music"
const EFFECTS := &"Effects"

## 카테고리 → 저장 키
const OPTION_KEYS := {
	&"Master": "master_volume",
	&"Music": "music_volume",
	&"Effects": "sfx_volume",
}
## 연출·재생 버스 → 보낼 카테고리
const ROUTES := {
	&"WorldMix": &"Music",
	&"Ambience": &"Music",
	&"Sfx": &"Effects",
	&"Gravgun": &"Effects",
}
const SILENT_DB := -80.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	SaveService.progress_changed.connect(apply_all)


## 카테고리 버스를 만들고, 이미 있는 연출 버스를 카테고리로 잇는다. 몇 번 불러도 같다.
func ensure_buses() -> void:
	_ensure_bus(MUSIC, MASTER)
	_ensure_bus(EFFECTS, MASTER)
	route_existing()
	apply_all()


## 연출 버스가 나중에 생겼으면(AudioManager.ensure_buses) 다시 불러 카테고리로 잇는다.
func route_existing() -> void:
	for bus_name in ROUTES:
		var index := AudioServer.get_bus_index(bus_name)
		if index >= 0:
			AudioServer.set_bus_send(index, ROUTES[bus_name])


func get_volume(category: StringName) -> float:
	var key: String = OPTION_KEYS[category]
	var value: Variant = SaveService.options.get(key)
	if value is float or value is int:
		return clampf(float(value), 0.0, 1.0)
	return float(SaveService.DEFAULT_OPTIONS[key])


func set_volume(category: StringName, value: float) -> void:
	value = clampf(value, 0.0, 1.0)
	if is_equal_approx(get_volume(category), value):
		_apply(category)
		return
	SaveService.set_option(OPTION_KEYS[category], value) # progress_changed → apply_all
	volume_changed.emit(category, value)


func apply_all() -> void:
	for category in OPTION_KEYS:
		_apply(category)


func _apply(category: StringName) -> void:
	var index := AudioServer.get_bus_index(category)
	if index < 0:
		return
	var gain := get_volume(category)
	AudioServer.set_bus_mute(index, gain <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(gain) if gain > 0.0 else SILENT_DB)


func _ensure_bus(bus_name: StringName, send: StringName) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		# 카테고리 버스는 자식 버스보다 앞(Master 바로 뒤)에 둔다. Godot은 앞 버스로만 보낼 수 있다.
		AudioServer.add_bus(1)
		index = 1
		AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, send)
	return index
