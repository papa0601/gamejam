class_name TutorialItem
extends Node2D

## 튜토리얼 중력총 아이템 표시(월드 레이어, %Pickups 아래). 원본: papa0601 GunMoment._draw_item.
## papa의 아이템 그림 대신 정수 논리 px 사각형으로 그린다(Nearest, Scale 없음 → 원칙 3).
## 위치·끌림 정도는 TutorialFlow가 매 프레임 넣는다. 시간은 실시간(raw) 초.

const COLOR := Color("#34e9ed")
const CORE := Color("#f3dcc8")
const INK := Color("#0e1f3e")

var pulled := 0.0 ## 0~1, 자석 끌림
var clock := 0.0

func _process(delta: float) -> void:
	clock += delta
	queue_redraw()

func _draw() -> void:
	var bob := roundi(2.0 * sin(clock * 2.2) * (1.0 - pulled))
	var shiver := roundi(1.5 * pulled * sin(clock * 95.0))
	var o := Vector2i(shiver, bob)
	# 맥동하는 테두리 고리(정수 점)
	var ring := 7 + roundi(2.0 * sin(clock * 3.0)) + roundi(3.0 * pulled)
	var steps := ring * 6
	var alpha := 0.45 + 0.4 * pulled
	for i in steps:
		var a := TAU * float(i) / float(steps)
		draw_rect(Rect2i(o + Vector2i(roundi(cos(a) * ring), roundi(sin(a) * ring)), Vector2i.ONE), Color(COLOR, alpha))
	# 마름모 코어 5×5 + 외곽 1px
	for y in range(-3, 4):
		var w := 3 - absi(y)
		draw_rect(Rect2i(o + Vector2i(-w - 1, y), Vector2i(2 * w + 3, 1)), INK)
	for y in range(-2, 3):
		var w := 2 - absi(y)
		draw_rect(Rect2i(o + Vector2i(-w, y), Vector2i(2 * w + 1, 1)), COLOR)
	draw_rect(Rect2i(o, Vector2i.ONE), CORE)
