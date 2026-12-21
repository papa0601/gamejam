extends Node2D

## 펜로즈 궤적 점선(월드 좌표, top_level). 점 간격 = TinaPenroseRules.dot_gap. 정수 좌표 2×2 점만 그린다.
## 색·연출 다듬기는 render 쪽에서 바꿔도 된다(이 노드는 물리 미리보기 자리 표시).

const COLOR_WEAK := Color("#d9ccff")
const COLOR_HOT := Color("#ffffff")

func _ready() -> void:
	top_level = true
	z_index = 30
	position = Vector2.ZERO
	rotation = 0.0

func _draw() -> void:
	var player := get_parent()
	if player == null or not ("preview_points" in player):
		return
	var points: PackedVector2Array = player.preview_points
	if points.size() < 2:
		return
	var gap: float = player.penrose.dot_gap
	var color := COLOR_HOT if player.penrose_heat > 0.6 else COLOR_WEAK
	var until_dot := gap
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var length := a.distance_to(b)
		while until_dot <= length:
			var dot := a.lerp(b, until_dot / length).round()
			draw_rect(Rect2(dot - Vector2(1, 1), Vector2(2, 2)), color)
			until_dot += gap
		until_dot -= length
