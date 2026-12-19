class_name Radar
extends RefCounted
## 비행 구간의 작은 지도: 블랙홀, 나, 네 출구. 화면과 같은 방향(내 위쪽이 바깥)으로 돈다.

const CENTER: Vector2 = Vector2(884.0, 464.0)
const SIZE: float = 52.0
const FAR: float = 15200.0

var scene: Node
var lines: Graphics2D
var shown: float = 0.0


func _init(game_scene: Node, ui_parent: Node) -> void:
	scene = game_scene
	lines = Graphics2D.new()
	lines.z_index = 700
	ui_parent.add_child(lines)


func draw_radar(dt: float, player: Player, hole_size: float, signs: Array[Dictionary], on: bool) -> void:
	lines.clear()
	shown = move_toward(shown, 1.0 if on else 0.0, dt * 2.0)
	if shown <= 0.0:
		return
	var view_angle: float = float(scene.view["angle"])
	lines.fill_style(0x070b16, 0.6 * shown).fill_circle(CENTER.x, CENTER.y, SIZE + 6.0)
	lines.line_style(1.5, 0x7d8bb5, 0.7 * shown).stroke_circle(CENTER.x, CENTER.y, SIZE + 6.0)
	lines.line_style(1.0, 0xa98bff, 0.35 * shown).stroke_circle(CENTER.x, CENTER.y, SIZE * Flight.FLOOR / FAR)
	lines.fill_style(0xff9a4a, shown).fill_circle(CENTER.x, CENTER.y, SIZE * hole_size / FAR)
	lines.fill_style(0x000000, shown).fill_circle(CENTER.x, CENTER.y, SIZE * hole_size / FAR - 2.0)
	for sign_d in signs:
		var gate: GamePlatform = sign_d["platform"]
		if gate.radius == INF:
			continue
		var spot: Vector2 = _spot(gate.angle - view_angle, gate.radius)
		lines.fill_style(int(sign_d["color"]), shown).fill_circle(spot.x, spot.y, 4.0)
	var me: Vector2 = _spot(player.angle_around - view_angle, player.radius)
	lines.fill_style(0xffffff, shown).fill_circle(me.x, me.y, 3.0)


func _spot(angle: float, radius: float) -> Vector2:
	return CENTER + Vector2(sin(angle), -cos(angle)) * (SIZE * minf(1.0, radius / FAR))
