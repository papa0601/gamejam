extends CanvasLayer

const Nebula := preload("res://shaders/nebula.gdshader")
const Stars := preload("res://scripts/render/star_field.gd")

var _nebula := ShaderMaterial.new()
var _stars := Stars.new()
var _brightness := 1.0
var _streak := Vector2.ZERO
var _flow := 0.0
var _rect := ColorRect.new()

func _ready() -> void:
	layer = -1
	_rect.name = "Nebula"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_nebula.shader = Nebula
	_rect.material = _nebula
	add_child(_rect)
	_fit()
	add_child(_stars)

## Theta is in radians about L2. Velocity is logical pixels per second, camera-relative.
func set_flight_state(theta: float, screen_velocity: Vector2) -> void:
	var angle := absf(wrapf(theta, -PI, PI))
	_brightness = lerpf(1.0, 0.28, smoothstep(deg_to_rad(100.0), deg_to_rad(130.0), angle))
	_streak = -screen_velocity * 0.028

## 버퍼 크기는 줌 단계(135~540 높이 사다리)·전술 Z·비정수 창마다 바뀐다. 앵커 대신 매 프레임 보이는 사각형에 맞춘다.
func _fit() -> Vector2:
	var visible_rect := get_viewport().get_visible_rect()
	_rect.position = visible_rect.position
	_rect.size = visible_rect.size
	return visible_rect.size

func _process(delta: float) -> void:
	var view_size := _fit()
	var world := get_viewport().get_canvas_transform().affine_inverse()
	_flow = fposmod(_flow + delta * 0.43, TAU)
	_nebula.set_shader_parameter("view_size", view_size)
	_nebula.set_shader_parameter("world_origin", world.origin)
	_nebula.set_shader_parameter("world_x", world.x)
	_nebula.set_shader_parameter("world_y", world.y)
	_nebula.set_shader_parameter("brightness", _brightness)
	_nebula.set_shader_parameter("flow_offset", _flow)
	_stars.set_motion(-world.origin.rotated(-world.get_rotation()) * 0.08, _streak, _brightness)
