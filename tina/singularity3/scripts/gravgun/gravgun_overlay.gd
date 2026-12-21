extends Node2D

const PixelDraw := preload("res://scripts/render/gravgun_pixel_draw.gd")

var gun: Node

func _draw() -> void:
	if is_instance_valid(gun) and (is_instance_valid(gun.tether) or is_instance_valid(gun.hovered)):
		PixelDraw.draw_overlay(self)
