extends Node2D

const PixelDraw := preload("res://scripts/render/gravgun_pixel_draw.gd")

var gun: Node
var grounded_style := true

func refresh() -> void:
	if gun == null:
		return
	visible = gun.show_reticle
	position = gun.world_to_buffer(gun.aim_world).round()
	grounded_style = gun.is_player_grounded()
	queue_redraw()

func _draw() -> void:
	PixelDraw.draw_reticle(self)
