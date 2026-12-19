extends Node2D

const PixelDraw := preload("res://scripts/render/gravgun_pixel_draw.gd")
const Gauge := preload("res://scripts/render/gravgun_gauge.gd")

var gun: Node
var grounded_style := true
var gauge: CanvasLayer

func _ready() -> void:
	gauge = Gauge.attach(self, gun)

func refresh() -> void:
	if gun == null:
		return
	visible = gun.show_reticle
	position = gun.world_to_buffer(gun.aim_world).round()
	grounded_style = gun.is_player_grounded()
	if is_instance_valid(gauge) and gauge.is_inside_tree():
		gauge.gun = gun
		gauge.sync()
	queue_redraw()

func _draw() -> void:
	PixelDraw.draw_reticle(self)
