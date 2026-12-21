class_name PolarCamera
extends Camera2D

## 회전 극좌표와 자동 수축. Camera2D는 1배로 유지하고 ZoomSteps가 정수 월드 버퍼를 선택한다.
signal buffer_size_requested(requested_size: Vector2i, world_size: Vector2i)

var data: GameDataSet
var cfg: CameraConfig
var steps: ZoomSteps
var player: Node2D
var cam_theta := 0.0
var dive_framing := 0.0 ## 렌더 전용, DiveFx가 raw 시간으로 보간한다
var requested_size := ZoomSteps.BASE_BUFFER
var world_size := ZoomSteps.BASE_BUFFER ## layout 결과: 실제 보이는 월드 영역
var _last_requested := Vector2i.ZERO
var _last_world := Vector2i.ZERO
var _shake_strength := 0.0
var _shake_left := 0.0
var _shake_rng := RandomNumberGenerator.new()
var _r := 1150.0 ## GDD 고도(altitude_changed 그대로)
var _theta := 0.0
var _initialized := false

func _ready() -> void:
	data = WorldScale.px_data(GameData.data)
	cfg = data.camera
	steps = ZoomSteps.new()
	_shake_rng.seed = 7
	ignore_rotation = false
	enabled = true
	_find_player()
	EventBus.altitude_changed.connect(_on_altitude_changed)
	EventBus.camera_shake_requested.connect(_on_shake_requested)

func _exit_tree() -> void:
	if EventBus.altitude_changed.is_connected(_on_altitude_changed):
		EventBus.altitude_changed.disconnect(_on_altitude_changed)
	if EventBus.camera_shake_requested.is_connected(_on_shake_requested):
		EventBus.camera_shake_requested.disconnect(_on_shake_requested)

func _find_player() -> void:
	var root := owner if owner != null else get_tree().current_scene
	if root != null:
		player = root.get_node_or_null("%Player") as Node2D

func _has_world_display() -> bool:
	var root := owner if owner != null else get_tree().current_scene
	var world := root.get_node_or_null("%World") if root != null else null
	return world != null and world.has_method("on_altitude_changed")

## 사다리 계산에 쓰는 창 물리 출력 px. WorldDisplay(%World)가 있으면 그 기준(루트 렌더 타깃)과 같게 맞춘다.
func _physical_output() -> Vector2i:
	var root := owner if owner != null else get_tree().current_scene
	var world := root.get_node_or_null("%World") if root != null else null
	if world != null and world.has_method("physical_output_size"):
		return world.physical_output_size()
	return Vector2i(get_window().size) if get_window() != null else ZoomSteps.BASE_BUFFER * 4

## 사다리 단계(정수 배율) 요청 버퍼 크기. WorldDisplay와 같은 사다리 계산 결과다.
func requested_buffer_size() -> Vector2i:
	return requested_size

## 속도 앞당김을 반영한 단계 판정용 유효 반경(GDD 단위, WorldDisplay에 넘기면 속도 줌이 버퍼 단계에 반영된다)
func effective_zoom_radius() -> float:
	var speed := (player.velocity as Vector2).length() if player != null and "velocity" in player else 0.0
	return ZoomSteps.effective_radius(_r, speed)

func _on_altitude_changed(r: float, theta: float) -> void:
	_r = r
	_theta = theta
	if not _initialized:
		cam_theta = theta
		_initialized = true

func _on_shake_requested(strength: float, duration: float) -> void:
	_shake_strength = maxf(_shake_strength, strength)
	_shake_left = maxf(_shake_left, duration)

func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		_find_player()
		if player == null:
			return
	var speed := 0.0
	if "velocity" in player:
		speed = (player.velocity as Vector2).length()
	var output := _physical_output()
	requested_size = steps.requested_step(cfg, _r, speed, output)
	world_size = ZoomSteps.layout(requested_size, output).world_size
	var height_changed := world_size.y != _last_world.y
	if requested_size != _last_requested or world_size != _last_world:
		_last_requested = requested_size
		_last_world = world_size
		buffer_size_requested.emit(requested_size, world_size)
	# view_height_changed 발신자는 하나만: architect의 WorldDisplay(%World)가 있으면 그쪽이 실제 버퍼 높이를 보낸다.
	if height_changed and not _has_world_display():
		EventBus.view_height_changed.emit(float(world_size.y))
	zoom = Vector2.ONE
	# 회전 감쇠 추적 (+r 위)
	cam_theta = PolarMath.wrap_angle(cam_theta + PolarMath.wrap_angle(_theta - cam_theta) * minf(1.0, delta * cfg.angular_damping))
	rotation = cam_theta
	# 기준점: 플레이어가 화면 위에서 player_anchor_y 지점 → 카메라 중심을 +r 쪽으로 올린다.
	# 실제 뷰포트 높이를 쓴다(버퍼 전환이 아직 연결 안 됐어도 기준점이 맞게).
	var visible_h := get_viewport().get_visible_rect().size.y
	var up := Vector2(sin(cam_theta), -cos(cam_theta))
	var anchor := lerpf(cfg.player_anchor_y, 0.42, dive_framing)
	var center := player.global_position + up * (anchor - 0.5) * visible_h
	# 흔들림(정수 논리 px)
	var shake := Vector2.ZERO
	if _shake_left > 0.0:
		_shake_left = maxf(0.0, _shake_left - delta)
		var s := roundf(_shake_strength)
		shake = Vector2(_shake_rng.randi_range(-int(s), int(s)), _shake_rng.randi_range(-int(s), int(s)))
		_shake_strength = maxf(0.0, _shake_strength - delta * PhysicsDefaults.SHAKE_DECAY)
	global_position = (center + shake).round()
