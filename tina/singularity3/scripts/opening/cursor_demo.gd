class_name CursorDemo
extends RefCounted

const ARROW: Array[String] = [
	"#..........",
	"##.........",
	"#o#........",
	"#oo#.......",
	"#ooo#......",
	"#oooo#.....",
	"#ooooo#....",
	"#oooooo#...",
	"#ooooooo#..",
	"#oooooooo#.",
	"#ooooo#####",
	"#oo#oo#....",
	"#o#.#oo#...",
	"##..#oo#...",
	".....##....",
]

const MOUSE: Array[String] = [
	"...#######...",
	"..#LLL#ooo#..",
	".#LLLL#oooo#.",
	"#LLLL#W#oooo#",
	"#LLLL#W#oooo#",
	"#LLLL#W#oooo#",
	"#LLLLL#ooooo#",
	"#############",
	"#ooooooooooo#",
	"#ooooooooooo#",
	"#ooooooooooo#",
	"#ooooooooooo#",
	".#ooooooooo#.",
	"..#ooooooo#..",
	"...#######...",
]

const PIXEL: float = 2.0
const INK: int = 0x0e1f3e
const CREAM: int = 0xf3dcc8

const LEAVE: float = 0.25
const ARRIVE: float = 1.05
const PRESS: float = 1.25
const RELEASE: float = 2.65
const FADE: float = 2.75
const CYCLE: float = 3.1
const RING_EVERY: float = 0.45

var graphics: Graphics2D
var time_elapsed: float = 0.0


func _init(parent_node: Node) -> void:
	graphics = Graphics2D.new()
	parent_node.add_child(graphics)


func draw_demo(dt: float, path: Variant, color: int) -> void:
	graphics.clear()
	time_elapsed = time_elapsed + dt if path != null else 0.0
	if path == null:
		return

	var t_cyc: float = fposmod(time_elapsed, CYCLE)
	var t: float = Easing.cubic_in_out(clampf((t_cyc - LEAVE) / (ARRIVE - LEAVE), 0.0, 1.0))
	var x: float = round(lerpf(float(path["from"]["x"]), float(path["to"]["x"]), t))
	var y: float = round(lerpf(float(path["from"]["y"]), float(path["to"]["y"]), t))
	var pressed: bool = t_cyc >= PRESS and t_cyc < RELEASE
	graphics.modulate.a = minf(clampf(t_cyc / 0.15, 0.0, 1.0), clampf((CYCLE - t_cyc) / (CYCLE - FADE), 0.0, 1.0))

	if pressed:
		var spread: float = fposmod(t_cyc - PRESS, RING_EVERY) / RING_EVERY
		graphics.line_style(3.0, color, 1.0 - spread).stroke_circle(x, y, 10.0 + 30.0 * spread)
	var sink: float = 2.0 if pressed else 0.0
	_draw_pixels(ARROW, x + sink, y + sink, {"#": INK, "o": CREAM})
	_draw_pixels(MOUSE, x + 28.0, y + 14.0, {"#": INK, "L": color if pressed else CREAM, "W": 0x7f7380, "o": 0xa89c9b})


func _draw_pixels(rows: Array[String], left: float, top: float, colors: Dictionary) -> void:
	for r in range(rows.size()):
		var row: String = rows[r]
		for c in range(row.length()):
			var ch: String = row[c]
			if ch == ".":
				continue
			graphics.fill_style(int(colors[ch])).fill_rect(left + float(c) * PIXEL, top + float(r) * PIXEL, PIXEL, PIXEL)
