class_name Cells
extends RefCounted

const COLOR: int = 0x34e9ed
const CELL_SCALE: float = 1.6

var scene: Node
var art: Graphics2D
var cells: Array[Dictionary] = []
var owned: bool = false


func _init(game_scene: Node, world: Node2D, spots: Array[Dictionary]) -> void:
	scene = game_scene
	art = Graphics2D.new()
	art.only_seen = true
	for spot in spots:
		var glow: Sprite2D = scene.assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
		glow.modulate = Easing.hex_color(COLOR)
		var image: Sprite2D = scene.assets.make_sprite("energy-cell", 0, Vector2(0.5, 0.5))
		image.scale = Vector2(CELL_SCALE, CELL_SCALE)
		world.add_child(glow)
		world.add_child(image)
		cells.append({
			"angle": float(spot["angle"]),
			"radius": float(spot["radius"]),
			"floor": spot["floor"],
			"glow": glow,
			"image": image,
			"back": 0.0,
			"flash": 0.0,
		})
	world.add_child(art)
	reset()


func reset() -> void:
	owned = false
	for cell in cells:
		cell["back"] = 0.0
		cell["flash"] = 0.0


## 공전하는 발판에 딸린 것은 발판을 따라 돈다
func angle_of(cell: Dictionary) -> float:
	var fl: GamePlatform = cell["floor"]
	return float(cell["angle"]) + (fl.angle - float(fl.home["angle"]) if fl.turn_rate != 0.0 else 0.0)


func here(cell: Dictionary) -> bool:
	var fl: GamePlatform = cell["floor"]
	return owned and fl.radius != INF and fl.collapsing == 0.0


func step(dt: float, player: Player, gun: GravityGun) -> void:
	owned = gun.owned
	for cell in cells:
		cell["back"] = maxf(0.0, float(cell["back"]) - dt)
		cell["flash"] = maxf(0.0, float(cell["flash"]) - dt * 2.5)
		if float(cell["back"]) > 0.0 or not here(cell) or not player.alive:
			continue
		var r: float = float(cell["radius"])
		var around: float = Easing.wrap_angle(angle_of(cell) - player.angle_around) * r
		if sqrt(around * around + pow(r - player.center_radius, 2.0)) > GimmickTuning.CELL_REACH:
			continue
		cell["back"] = GimmickTuning.CELL_BACK
		cell["flash"] = 1.0
		gun.charge(GimmickTuning.CELL_GAIN)
		scene.sound.play_tone("triangle", 0.22, 660.0, 1320.0, 0.09)


func draw_cells(time_v: float, zoom: float) -> void:
	art.clear()
	for i in range(cells.size()):
		var cell: Dictionary = cells[i]
		var shown: bool = here(cell) and scene.sees(angle_of(cell), float(cell["radius"]))
		var glow: Sprite2D = cell["glow"]
		var image: Sprite2D = cell["image"]
		glow.visible = shown
		image.visible = shown
		if not shown:
			continue
		var full: bool = float(cell["back"]) == 0.0
		var r: float = float(cell["radius"]) + (5.0 * sin(time_v * 2.4 + float(i)) if full else 0.0)
		var a: float = angle_of(cell)
		var x: float = sin(a) * r
		var y: float = -cos(a) * r
		var size: float = 110.0 + 14.0 * sin(time_v * 4.0 + float(i)) if full else 40.0
		glow.position = Vector2(x, y)
		scene.assets.set_glow_size(glow, size, size)
		glow.modulate.a = 0.7 if full else 0.18

		image.position = Vector2(x, y)
		image.rotation = a
		image.modulate.a = 1.0 if full else 0.22
		image.frame = int(floor(time_v * 6.0 + float(i))) % 3
		if full:
			var turn: float = time_v * 1.8 + float(i)
			art.line_style(2.0 / zoom, COLOR, 0.8)
			for from_a in [0.0, PI]:
				art.stroke_arc(x, y, 30.0, turn + from_a, turn + from_a + 1.6)
		else:
			art.line_style(2.0 / zoom, COLOR, 0.5)
			art.stroke_arc(x, y, 30.0, 0.0, TAU * (1.0 - float(cell["back"]) / GimmickTuning.CELL_BACK))
		var fl: float = float(cell["flash"])
		if fl > 0.0:
			art.line_style(4.0 * fl, COLOR, fl).stroke_circle(x, y, 26.0 + 50.0 * (1.0 - fl))
