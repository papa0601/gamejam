class_name BuoyMarker
extends Node2D

## 통신 로그 부표 자리 표시. 정수 사각형만 그린다. 그림은 hl-pixel-artist가 교체한다.
var log_id: StringName

func _draw() -> void:
	draw_rect(Rect2(-2, -6, 5, 5), Color("#fbbf24"))
	draw_rect(Rect2(0, -1, 1, 6), Color("#94a3b8"))
