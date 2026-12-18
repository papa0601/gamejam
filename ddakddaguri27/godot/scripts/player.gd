class_name Player
extends Sprite2D

const PLAYER_SCALE: float = 0.5
const FEET: float = 95.0 / 96.0
const STRIDE: float = 20.0
const CROUCH_STRIDE: float = 13.0
const POSE_IDLE: int = 0
const POSE_CROUCH: int = 2
const POSE_PUSH_OFF: int = 3
const POSE_RISE: int = 4
const POSE_TUCK: int = 5
const POSE_APEX: int = 6
const POSE_FALL: int = 8
const LANDING: Array = [[0.06, 9], [0.15, 10], [0.26, 11]]
const PUSH_OFF_TIME: float = 0.06

var assets: AssetsData
var current_sheet: String = "jump"
var current_frame: int = POSE_IDLE

var stretch: Vector2 = Vector2.ONE
var alive: bool = true
var diving: bool = false
var locked: bool = false
var crouching: bool = false
var squat: float = 0.0
var glide: Variant = null
var tilt: float = 0.0
var standing_on: GamePlatform = null
var angle_around: float = 0.0
var radius: float = 400.0
var peak: float = 400.0
var speed_around: float = 0.0
var carry: float = 0.0
var fall_speed: float = 0.0
var grounded: bool = false
var launched: bool = false
var flung: bool = false
var reeling: bool = false
var coyote: float = 0.0
var jump_buffer: float = 0.0
var jump_hold: float = 0.0
var thrust: float = 1.0
var walked: float = 0.0
var in_pose: float = 1.0


func setup(assets_ref: AssetsData) -> void:
	assets = assets_ref
	_set_pose("jump", POSE_IDLE)


func _set_pose(sheet: String, frame_idx: int) -> void:
	current_sheet = sheet
	current_frame = frame_idx
	assets.set_sprite_frame(self, sheet, frame_idx, Vector2(0.5, FEET))


var center_radius: float:
	get:
		return PolarPhysics.center_radius(self)

var drop: float:
	get:
		return peak - radius

var controls: Dictionary:
	get:
		if locked:
			return {"direction": 0, "jump_held": false}
		var dir: int = int(Input.is_key_pressed(KEY_D)) - int(Input.is_key_pressed(KEY_A))
		return {"direction": dir, "jump_held": Input.is_key_pressed(KEY_SPACE)}


func is_crouch_key_down() -> bool:
	return Input.is_key_pressed(KEY_S)


func on_jump_pressed() -> void:
	if not locked:
		jump_buffer = PolarPhysics.JUMP_BUFFER_TIME


func respawn(angle: float, r: float) -> void:
	modulate = Color.WHITE
	stretch = Vector2.ONE
	alive = true
	diving = false
	locked = false
	crouching = false
	squat = 0.0
	glide = null
	tilt = 0.0
	standing_on = null
	angle_around = angle
	radius = r
	peak = r
	speed_around = 0.0
	carry = 0.0
	fall_speed = 0.0
	grounded = false
	launched = false
	flung = false
	reeling = false
	coyote = 0.0
	jump_buffer = 0.0
	jump_hold = 0.0
	thrust = 1.0
	walked = 0.0
	in_pose = 1.0
	flip_h = false


func step(dt: float, hole_size: float, platforms: Array[GamePlatform]) -> void:
	var ctrl: Dictionary = controls
	var was_grounded: bool = grounded
	squat += (float(int(crouching)) - squat) * (1.0 - exp(-16.0 * dt))
	PolarPhysics.step_body(self, dt, hole_size, ctrl, platforms)
	if int(ctrl["direction"]) != 0:
		flip_h = int(ctrl["direction"]) < 0
	walked += absf(speed_around) * dt
	in_pose = in_pose + dt if grounded == was_grounded else 0.0


func shape(hole_size: float) -> Vector2:
	var tide: float = 1.0 + (Tidal.tidal_stretch(center_radius - hole_size) - 1.0) * pow(cos(tilt), 2.0)
	return Vector2(
		stretch.x * lerpf(Tidal.tidal_width(tide), 1.0, squat),
		stretch.y * lerpf(tide, 1.0, squat)
	)


func update_pose(braced: bool) -> void:
	if braced:
		_set_pose("jump", POSE_CROUCH)
	elif crouching:
		_set_pose("crouch", int(floor(walked / CROUCH_STRIDE)) % 6)
	elif not grounded:
		_set_pose("jump", _air_pose())
	elif absf(speed_around) > 20.0:
		_set_pose("walk", int(floor(walked / STRIDE)) % 8)
	else:
		var land_frame: int = POSE_IDLE
		for pair in LANDING:
			if in_pose < float(pair[0]):
				land_frame = int(pair[1])
				break
		_set_pose("jump", land_frame)


func _air_pose() -> int:
	if fall_speed < -250.0:
		return POSE_PUSH_OFF if in_pose < PUSH_OFF_TIME else POSE_RISE
	if fall_speed < -80.0:
		return POSE_TUCK
	return POSE_APEX if fall_speed < 120.0 else POSE_FALL


func launch(speed: float) -> void:
	PolarPhysics.launch_body(self, speed)


func predict_launch(speed: float, dt_at: Callable, hole_size: float, is_goal: Callable, max_steps: int, platforms: Array[GamePlatform]) -> Dictionary:
	var ghost: PolarPhysics.GhostBody = PolarPhysics.GhostBody.new()
	ghost.angle_around = angle_around
	ghost.radius = radius
	ghost.speed_around = speed_around
	ghost.carry = carry
	ghost.diving = false
	PolarPhysics.launch_body(ghost, speed)
	var ctrl: Dictionary = controls
	var points: Array[Dictionary] = []
	var apex: float = 0.0
	var end_kind: String = "far"
	var ahead: float = 0.0
	for i in range(max_steps):
		if end_kind != "far":
			break
		var step_dt: float = float(dt_at.call(i))
		ahead += step_dt
		PolarPhysics.step_body(ghost, step_dt, hole_size, ctrl, platforms, ahead)
		var cr: float = PolarPhysics.center_radius(ghost)
		points.append({"angle": ghost.angle_around, "radius": cr, "rising": ghost.fall_speed < 0.0})
		apex = maxf(apex, cr)
		if ghost.grounded:
			end_kind = "land"
		elif is_goal.is_valid() and bool(is_goal.call(ghost.angle_around, cr, step_dt)):
			end_kind = "goal"
		elif cr <= hole_size:
			end_kind = "hole"
	return {"points": points, "end": end_kind, "apex": apex}
