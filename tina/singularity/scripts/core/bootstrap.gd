extends Node

## 조립자(bootstrap): 시스템 연결을 이 파일 한 곳에서 보이게 한다 (DEV_RULES §3, 키트 bootstrap_memory 패턴).
## 장면 구조 (scenes/main.tscn):
##   Main(Node, 이 스크립트)
##   ├ World (CanvasLayer layer 0)  ← 월드 광원·빔·코어 PointLight2D는 이 레이어 안에만
##   │  └ WorldView (SubViewportContainer, stretch) → WorldViewport (SubViewport, 논리 해상도, Nearest, 픽셀 스냅)
##   │     └ WorldRoot (Node2D) ─ Background / Platforms / Pickups / Buoys / Player / Effects / Camera
##   └ HUD (CanvasLayer layer 1) → HudRoot (Control, scripts/ui/hud.gd)
## 다음 봇이 붙일 곳은 각 노드의 unique name(%)으로 찾는다. 자세한 것은 scripts/<영역>/README.md.

const PLAYER_SCENE_HOOK := "Player"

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

var progress: ProgressTracker
var ending_active := false
var _links: Array = [] ## [Signal, Callable] 오토로드 신호 연결 목록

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

	_spawn_buoy_markers(data)
	if player.has_method("place_at_polar"):
		player.place_at_polar(data.gravity.r_start, 0.0)

func _exit_tree() -> void:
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
		restart_run()
		get_viewport().set_input_as_handled()

func _process(_delta: float) -> void:
	_placeholder_camera_follow()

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

## 처음부터 다시 시작한다(체크포인트 없음). 저장된 엔딩·로그 기록은 유지된다.
func restart_run() -> void:
	EventBus.run_restarted.emit()
	get_tree().reload_current_scene()

func _on_horizon_crossed() -> void:
	if ending_active:
		return
	ending_active = true
	world_root.process_mode = Node.PROCESS_MODE_DISABLED
	hud.show_game_over()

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
		marker.position = PolarMath.to_world(row.r, deg_to_rad(row.theta_deg)).round()
		marker.rotation = deg_to_rad(row.theta_deg)
		buoys_root.add_child(marker)
