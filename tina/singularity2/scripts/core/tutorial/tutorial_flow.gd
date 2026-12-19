class_name TutorialFlow
extends Node

## 선형 진행 튜토리얼 → 자유 시점 전환 (GDD §9-2). 원본: papa0601/godot/scripts/opening/ (Godot 4.8, 읽기 전용).
## papa 버전은 자체 Rings·Player·Booster 위에서 돌았다. tina 시스템(PlatformField·PlayerBody·TinaGravityGun) 위로 다시 짰다.
##   - Opening.begin/_wake/_sink      → WAKE: 누운 채 입력 잠금(lie_time, 아무 키로 앞당김), 이후 시작 잔해가 천천히 가라앉음
##   - Opening.step (checkpoint)      → CLIMB: 발판을 밟을 때마다 안내 갱신. 체크포인트는 두지 않는다(R = 처음부터, GDD §1)
##   - GunMoment floating/offered     → GUN: 아이템이 자석처럼 끌려와 잡히면 중력총이 켜지고, 마우스 시범이 대상 발판을 가리킴
##   - Opening teach(penrose prompt)  → PENROSE: 잔해를 들고 낙하 중 power > prompt_closeness 이면 [SPACE] 안내
##   - finish 발판 착지                → SWALLOW: 다리 앵커로 옮겨 태우고 튜토리얼 발판 삼키기(physics swallow_tutorial_platforms)
##   - tutorial_swallow_finished 신호  → DONE: 생태계 채우기·외곽 유입 재개 = 자유 시점
## 쓰지 않은 것: 그래플링 훅, 연구원 그림, 깨어나기 기울임(tilt)·스쿼시(Scale 금지), EdgeBlur 화면 셰이더, 줍기 슬로우모션,
##   papa 효과음(play_tone) — 사운드는 BGM과 중력총 합성음 2가지뿐(§9-6).
## 튜토리얼 발판은 공전하지 않고 제자리에 있다(코스 모양 유지). 삼킬 때 물리적으로 블랙홀에 떨어진다(원칙 4 방향).
##
## physics API (hl-physics-engineer):
##   PlatformField.spawn_platform + mark_tutorial(p)           코스 발판 생성·표시 (사용)
##   PlatformField.swallow_tutorial_platforms() -> int          표시된 발판을 물리 낙하로 삼키기 (사용)
##   PlatformField.tutorial_swallow_finished                    모두 제거됨 → 자유 시점 전환 (사용)
##   PlatformField.set_influx_enabled(bool)                     튜토리얼 동안 외곽 유입 끔 (사용)
##   PlatformField.hold_tutorial_platforms(Array)               코스 발판 제자리 고정, 삼키기 시작 때 자동 해제 (사용)
##   PlatformField.begin_free_play(r_px, θ) -> OrbitPlatform    기존 발판을 둔 채 채우고 유입 재개, 새 시작 발판 반환 (사용)

signal step_changed(step: StringName)
signal finished

enum Step { WAKE, CLIMB, GUN, PENROSE, SWALLOW, DONE }
const STEP_NAMES := [&"wake", &"climb", &"gun", &"penrose", &"swallow", &"done"]
const SWALLOW_TIMEOUT := 20.0 ## 실시간 초. 삼키기 완료 신호가 이 안에 안 오면 그대로 자유 시점으로(안전장치)
const GUN_COLOR := Color("#34e9ed")
const PENROSE_COLOR := Color("#d9ccff")

## 한 세션(프로세스) 안에서 튜토리얼을 끝냈으면 R 재시작 때 다시 하지 않는다. 저장하지 않는다(체크포인트 아님).
static var completed_this_session := false
## -1 = 자동(본 게임·디버그 씬에서만 켬), 0 = 끔, 1 = 켬. 테스트가 바꾼다.
static var force_mode := -1

var data: GameDataSet
var tuning: TutorialTuning
var field: PlatformField
var player: Node2D
var gun: Node
var display: WorldDisplay
var item: TutorialItem
var prompt: TutorialPrompt

var step := Step.WAKE
var active := false
var platforms: Array[OrbitPlatform] = [] ## 코스 발판(CSV 순서)
var roles := {} ## role → OrbitPlatform (같은 역할이 여럿이면 마지막)
var rows_by_platform := {} ## OrbitPlatform → CSV 행
var item_polar := Vector2.ZERO ## (r GDD, θ) 아이템 위치
var item_home := Vector2.ZERO
var item_caught := false
var gun_used := false
var penrose_used := false
var free_start: OrbitPlatform

var _lie := 0.0
var _any_key := false
var _sink_time := 0.0
var _swallow_wait := 0.0
var _links: Array = []

## 본 게임 씬(current_scene)이거나 디버그 씬 안의 본 게임이면 켠다. 테스트·미리보기 하네스(root에 직접 붙임)는 끈다.
static func should_run(main: Node) -> bool:
	if force_mode >= 0:
		return force_mode == 1
	if completed_this_session or not main.is_inside_tree():
		return false
	var current := main.get_tree().current_scene
	if current == main:
		return true
	var parent := main.get_parent()
	return parent != null and parent == current and parent.scene_file_path == "res://scenes/debug/debug.tscn"

func setup(game_data: GameDataSet, platform_field: PlatformField, player_node: Node2D, gravity_gun: Node, pickups_root: Node, hud_root: Control, world_display: WorldDisplay) -> void:
	data = game_data
	tuning = data.tutorial if data.tutorial != null else TutorialTuning.new()
	field = platform_field
	player = player_node
	gun = gravity_gun
	display = world_display
	item = TutorialItem.new()
	item.name = "TutorialItem"
	item.visible = false
	if pickups_root != null:
		pickups_root.add_child(item)
	prompt = TutorialPrompt.new()
	prompt.name = "TutorialPrompt"
	if hud_root != null:
		hud_root.add_child(prompt)

func _init() -> void:
	name = "TutorialFlow"
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_physics_priority = -20 # PlatformField(-10)보다 먼저

func _exit_tree() -> void:
	_unlink()

func _link(sig: Signal, callable: Callable) -> void:
	sig.connect(callable)
	_links.append([sig, callable])

func _unlink() -> void:
	for pair in _links:
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])
	_links.clear()

# ── 시작 ─────────────────────────────────────────────────────────────────
func start() -> void:
	active = true
	field.set_influx_enabled(false)
	for row in data.tutorial_course:
		var role := String(row.role)
		if role == "gun_item":
			item_polar = Vector2(row.r, deg_to_rad(row.theta_deg))
			item_home = item_polar
			continue
		var p := field.spawn_platform(StringName(row.type_id), WorldScale.to_px(row.r), deg_to_rad(row.theta_deg))
		if p == null:
			continue
		platforms.append(p)
		field.mark_tutorial(p)
		roles[role] = p
		rows_by_platform[p] = row
		if String(row.debris) != "":
			field.attach_debris(p, String(row.debris) == "heavy")
	field.hold_tutorial_platforms(platforms)
	var wake: OrbitPlatform = roles.get("wake")
	if wake != null and player.has_method(&"place_at_polar"):
		player.place_at_polar(wake.orbit_r / WorldScale.px_per_unit + 1.5 / WorldScale.px_per_unit, wake.orbit_theta)
	_set_gun_enabled(false)
	if "auto_input" in player:
		player.auto_input = false # 누운 채(papa Opening._wake). 입력 잠금 중에는 시뮬레이션도 멈춘다
	_link(EventBus.beam_started, _on_beam_started)
	_link(EventBus.penrose_leap_fired, _on_penrose_fired)
	_link(EventBus.player_landed, _on_player_landed)
	item.visible = true
	_enter(Step.WAKE)

func _enter(new_step: Step) -> void:
	step = new_step
	step_changed.emit(STEP_NAMES[new_step])

func step_name() -> StringName:
	return STEP_NAMES[step]

func _input(event: InputEvent) -> void:
	if active and step == Step.WAKE and event.is_pressed() and not event.is_echo():
		_any_key = true

# ── 매 프레임 ────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if not active:
		return
	var dt := SimClock.step(delta)
	if step == Step.SWALLOW:
		_swallow_wait += delta
		if _swallow_wait >= SWALLOW_TIMEOUT:
			push_warning("TutorialFlow: tutorial_swallow_finished가 %d초 안에 오지 않아 자유 시점으로 넘어갑니다" % SWALLOW_TIMEOUT)
			_enter_free_play()
		return
	if step == Step.WAKE:
		_lie += delta # 기상은 실시간
		if _any_key and _lie > tuning.skip_lie_after:
			_lie = maxf(_lie, tuning.lie_time)
		if _lie >= tuning.lie_time:
			if "auto_input" in player:
				player.auto_input = true
			_enter(Step.CLIMB)
	else:
		_sink_wake(dt)
	if not item_caught:
		_step_item(dt)

func _process(_delta: float) -> void:
	if not active:
		return
	_update_item_visual()
	_update_prompt()

## papa Opening._sink: r = r0 − speed·(t + t³/(3·ramp²)). 여기서는 같은 속도 곡선을 발판 infall_drift로 건다(물리 낙하).
func _sink_wake(dt: float) -> void:
	var wake: OrbitPlatform = roles.get("wake")
	if wake == null or wake.removed or not is_instance_valid(wake):
		return
	_sink_time += dt
	var speed := tuning.sink_speed * (1.0 + pow(_sink_time / tuning.sink_ramp, 2.0))
	wake.infall_drift = WorldScale.to_px(speed) / maxf(0.01, OrbitalPhysics.gravity_factor(field.data.gravity, wake.orbit_r))

## papa GunMoment._float_step: 범위 안이면 플레이어 쪽으로 끌려오고, 잡으면 중력총이 켜진다.
func _step_item(dt: float) -> void:
	var hand := Vector2(_player_r(), _player_theta())
	var dist := _polar_distance(item_polar, hand)
	if dist < tuning.magnet_range and not _player_dead():
		var near := 1.0 - dist / tuning.magnet_range
		item_polar = _move_toward(item_polar, hand, tuning.magnet_speed * (0.4 + 0.6 * near) * dt)
		item.pulled = near
		if _polar_distance(item_polar, hand) <= tuning.catch_distance:
			catch_item()
	else:
		item.pulled = 0.0
		item_polar = _move_toward(item_polar, item_home, tuning.return_speed * dt)

func catch_item() -> void:
	if item_caught:
		return
	item_caught = true
	item.visible = false
	EventBus.item_picked.emit(&"gravity_gun")
	_set_gun_enabled(true)
	if step < Step.GUN:
		_enter(Step.GUN)

func _on_beam_started(target: Node, _mode: StringName, _grounded: bool) -> void:
	if not active or not item_caught:
		return
	gun_used = true
	if step == Step.GUN and target != null: # 대상 발판(gun_target)을 가리키지만 아무 발판이든 빔을 걸면 다음 단계

		_enter(Step.PENROSE)

func _on_penrose_fired(_kind: StringName, _power: float, _origin: Vector2) -> void:
	if active:
		penrose_used = true

func _on_player_landed(platform: Node, _mass_class: StringName, _impact_speed: float) -> void:
	if not active:
		return
	if platform == roles.get("finish"):
		finish()
	elif step == Step.CLIMB and platform == roles.get("gun_target") and item_caught:
		_enter(Step.PENROSE)

# ── 끝: 삼키기 → 자유 시점 ───────────────────────────────────────────────
## 튜토리얼 구간 끝(finish 착지). 플레이어를 튜토리얼이 아닌 다리 앵커로 옮겨 태우고 튜토리얼 발판을 삼킨다.
## 생태계·유입은 tutorial_swallow_finished 뒤에 시작한다(_enter_free_play). 몇 번 불러도 한 번만 처리한다.
func finish() -> void:
	if not active or step >= Step.SWALLOW:
		return
	completed_this_session = true
	_unlink()
	if "auto_input" in player:
		player.auto_input = true
	item.visible = false
	prompt.clear()
	prompt.visible = false
	_set_gun_enabled(true)
	var finish_p: OrbitPlatform = roles.get("finish")
	var at := Vector2(WorldScale.to_px(_player_r()), _player_theta())
	if finish_p != null and is_instance_valid(finish_p) and not finish_p.removed:
		at = Vector2(finish_p.orbit_r, finish_p.orbit_theta)
	# 다리 앵커: 튜토리얼 표시가 없어 삼켜지지 않는다. 자유 시점의 시작 발판(begin_free_play 시작 발판과 같은 느린 추락)
	free_start = field.spawn_platform(&"anchor", at.x, at.y)
	if free_start != null:
		free_start.infall_drift = free_start.def.infall_drift * 0.17
		var standing: OrbitPlatform = player.grounded_platform() if player.has_method(&"grounded_platform") else null
		if standing != null and platforms.has(standing) and player.has_method(&"transfer_ground"):
			player.transfer_ground(standing, free_start)
	_enter(Step.SWALLOW)
	_swallow_wait = 0.0
	if not field.tutorial_swallow_finished.is_connected(_on_swallow_finished):
		field.tutorial_swallow_finished.connect(_on_swallow_finished, CONNECT_ONE_SHOT)
	if field.swallow_tutorial_platforms() == 0:
		_enter_free_play() # 남은 튜토리얼 발판이 없으면 신호가 오지 않는다

func _on_swallow_finished() -> void:
	_enter_free_play()

## 자유 시점 시작: 생태계 채우기 + 외곽 유입 재개(begin_free_play). 튜토리얼 끝.
func _enter_free_play() -> void:
	if not active:
		return
	active = false
	if field.tutorial_swallow_finished.is_connected(_on_swallow_finished):
		field.tutorial_swallow_finished.disconnect(_on_swallow_finished)
	_populate_free_play()
	_set_gun_enabled(true)
	_enter(Step.DONE)
	finished.emit()

## 디버그: 튜토리얼 건너뛰기. 삼키기를 기다리지 않고 바로 자유 시점으로 가고, 다리 앵커 위에 플레이어를 올려 둔다.
func skip() -> void:
	if not active:
		return
	finish()
	_enter_free_play()
	if free_start != null and is_instance_valid(free_start) and player.has_method(&"place_at_polar"):
		player.place_at_polar(free_start.orbit_r / WorldScale.px_per_unit + 1.5 / WorldScale.px_per_unit, free_start.orbit_theta)

func _populate_free_play() -> void:
	var at := Vector2(WorldScale.to_px(_player_r()), _player_theta())
	if free_start != null and is_instance_valid(free_start) and not free_start.removed:
		at = Vector2(free_start.orbit_r, free_start.orbit_theta)
	_adopt_start(field.begin_free_play(at.x, at.y))

## begin_free_play가 만든 시작 발판과 다리 앵커가 같은 자리에 겹친다 → 하나만 남긴다(플레이어가 서 있는 다리 앵커 유지).
func _adopt_start(start_p: OrbitPlatform) -> void:
	if start_p == null or start_p == free_start:
		return
	if free_start == null or not is_instance_valid(free_start) or free_start.removed:
		free_start = start_p
		return
	start_p.removed = true # PlatformField가 다음 스텝에 치운다
	start_p.visible = false

# ── 표시 ─────────────────────────────────────────────────────────────────
func _update_item_visual() -> void:
	if item.visible:
		item.position = PolarMath.to_world(WorldScale.to_px(item_polar.x), item_polar.y).round()

func _update_prompt() -> void:
	prompt.clear()
	if _player_dead() or step >= Step.SWALLOW:
		return
	var head := _to_hud(PolarMath.to_world(WorldScale.to_px(_player_r()), _player_theta()))
	var standing: OrbitPlatform = player.grounded_platform() if player.has_method(&"grounded_platform") else null
	var row: Dictionary = rows_by_platform.get(standing, {})
	match step:
		Step.WAKE:
			prompt.caption = "아무 키나 눌러 일어나기"
		Step.CLIMB:
			if standing != null and standing == roles.get("hold_jump"):
				prompt.set_keys(PackedStringArray(["SPACE"]), head + Vector2(0, -40), true, GUN_COLOR)
			elif standing != null and standing == roles.get("wake"):
				prompt.set_keys(PackedStringArray(["A", "D"]), head + Vector2(0, -40), false, GUN_COLOR)
			prompt.caption = String(row.get("prompt", ""))
		Step.GUN:
			var target_p: OrbitPlatform = roles.get("gun_target")
			if target_p != null and is_instance_valid(target_p) and not target_p.removed:
				var to := _to_hud(target_p.world_position())
				prompt.set_cursor(head + Vector2(10, 18), to, 1, GUN_COLOR)
			var gun_row: Dictionary = rows_by_platform.get(roles.get("gun_target"), {})
			prompt.caption = String(gun_row.get("prompt", ""))
		Step.PENROSE:
			var teach: bool = player.has_method(&"penrose_usable") and player.get(&"held_debris") != null and player.penrose_usable() \
				and float(player.get(&"penrose_power")) > tuning.prompt_closeness
			if teach:
				prompt.set_keys(PackedStringArray(["SPACE"]), head + Vector2(42, -4), false, PENROSE_COLOR)
			var pen_row: Dictionary = rows_by_platform.get(roles.get("penrose"), {})
			prompt.caption = String(pen_row.get("prompt", "")) if (teach or standing == roles.get("penrose")) else ""

func _to_hud(world: Vector2) -> Vector2:
	if display != null and is_instance_valid(display) and display.has_method(&"world_to_root"):
		return display.world_to_root(world)
	return Vector2(240, 135)

# ── 보조 ─────────────────────────────────────────────────────────────────
func _set_gun_enabled(on: bool) -> void:
	if gun == null or not is_instance_valid(gun):
		return
	if "auto_input" in gun:
		gun.auto_input = on
	if "show_reticle" in gun:
		gun.show_reticle = on
	if "equipped" in gun:
		gun.equipped = on

func _player_r() -> float:
	return float(player.get(&"r")) if "r" in player else player.global_position.length() / WorldScale.px_per_unit

func _player_theta() -> float:
	return float(player.get(&"theta")) if "theta" in player else PolarMath.to_polar(player.global_position).y

func _player_dead() -> bool:
	return player.get(&"dead") == true

## 두 극좌표(r GDD, θ) 사이 거리(GDD 단위). papa GunMoment._distance_between
static func _polar_distance(a: Vector2, b: Vector2) -> float:
	var dx := 2.0 * a.x * sin((a.y - b.y) * 0.5)
	var dy := a.x - b.x
	return sqrt(dx * dx + dy * dy)

static func _move_toward(it: Vector2, goal: Vector2, step_d: float) -> Vector2:
	var dist := _polar_distance(it, goal)
	var t := step_d / dist if dist > step_d else 1.0
	return Vector2(it.x + (goal.x - it.x) * t, it.y + PolarMath.wrap_angle(goal.y - it.y) * t)
