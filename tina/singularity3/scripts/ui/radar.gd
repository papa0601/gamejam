extends Control

## 극좌표 레이더 (GDD §2). 위 = θ 0°(L2), 시계 방향 +. L2·L4·L5는 상시 표시,
## L3(180°)는 평소 radar_hidden_label(???) 글리치, |θ| > l3_reveal_theta_deg 진입 시 radar_label(L3//NOMAD)로 해소.
## 정수 사각형만 그린다(논리 1px). 글리치 애니메이션·색 연출은 추후 hl-audio-ui.

const RADIUS := 26
## 반경 표시 곡선: 레이더 반경 = RADIUS · (r / R_TARGET)^RADIAL_EXPONENT. R_TARGET은 데이터 값(§9-1, 상향 가능)이다.
## 선형이면 R_TARGET이 커질 때 R_EH·R_ERGO가 중심 1~3px로 뭉개진다. 0.5(제곱근)면 R_TARGET 10000에서도 R_EH ≈ 6px, R_ERGO ≈ 9px.
const RADIAL_EXPONENT := 0.5

var data: GameDataSet
var player_r := 0.0
var player_theta := 0.0
var l3_revealed := false
var glitch_time := 0.0

func setup(game_data: GameDataSet) -> void:
	data = game_data
	queue_redraw()

func set_player_polar(r: float, theta: float) -> void:
	player_r = r
	player_theta = theta
	queue_redraw()

func reveal_l3() -> void:
	l3_revealed = true
	queue_redraw()

func get_l3_label() -> String:
	var row := data.get_ending_by_lagrange("L3") if data != null else {}
	if row.is_empty():
		return "L3"
	return String(row.radar_label) if l3_revealed or String(row.radar_hidden_label).is_empty() else String(row.radar_hidden_label)

func _process(delta: float) -> void:
	if not l3_revealed:
		glitch_time += delta
		queue_redraw()

func _draw() -> void:
	if data == null:
		return
	var center := Vector2i(size / 2.0)
	# 테두리 원(정수 점)과 R_EH 원
	_draw_ring(center, RADIUS, Color(0.55, 0.65, 0.8, 0.8))
	_draw_ring(center, maxi(2, roundi(radar_radius(data.gravity.r_event_horizon))), Color(0.9, 0.3, 0.3, 0.8))
	_draw_ring(center, roundi(radar_radius(data.gravity.r_ergo)), Color(0.6, 0.45, 1.0, 0.5))
	var font := get_theme_default_font()
	for row in data.endings:
		var point := center + radar_point(row.r, deg_to_rad(row.theta_deg))
		var color := Color(String(row.color))
		var label := String(row.radar_label)
		if row.lagrange_id == "L3":
			label = get_l3_label()
			if not l3_revealed:
				color = Color(0.7, 0.7, 0.7, 0.5 + 0.5 * float(int(glitch_time * 12.0) % 2))
		draw_rect(Rect2i(point - Vector2i(1, 1), Vector2i(3, 3)), color)
		if font != null:
			draw_string(font, Vector2(point + Vector2i(3, 4)), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
	var player_point := center + radar_point(player_r, player_theta)
	draw_rect(Rect2i(player_point, Vector2i(1, 1)), Color.WHITE)

## GDD 반경 → 레이더 반경(px, 실수). R_TARGET에서 RADIUS, 그 바깥은 RADIUS로 자른다.
func radar_radius(r: float) -> float:
	var target := maxf(1.0, data.gravity.r_target)
	return float(RADIUS) * pow(clampf(r / target, 0.0, 1.0), RADIAL_EXPONENT)

func radar_point(r: float, theta: float) -> Vector2i:
	return Vector2i(PolarMath.to_world(radar_radius(r), theta).round())

func _draw_ring(center: Vector2i, radius: int, color: Color) -> void:
	var steps := maxi(16, radius * 6)
	var last := Vector2i(-99999, -99999)
	for i in steps:
		var angle := TAU * float(i) / float(steps)
		var p := center + Vector2i(roundi(sin(angle) * radius), roundi(-cos(angle) * radius))
		if p != last:
			draw_rect(Rect2i(p, Vector2i(1, 1)), color)
			last = p
