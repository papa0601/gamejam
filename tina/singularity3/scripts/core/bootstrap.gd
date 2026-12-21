extends Node

## 조립자(bootstrap): 시스템 연결을 이 파일 한 곳에서 보이게 한다 (DEV_RULES §3, 키트 bootstrap_memory 패턴).
## 장면 구조 (scenes/main.tscn):
##   Main(Node, 이 스크립트)
##   ├ World (CanvasLayer layer 0, scripts/core/world_display.gd)  ← 월드 광원·빔·코어 PointLight2D는 이 레이어 안에만
##   │  └ WorldView (SubViewportContainer, stretch 끔, 정수 scale) → WorldViewport (SubViewport = 물리 출력/k 정수 배율 사다리, Nearest, 픽셀 스냅)
##   │     └ WorldRoot (Node2D) ─ Background(SpaceBackground CanvasLayer −1) / Platforms / Pickups / Buoys
##   │                            / Player(Body 숨김 = 애니 공급원, AstronautVisual = 표시) / Effects / Camera(zoom 1 고정)
##   └ HUD (CanvasLayer layer 1) → HudRoot (Control, scripts/ui/hud.gd)
## 다음 봇이 붙일 곳은 각 노드의 unique name(%)으로 찾는다. 자세한 것은 scripts/<영역>/README.md.

const PLAYER_SCENE_HOOK := "Player"
const ENDING_MARKER := preload("res://scripts/render/ending_marker.gd")

@onready var world_viewport: SubViewport = %WorldViewport
@onready var world_root: Node2D = %WorldRoot
@onready var platforms_root: Node2D = %Platforms
@onready var pickups_root: Node2D = %Pickups
@onready var buoys_root: Node2D = %Buoys
@onready var effects_root: Node2D = %Effects
@onready var background_root: Node2D = %Background
@onready var player: Node2D = %Player
@onready var camera: Camera2D = %Camera
@onready var hud: Control = %HudRoot
@onready var world_display: WorldDisplay = %World
@onready var space_background: CanvasLayer = %SpaceBackground
@onready var astronaut: Node2D = player.get_node_or_null("AstronautVisual")
@onready var dive_fx: CanvasLayer = background_root.get_node("BlackHole/DiveFx")

const SHELTER_GATE_GROUP := &"shelter_gate_visual"

var progress: ProgressTracker
var platform_field: PlatformField
var gravity_gun: TinaGravityGun
var tutorial: TutorialFlow ## 선형 튜토리얼(GDD §9-2). 끝나면 null이 아니라 active=false로 남는다
var ending_active := false
var _links: Array = [] ## [Signal, Callable] 오토로드 신호 연결 목록
var can_enter_shelter := true ## 마지막 권위 판정(physics → EventBus.shelter_clearance_changed)
var _last_player_position := Vector2.ZERO
var _has_last_player_position := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var data: GameDataSet = GameData.data
	progress = ProgressTracker.new()
	progress.name = "ProgressTracker"
	progress.setup(data)
	add_child(progress)

	# ── 연결표 (오토로드 신호는 _link로 연결해 장면이 내려갈 때 모두 끊는다: R 재시작 시 중복 연결 방지) ──
	_link(EventBus.altitude_changed, progress.on_altitude_changed)
	progress.ending_reached.connect(trigger_ending)
	progress.buoy_reached.connect(read_log)
	progress.horizon_crossed.connect(_on_horizon_crossed)
	_link(EventBus.player_fell_into_horizon, _on_horizon_crossed)
	_link(EventBus.ending_triggered, _on_ending_triggered_save)
	_link(EventBus.log_buoy_read, SaveService.mark_log_read)
	_link(EventBus.altitude_changed, hud.on_altitude_changed)
	_link(EventBus.ending_triggered, hud.on_ending_triggered)
	_link(EventBus.log_buoy_read, hud.on_log_read)
	_link(EventBus.l3_revealed, hud.on_l3_revealed)
	hud.setup(data)
	# 월드 표시(버퍼 크기·정수 배율): 고도(카메라 속도 앞당김 반영) → 요청 크기, 실제 높이 → view_height_changed
	_link(EventBus.altitude_changed, _on_altitude_for_view)
	world_display.world_view_changed.connect(_on_world_view_changed)
	# 쉘터 판정 → 우주인 외곽선 + 쉘터 게이트 표시 (렌더는 판정하지 않는다)
	_link(EventBus.shelter_clearance_changed, _on_shelter_clearance_changed)
	# 다이빙 상태 중계: PlayerBody(physics) → EventBus → AudioManager·셰이더 연출
	if player.has_signal(&"dive_state_changed"):
		player.connect(&"dive_state_changed", _on_player_dive_state_changed)
	if player.has_signal(&"dimensions_changed"):
		player.connect(&"dimensions_changed", _on_player_dimensions_changed)
	get_tree().node_added.connect(_on_node_added)
	_register_gates(world_root)

	_spawn_buoy_markers(data)
	_spawn_ending_markers(data)
	dive_fx.setup(player, camera, world_display)
	# 발판 생태계(physics). 시작 발판이 플레이어 배치보다 먼저 있어야 한다(populate_on_ready → _ready에서 r_start에 채움).
	# 튜토리얼이 켜지면 생태계는 튜토리얼이 끝날 때 채운다(TutorialFlow.finish → 자유 시점).
	var run_tutorial := TutorialFlow.should_run(self)
	platform_field = PlatformField.new()
	platform_field.name = "PlatformField"
	platform_field.populate_on_ready = not run_tutorial
	platform_field.setup(data, platforms_root, pickups_root)
	add_child(platform_field)
	if player is PlayerBody:
		(player as PlayerBody).field = platform_field
	if player.has_method("place_at_polar"):
		player.place_at_polar(data.gravity.r_start, 0.0)
	gravity_gun = TinaGravityGun.new()
	gravity_gun.name = "TinaGravityGun"
	gravity_gun.setup(player, platform_field, world_display)
	effects_root.add_child(gravity_gun)
	if run_tutorial:
		tutorial = TutorialFlow.new()
		tutorial.setup(data, platform_field, player, gravity_gun, pickups_root, hud, world_display)
		add_child(tutorial)
		tutorial.start()
	AudioManager.bind_player(player)
	_emit_view_height()

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	for pair in _links:
		var sig: Signal = pair[0]
		if sig.is_connected(pair[1]):
			sig.disconnect(pair[1])
	_links.clear()

func _link(sig: Signal, callable: Callable) -> void:
	sig.connect(callable)
	_links.append([sig, callable])

func _on_ending_triggered_save(ending_id: StringName, _lagrange_id: String) -> void:
	SaveService.unlock_ending(ending_id)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart"):
		get_viewport().set_input_as_handled()
		restart_run()
func _process(delta: float) -> void:
	_placeholder_camera_follow()
	_feed_flight_state(delta)

# ── 명령 메서드 (디버그 씬도 이 경로만 쓴다) ──────────────────────────────
## 엔딩 발동. lagrange_id = "L2"/"L4"/"L5"/"L3". 이미 엔딩 화면이면 무시.
func trigger_ending(lagrange_id: String) -> void:
	if ending_active:
		return
	var row := GameData.data.get_ending_by_lagrange(lagrange_id)
	if row.is_empty():
		push_error("Bootstrap: 엔딩 데이터 없음 %s" % lagrange_id)
		return
	ending_active = true
	world_root.process_mode = Node.PROCESS_MODE_DISABLED
	EventBus.ending_triggered.emit(StringName(row.ending_id), lagrange_id)

func read_log(log_id: StringName) -> void:
	if GameData.data.get_log(log_id).is_empty():
		push_error("Bootstrap: 로그 데이터 없음 %s" % log_id)
		return
	EventBus.log_buoy_read.emit(log_id)

## 튜토리얼을 건너뛰고 자유 시점으로(디버그 명령). 튜토리얼이 없거나 끝났으면 아무것도 하지 않는다.
func skip_tutorial() -> void:
	if tutorial != null and tutorial.active:
		tutorial.skip()

func is_tutorial_active() -> bool:
	return tutorial != null and tutorial.active

## 처음부터 다시 시작한다(체크포인트 없음). 저장된 엔딩·로그 기록은 유지된다.
func restart_run() -> void:
	EventBus.run_restarted.emit()
	get_tree().reload_current_scene()

func _on_horizon_crossed() -> void:
	if ending_active:
		return
	ending_active = true
	world_root.process_mode = Node.PROCESS_MODE_DISABLED
	dive_fx.fail()
	hud.show_game_over()

# ── 렌더 연결 ─────────────────────────────────────────────────────────────
## 버퍼 단계 판정 반경: PolarCamera가 있으면 속도 앞당김을 반영한 effective_zoom_radius(), 없으면 r.
## 카메라가 altitude_changed를 먼저 구독(카메라 _ready가 bootstrap _ready보다 먼저)하므로 같은 스텝의 r을 쓴다.
## WorldDisplay가 이 반경으로 ZoomSteps.requested_step(camera_config, r, 0, physical_output_size())를 계산한다
## (정수 배율 사다리, DEV_RULES §2). 창 크기 변경은 WorldDisplay가 size_changed에서 다시 계산한다.
func _on_altitude_for_view(r: float, theta: float) -> void:
	var radius := r
	if camera.has_method(&"effective_zoom_radius"):
		radius = camera.effective_zoom_radius()
	world_display.on_altitude_changed(radius, theta)

## 실제 보이는 월드 높이(카메라 zoom 1 → 버퍼 높이)를 알린다.
func _on_world_view_changed(_size: Vector2i, _scale: int, _rect: Rect2i) -> void:
	_emit_view_height()

func _emit_view_height() -> void:
	EventBus.view_height_changed.emit(float(world_display.world_size.y))

## 배경: θ(라디안)와 카메라 기준 화면 속도(논리 px/초). zoom 1이므로 월드 단위 = 논리 px.
func _feed_flight_state(delta: float) -> void:
	if space_background == null or not is_instance_valid(player):
		return
	var velocity := Vector2.ZERO
	if "velocity" in player:
		velocity = player.velocity
	elif _has_last_player_position and delta > 0.0:
		velocity = (player.global_position - _last_player_position) / delta
	_last_player_position = player.global_position
	_has_last_player_position = true
	var theta: float = player.theta if "theta" in player else 0.0
	space_background.set_flight_state(theta, velocity.rotated(-camera.global_rotation))

func _on_shelter_clearance_changed(can_enter: bool) -> void:
	can_enter_shelter = can_enter
	if astronaut != null and astronaut.has_method("set_clearance"):
		astronaut.set_clearance(can_enter)
	_apply_gate_clearance()

func _on_player_dive_state_changed(dive_charge: float, skim_active: bool, skim_left: float) -> void:
	EventBus.dive_state_changed.emit(dive_charge, skim_active, skim_left)

func _on_player_dimensions_changed(_w: float, _h: float, _stretch: float, _compressed: bool) -> void:
	_apply_gate_clearance()

func _apply_gate_clearance() -> void:
	for gate in get_tree().get_nodes_in_group(SHELTER_GATE_GROUP):
		_apply_gate_state(gate)

func _apply_gate_state(gate: ShelterAssembly) -> void:
	var body := player as PlayerBody
	var platform := gate.get_parent() as OrbitPlatform
	if body != null and platform != null:
		gate.set_clearance(body.visible_height() <= platform.shelter_clearance, body.compressed and body.grounded_platform() == platform)
	else:
		gate.set_clearance(can_enter_shelter)

func _on_node_added(node: Node) -> void:
	if node is ShelterAssembly and not node.is_in_group(SHELTER_GATE_GROUP):
		node.add_to_group(SHELTER_GATE_GROUP)
		_apply_gate_state(node)

func _register_gates(node: Node) -> void:
	_on_node_added(node)
	for child in node.get_children():
		_register_gates(child)

# ── 임시 자리 표시 (각 봇이 교체) ────────────────────────────────────────
## physics(카메라)가 scripts/camera/의 스크립트를 Camera 노드에 붙이면 이 함수는 아무것도 하지 않는다.
func _placeholder_camera_follow() -> void:
	if camera.get_script() != null:
		return
	camera.global_position = player.global_position.round()
	camera.rotation = PolarMath.to_polar(player.global_position).y

func _spawn_buoy_markers(data: GameDataSet) -> void:
	for row in data.logs:
		var marker := BuoyMarker.new()
		marker.log_id = StringName(row.log_id)
		marker.name = String(row.log_id)
		marker.position = PolarMath.to_world(WorldScale.to_px(row.r), deg_to_rad(row.theta_deg)).round()
		marker.rotation = deg_to_rad(row.theta_deg)
		buoys_root.add_child(marker)

func _spawn_ending_markers(data: GameDataSet) -> void:
	var goals := Node2D.new()
	goals.name = "EndingGoals"
	world_root.add_child(goals)
	for row in data.endings:
		var marker := ENDING_MARKER.new()
		marker.setup(row)
		goals.add_child(marker)
