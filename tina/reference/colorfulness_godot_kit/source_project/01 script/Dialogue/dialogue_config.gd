class_name DialogueConfig
extends Resource

@export_file("*.csv") var csv_path: String
@export var speakers: Array[DialogueSpeaker] = []
@export var events: Array[DialogueEventBinding] = []
@export var lumi_auto_dialogues: Array[LumiAutoDialogueBinding] = []
@export var lumi_auto_interval_range_seconds := Vector2(48.0, 72.0)
@export var max_width := 480
@export var padding := 16
@export var font_size := 24
@export var characters_per_second := 30.0
@export var minimum_read_seconds := 1.5
@export var read_seconds_per_character := 0.06
@export var queue_limit := 8
## 왼쪽·위·오른쪽·아래 여백으로 상단 재화와 하단 모듈 영역을 보존합니다.
@export var screen_margins := Vector4i(16, 128, 16, 176)
@export var panel_style: StyleBox
