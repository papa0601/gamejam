class_name PlayerPlaceholder
extends Node2D

## 플레이어 자리 표시. hl-physics-engineer가 실제 플레이어(물리 몸체)로 교체한다.
## 그림: astronaut_v1.2 팩(Njuk.Wedang / Godofnjuk, data/credits.csv). 원본 tina/assets/character_astronaut/,
##       Godot 사본 res://assets/imported/character_astronaut/ (같은 바이트, tests/data_asset_sync_test.gd).
## 상태 → 애니메이션(data/sprite_animations.csv): idle/move/charging/airborne/landing → ANIMS.
## 원점 = 발 기준점. 64×64 프레임의 (32,48) 픽셀 경계가 노드 원점에 오도록 Body.offset = (-32,-48), centered=false.
## 배율 1, Nearest. 스파게티화는 Body를 직접 늘리지 않는다(원칙 3). hl-spaghetti-shader의 SubViewport 버퍼를 거친다.

const FRAME_SIZE := Vector2i(64, 64)
const FEET_OFFSET := Vector2i(-32, -48)
const ANIMS := {
	&"idle": &"astronaut_idle",
	&"move": &"astronaut_move",
	&"charging": &"astronaut_charging",
	&"airborne": &"astronaut_airborne",
	&"landing": &"astronaut_landing",
}

@onready var body: AnimatedSprite2D = $Body

var r := 0.0
var theta := 0.0
var visual_state := &"idle"

func _ready() -> void:
	_build_visual()

func _build_visual() -> void:
	var data: GameDataSet = GameData.data
	if data == null or not data.sprite_animations.has(ANIMS[&"idle"]):
		return # 그림 데이터가 없으면 _draw의 임시 사각형
	var ids: Array[StringName] = []
	for state in ANIMS:
		ids.append(ANIMS[state])
	body.sprite_frames = SpriteSheetLibrary.build_sprite_frames(data, ids)
	var sheet: Dictionary = data.sprite_sheets[StringName(data.sprite_animations[ANIMS[&"idle"]].sheet_id)]
	body.centered = false
	body.offset = Vector2(SpriteSheetLibrary.origin_offset(sheet))
	body.scale = Vector2.ONE
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.animation_finished.connect(_on_body_animation_finished)
	set_visual_state(&"idle", true)

## 표시 상태 전환. state = idle/move/charging/airborne/landing. facing: 1 오른쪽, -1 왼쪽, 0 유지.
## 같은 상태를 다시 부르면 처음부터 다시 틀지 않는다(restart=true면 다시).
func set_visual_state(state: StringName, restart := false, facing := 0) -> void:
	if not ANIMS.has(state):
		push_error("PlayerPlaceholder: 알 수 없는 표시 상태 %s" % state)
		return
	if facing != 0:
		body.flip_h = facing < 0
	if body.sprite_frames == null or (state == visual_state and body.is_playing() and not restart):
		visual_state = state
		return
	visual_state = state
	body.play(ANIMS[state])

## 착지 애니가 끝나면 대기로 돌아간다. 차징·체공은 마지막 프레임에서 멈춘 채 다음 상태를 기다린다.
func _on_body_animation_finished() -> void:
	if visual_state == &"landing":
		set_visual_state(&"idle", true)

## 디버그·초기 배치용. 실제 물리 플레이어도 같은 이름의 메서드를 제공해야 디버그 씬이 동작한다.
func place_at_polar(new_r: float, new_theta: float) -> void:
	r = new_r
	theta = new_theta
	position = PolarMath.to_world(r, theta)
	rotation = theta
	EventBus.altitude_changed.emit(r, theta)
	queue_redraw()

func _draw() -> void:
	if body != null and body.sprite_frames != null:
		return
	# 그림 데이터가 없을 때만: 64×64 프레임 경계(어둡게)와 임시 몸통(12×24). 정수 사각형만 쓴다.
	var frame := Rect2(Vector2(FEET_OFFSET), Vector2(FRAME_SIZE))
	draw_rect(frame, Color(0.4, 0.45, 0.6, 0.35), false, 1.0)
	draw_rect(Rect2(-6, -24, 12, 24), Color("#e2e8f0"))
	draw_rect(Rect2(-4, -21, 8, 5), Color("#22d3ee"))
