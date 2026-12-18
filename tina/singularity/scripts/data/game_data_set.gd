class_name GameDataSet
extends RefCounted

## 한 번 읽어 들인 정적 데이터 묶음. 런타임 상태는 담지 않는다(DEV_RULES §3).
## 읽기: GameDataLoader.load_from("res://data"). 게임 중에는 GameData 오토로드의 .data로 접근한다.

var gravity: GravityConfig
var jump: JumpConfig
var beam: BeamSettings
var penrose: PenroseTuning
var camera: CameraConfig
var ecology: EcologyConfig ## 발판 생태계 스폰 상수(ecology_config.tres)
var platform_types: Dictionary = {} ## StringName → PlatformTypeDef
var mass_classes: Dictionary = {} ## StringName → Dictionary(행). 숫자는 float로 바뀐 상태
var endings: Array[Dictionary] = [] ## lagrange 순서는 CSV 순서
var logs: Array[Dictionary] = [] ## sequence 오름차순
var sprite_sheets: Dictionary = {} ## StringName → Dictionary(행)
var sprite_animations: Dictionary = {} ## StringName → Dictionary(행)
var credits: Array[Dictionary] = [] ## credits.csv 행(CSV 순서). 크레딧 화면·README용
var errors := PackedStringArray()

func is_valid() -> bool:
	return errors.is_empty()

func get_ending(ending_id: StringName) -> Dictionary:
	for row in endings:
		if StringName(row.ending_id) == ending_id:
			return row
	return {}

func get_ending_by_lagrange(lagrange_id: String) -> Dictionary:
	for row in endings:
		if row.lagrange_id == lagrange_id:
			return row
	return {}

func get_log(log_id: StringName) -> Dictionary:
	for row in logs:
		if StringName(row.log_id) == log_id:
			return row
	return {}

## 공중 반동 비율 (발판 몫, 플레이어 몫) 0~1. 쉘터·앵커는 heavy.
func recoil_shares(mass_class: StringName) -> Vector2:
	var row: Dictionary = mass_classes.get(mass_class, {})
	if row.is_empty():
		return Vector2(0.5, 0.5)
	return Vector2(row.platform_reaction, row.player_reaction) / 100.0
