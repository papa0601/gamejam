class_name Cells
extends RefCounted

const COLOR: int = 0x34e9ed
const CELL_SCALE: float = 1.6
const EXTENT: float = 80.0  ## 빛·고리까지 포함한 반지름

var scene: Node
var art: Graphics2D
var cells: Array[Dictionary] = []
var owned: bool = false
## [singularity3] 셀마다 스프라이트 2개(빛·그림)를 만들던 것을 배치 노드 2개로 그린다
var glows: SpriteBatch
var images: SpriteBatch
var _glow: Dictionary
var _frames: Array[Dictionary] = []


func _init(game_scene: Node, world: Node2D, spots: Array[Dictionary]) -> void:
	scene = game_scene
	art = Graphics2D.new()
	art.only_seen = true
	glows = SpriteBatch.create(world, "CellGlowBatch", scene.assets.add_material)
	images = SpriteBatch.create(world, "CellBatch")
	_glow = scene.assets.frame_quad("glow")
	for i in range(3):
		_frames.append(scene.assets.frame_quad("energy-cell", i))
	for spot in spots:
		cells.append({
			"angle": float(spot["angle"]),
			"radius": float(spot["radius"]),
			"floor": spot["floor"],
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
		scene.sound.cue(&"pickup")  # [merge]


func draw_cells(time_v: float, zoom: float) -> void:
	art.clear()
	glows.begin()
	images.begin()
	if owned:
		for i in range(cells.size()):
			_draw_cell(cells[i], float(i), time_v, zoom)
	glows.commit()
	images.commit()


func _draw_cell(cell: Dictionary, i: float, time_v: float, zoom: float) -> void:
	var a: float = angle_of(cell)
	var home_r: float = float(cell["radius"])
	if not glows.sees(Vector2(sin(a), -cos(a)) * home_r, EXTENT) or not here(cell) or not scene.sees(a, home_r):
		return
	var full: bool = float(cell["back"]) == 0.0
	var r: float = home_r + (5.0 * sin(time_v * 2.4 + i) if full else 0.0)
	var x: float = sin(a) * r
	var y: float = -cos(a) * r
	var size: float = 110.0 + 14.0 * sin(time_v * 4.0 + i) if full else 40.0
	glows.add_sized(_glow, Vector2(x, y), size, size, Easing.hex_color(COLOR, 0.7 if full else 0.18))
	images.add(
		_frames[int(floor(time_v * 6.0 + i)) % 3],
		Transform2D(a, Vector2(CELL_SCALE, CELL_SCALE), 0.0, Vector2(x, y)),
		Color(1.0, 1.0, 1.0, 1.0 if full else 0.22)
	)
	if full:
		var turn: float = time_v * 1.8 + i
		art.line_style(2.0 / zoom, COLOR, 0.8)
		for from_a in [0.0, PI]:
			art.stroke_arc(x, y, 30.0, turn + from_a, turn + from_a + 1.6)
	else:
		art.line_style(2.0 / zoom, COLOR, 0.5)
		art.stroke_arc(x, y, 30.0, 0.0, TAU * (1.0 - float(cell["back"]) / GimmickTuning.CELL_BACK))
	var fl: float = float(cell["flash"])
	if fl > 0.0:
		art.line_style(4.0 * fl, COLOR, fl).stroke_circle(x, y, 26.0 + 50.0 * (1.0 - fl))
