class_name GunSprite
extends RefCounted

const ART_WIDTH: float = 78.0
const ART_HEIGHT: float = 51.0
const GRIP_X: float = 12.5
const GRIP_Y: float = 37.5
const MUZZLE_X: float = 75.5
const MUZZLE_Y: float = 23.5
const SCALE: float = 0.5
const HAND_HEIGHT: float = 15.0

var assets: AssetsData
var image: Sprite2D


func _init(assets_ref: AssetsData, parent: Node) -> void:
	assets = assets_ref
	image = assets.make_sprite("gravity-body", 0, Vector2(0.5, 0.5))
	image.visible = false
	parent.add_child(image)


func set_visible(vis: bool) -> void:
	image.visible = vis


func set_active(active: bool) -> void:
	var key: String = "gravity-body-active" if active else "gravity-body"
	if image.texture != assets.textures[key]:
		image.texture = assets.textures[key]


func aim(hand: Dictionary, zoom: float, angle: float) -> Dictionary:
	var sc: float = zoom * SCALE
	var flipped: bool = cos(angle) < 0.0
	var grip_y: float = (ART_HEIGHT - GRIP_Y) if flipped else GRIP_Y
	var muzzle_y: float = (ART_HEIGHT - MUZZLE_Y) if flipped else MUZZLE_Y
	image.flip_h = false
	image.flip_v = flipped
	image.centered = false
	image.offset = Vector2(-GRIP_X, -grip_y)
	image.position = Vector2(float(hand["x"]), float(hand["y"]))
	image.rotation = angle
	image.scale = Vector2(sc, sc)
	var x: float = (MUZZLE_X - GRIP_X) * sc
	var y: float = (muzzle_y - grip_y) * sc
	return {
		"x": float(hand["x"]) + cos(angle) * x - sin(angle) * y,
		"y": float(hand["y"]) + sin(angle) * x + cos(angle) * y,
	}
