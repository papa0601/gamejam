class_name PenroseDebris
extends Node2D

## 펜로즈 잔해(papa 방식). %Pickups 아래. 상태: floating(발판 위 HOVER만큼 떠서 함께 공전) → held(플레이어가 듦)
## → falling(던져져 블랙홀로 떨어짐) → 사라짐. papa의 4초 제자리 부활(RETURN_TIME)은 쓰지 않는다(원칙 4):
## 새 잔해는 PlatformField가 외곽 유입 발판에 실어 공급한다. 숙주 발판이 사라지면 잔해도 함께 떨어진다.

const SHEET_PATH := "res://assets/imported/papa0601/debris.png" ## 중량 잔해(papa 4~11번, 40×36 셀). 새 그림 전까지 임시
const CELL := Vector2i(40, 36)
const COLUMNS := 4
## 경량 잔해 그림(tina/assets/penrose_light_debris): 20×20 셀 3변형, 중심 (10,10) = 노드 원점
const LIGHT_SHEET_PATH := "res://assets/imported/penrose_light_debris/penrose_light_debris_sheet.png"
const LIGHT_CELL := Vector2i(20, 20)
const LIGHT_VARIANTS := 3

enum State { FLOATING, HELD, FALLING }

static var _texture: Texture2D
static var _light_texture: Texture2D

var heavy := false
var weight := 1.0
var state := State.FLOATING
var host: OrbitPlatform
var rules: TinaPenroseRules
var orbit_r := 0.0
var orbit_theta := 0.0
var fall_speed := 0.0
var frame_index := 0
var _time := 0.0

func setup(host_platform: OrbitPlatform, is_heavy: bool, penrose_rules: TinaPenroseRules, frame: int) -> void:
	host = host_platform
	heavy = is_heavy
	rules = penrose_rules
	weight = rules.heavy_weight if heavy else rules.light_weight
	frame_index = frame
	_follow_host()

func _ready() -> void:
	add_to_group(&"hl_penrose_debris")
	if not heavy and _light_texture == null and ResourceLoader.exists(LIGHT_SHEET_PATH):
		_light_texture = load(LIGHT_SHEET_PATH)
	if heavy and _texture == null and ResourceLoader.exists(SHEET_PATH):
		_texture = load(SHEET_PATH)
	var tex := _texture if heavy else _light_texture
	if tex != null:
		var sprite := Sprite2D.new()
		sprite.texture = tex
		sprite.region_enabled = true
		if heavy:
			sprite.region_rect = Rect2(Vector2((frame_index % COLUMNS) * CELL.x, (frame_index / COLUMNS) * CELL.y), Vector2(CELL))
		else:
			sprite.region_rect = Rect2(Vector2((frame_index % LIGHT_VARIANTS) * LIGHT_CELL.x, 0), Vector2(LIGHT_CELL))
			sprite.centered = false
			sprite.offset = -Vector2(LIGHT_CELL) / 2.0 # 중심 (10,10) = 원점
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.name = "Sprite"
		add_child(sprite)

func is_available() -> bool:
	return state == State.FLOATING and not is_queued_for_deletion()

## 시뮬레이션 한 스텝(PlatformField가 부른다)
func step(dt: float) -> void:
	_time += dt
	match state:
		State.FLOATING:
			if host == null or not is_instance_valid(host) or host.removed:
				release_fall(rules.debris_fall_start * 0.2)
			else:
				_follow_host()
		State.FALLING:
			fall_speed += rules.debris_fall_accel * dt
			orbit_r -= fall_speed * dt
			_place()
			if orbit_r < rules.hole - WorldScale.to_px(60.0):
				queue_free()

func _follow_host() -> void:
	orbit_r = host.orbit_r + rules.hover
	orbit_theta = host.orbit_theta
	_place()

## 플레이어가 들고 있는 동안 위치(몸 옆)
func carry_at(r: float, theta: float) -> void:
	orbit_r = r
	orbit_theta = theta
	_place()

func pick_up() -> void:
	state = State.HELD
	host = null

func release_fall(initial_speed: float) -> void:
	state = State.FALLING
	host = null
	fall_speed = initial_speed

func _place() -> void:
	position = PolarMath.to_world(orbit_r, orbit_theta).round()
	rotation = orbit_theta

func _draw() -> void:
	if (_texture if heavy else _light_texture) != null:
		return
	var s := 10.0 if heavy else rules.debris_radius
	draw_rect(Rect2(-s, -s, s * 2.0, s * 2.0), Color("#c4b5fd") if not heavy else Color("#8b7fd0"))
