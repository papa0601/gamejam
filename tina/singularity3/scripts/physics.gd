class_name PolarPhysics
extends RefCounted

const RUN_SPEED: float = 270.0
const RUN_ACCEL: float = 3000.0
const OVERSPEED_DECEL: float = 1200.0
const AIR_CONTROL: float = 0.65
const JUMP_SPEED: float = 315.0
const JUMP_BOOST: float = 120.0
const JUMP_HOLD_TIME: float = 0.3
const COYOTE_TIME: float = 0.1
const APEX_SPEED: float = 120.0
const JUMP_PULL: float = 1150.0
const MAX_FALL: float = 480.0
const DIVE_GAIN: float = 1.0
const DIVE_MAX_FALL: float = 880.0

const JUMP_BUFFER_TIME: float = 0.1

const STEP: float = 1.0 / 60.0
## [singularity2] 캐릭터 2배(PLAYER_SCALE 1.0): 화면 몸 크기(46 × 46·16/25)와 1:1
const BODY_WIDTH: float = 30.0
const BODY_HEIGHT: float = 46.0


class GhostBody extends RefCounted:
	var angle_around: float = 0.0
	var radius: float = 0.0
	var peak: float = 0.0
	var speed_around: float = 0.0
	var carry: float = 0.0
	var fall_speed: float = 0.0
	var grounded: bool = false
	var diving: bool = false
	var launched: bool = false
	var flung: bool = false
	var glide: Variant = null
	var coyote: float = 0.0
	var jump_buffer: float = 0.0
	var jump_hold: float = 0.0
	var crouching: bool = false
	var thrust: float = 1.0
	var standing_on: GamePlatform = null


static func approach(value: float, target: float, step_v: float) -> float:
	if value < target:
		return minf(value + step_v, target)
	return maxf(value - step_v, target)


static func center_radius(body: Variant) -> float:
	return body.radius + BODY_HEIGHT * 0.5


static func pull_on(body: Variant, hole_size: float) -> float:
	var pull: float = Gravity.black_hole_pull(hole_size, center_radius(body))
	if body.launched or body.flung or body.glide != null:
		pass
	else:
		pull = maxf(pull, JUMP_PULL)
	return lerpf(pull, Flight.PULL, Flight.amount(center_radius(body)))


static func step_body(body: Variant, dt: float, hole_size: float, input_state: Dictionary, platforms: Array[GamePlatform], ahead: float = 0.0) -> void:
	_ride(body)
	_control(body, dt, pull_on(body, hole_size), input_state)
	_move(body, dt, platforms, ahead)


static func launch_body(body: Variant, speed: float) -> void:
	body.fall_speed = -speed
	body.speed_around += body.carry
	body.carry = 0.0
	body.peak = body.radius
	body.grounded = false
	body.launched = true
	body.coyote = 0.0
	body.jump_buffer = 0.0
	body.jump_hold = 0.0


static func _ride(body: Variant) -> void:
	if not body.grounded or body.standing_on == null:
		return
	var p: GamePlatform = body.standing_on
	body.carry = p.drift
	body.angle_around += p.moved_angle
	body.radius += p.moved_radius


static func _control(body: Variant, dt: float, gravity: float, input_state: Dictionary) -> void:
	var direction: float = float(input_state["direction"])
	var jump_held: bool = bool(input_state["jump_held"])
	body.coyote = COYOTE_TIME if body.grounded else body.coyote - dt
	body.jump_buffer -= dt
	body.jump_hold -= dt

	var run_speed: float = RUN_SPEED * (GimmickTuning.CROUCH_PACE if (body.crouching and body.grounded) else 1.0)
	var overspeed: bool = direction != 0.0 and body.speed_around * direction > run_speed
	var accel: float = (OVERSPEED_DECEL if overspeed else RUN_ACCEL) * (1.0 if body.grounded else AIR_CONTROL)
	var gliding: bool = body.glide != null
	var sky: float = Flight.amount(center_radius(body))
	var flying: bool = sky > 0.0 and not body.grounded and not Flight.entering
	var coasting: bool = gliding or (body.flung and (direction == 0.0 or overspeed))
	var push: float = Flight.edge_push(body.angle_around) if flying else 0.0
	if flying and not gliding and push != 0.0:
		body.speed_around = approach(body.speed_around, push * RUN_SPEED, Flight.EDGE_PUSH * dt)
	elif flying and not gliding:
		if direction != 0.0 and body.speed_around * direction < Flight.SIDE_SPEED:
			body.speed_around += direction * (Flight.BRAKE if body.speed_around * direction < 0.0 else Flight.THRUST) * dt
	elif not coasting:
		body.speed_around = approach(body.speed_around, direction * run_speed, accel * dt)

	var near_apex: bool = jump_held and not body.launched and absf(body.fall_speed) < APEX_SPEED
	var drop: float = body.peak - body.radius
	var max_fall: float = minf(MAX_FALL + drop * DIVE_GAIN, DIVE_MAX_FALL) if body.diving else lerpf(MAX_FALL, Flight.MAX_FALL, sky)
	var pull_mult: float = float(body.glide) if gliding else (0.5 if near_apex else 1.0)
	var pull: float = gravity * pull_mult
	body.fall_speed = minf(body.fall_speed + pull * dt, max_fall)

	if body.jump_buffer > 0.0 and body.coyote > 0.0:
		body.thrust = body.standing_on.thrust if body.standing_on != null else 1.0
		if body.grounded and body.standing_on != null:
			body.standing_on.jumped_off()
		body.jump_buffer = 0.0
		body.coyote = 0.0
		body.jump_hold = JUMP_HOLD_TIME
		body.speed_around += direction * JUMP_BOOST
		body.fall_speed = -JUMP_SPEED * body.thrust
	elif body.jump_hold > 0.0:
		if jump_held:
			body.fall_speed = -JUMP_SPEED * body.thrust
		else:
			body.jump_hold = 0.0


static func _move(body: Variant, dt: float, platforms: Array[GamePlatform], ahead: float) -> void:
	var before: float = body.radius
	var carry: float = 0.0 if body.grounded else body.carry
	body.angle_around += ((body.speed_around + carry) * dt) / body.radius
	body.radius -= body.fall_speed * dt
	body.peak = maxf(body.peak, body.radius)
	body.grounded = false
	if body.fall_speed < 0.0:
		return

	for platform in platforms:
		if platform.radius == INF:
			continue
		var crossed: bool = before >= minf(platform.radius_before, platform.radius) and body.radius <= platform.radius
		if crossed and Rings.is_over(platform, body.angle_around, BODY_WIDTH * 0.5, ahead):
			body.radius = platform.radius
			body.peak = platform.radius
			body.fall_speed = 0.0
			body.grounded = true
			body.launched = false
			body.flung = false
			body.standing_on = platform
			return


static func has_platform_below(body: Variant, platforms: Array[GamePlatform]) -> bool:
	for platform in platforms:
		if platform.radius != INF and platform.radius <= body.radius and Rings.is_over(platform, body.angle_around, BODY_WIDTH * 0.5):
			return true
	return false


static func jump_comes_first(body: Variant, hole_size: float, platforms: Array[GamePlatform]) -> bool:
	if body.grounded or body.coyote > 0.0:
		return true
	var gravity: float = pull_on(body, hole_size)
	var time_v: float = JUMP_BUFFER_TIME
	var soon: float = body.radius - body.fall_speed * time_v - (gravity * time_v * time_v) * 0.5
	for platform in platforms:
		if platform.radius != INF and platform.radius <= body.radius and platform.radius >= soon and Rings.is_over(platform, body.angle_around, BODY_WIDTH * 0.5):
			return true
	return false
