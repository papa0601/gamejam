extends CanvasLayer

const Nebula := preload("res://shaders/nebula.gdshader")
const Stars := preload("res://scripts/render/star_field.gd")

var _nebula := ShaderMaterial.new()
var _stars := Stars.new()
var _brightness := 1.0
var _streak := Vector2.ZERO
var _flow := 0.0

func _ready() -> void:
	layer = -1
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nebula.shader = Nebula
	rect.material = _nebula
	add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_stars)

## Theta is in radians about L2. Velocity is logical pixels per second, camera-relative.
func set_flight_state(theta: float, screen_velocity: Vector2) -> void:
	var angle := absf(wrapf(theta, -PI, PI))
	_brightness = lerpf(1.0, 0.28, smoothstep(deg_to_rad(100.0), deg_to_rad(130.0), angle))
	_streak = -screen_velocity * 0.028

func _process(delta: float) -> void:
	var world := get_viewport().get_canvas_transform().affine_inverse()
	_flow = fposmod(_flow + delta * 0.43, TAU)
	_nebula.set_shader_parameter("world_origin", world.origin)
	_nebula.set_shader_parameter("world_x", world.x)
	_nebula.set_shader_parameter("world_y", world.y)
	_nebula.set_shader_parameter("brightness", _brightness)
	_nebula.set_shader_parameter("flow_offset", _flow)
	_stars.set_motion(-world.origin.rotated(-world.get_rotation()) * 0.08, _streak, _brightness)
