extends Node

## 오토로드 GameData. 시작할 때 res://data를 한 번 읽고 검사한다. 정적 데이터의 단일 입구다.
## 사용: GameData.data.gravity.r_event_horizon, GameData.data.recoil_shares(&"light")
## 검사 오류가 있으면 push_error로 모두 출력하고 data_errors에 남긴다(게임은 계속 돈다. 디버그 씬이 화면에 보여 준다).

signal data_reloaded(data: GameDataSet)

const DATA_DIR := "res://data"

var data: GameDataSet

func _ready() -> void:
	reload()

func reload() -> void:
	data = GameDataLoader.load_from(DATA_DIR)
	for error in data.errors:
		push_error("GameData: %s" % error)
	data_reloaded.emit(data)

func get_errors() -> PackedStringArray:
	return data.errors if data != null else PackedStringArray(["GameData가 아직 로드되지 않았습니다"])
