extends Node

## 디버그 플레이테스트 씬 (scenes/debug/debug.tscn). 본 게임 씬(main.tscn)을 그대로 인스턴스하고
## 조립자의 정상 명령(trigger_ending, read_log, restart_run)과 플레이어의 place_at_polar만 쓴다.
## 저장은 전용 경로 user://debug/progress.json (일반 저장과 분리, DEV_RULES §4).
## 키 (Input Map이 아닌 디버그 전용):
##   F1 정보 표시 켜기/끄기 · F3 월드 일시정지 · 1/2/3/4 엔딩 L2/L4/L5/L3 · L 다음 로그 · F2 순간이동 지점 순환
##   PageUp/PageDown r ±100 (Shift ±1000) · [ / ] θ ∓5° · F9 디버그 저장 지우기
##   F4 튜토리얼 건너뛰기 · F6 BGM DSP 켜기/끄기(원음 바이패스) · F7 DSP 강함/극한
## 위치 프리셋은 gravity_config 값에서 만든다(R_TARGET 하드코딩 금지, GDD §9-1 상향 대응).

const DEBUG_SAVE_PATH := "user://debug/progress.json"
const ENDING_KEYS := {KEY_1: "L2", KEY_2: "L4", KEY_3: "L5", KEY_4: "L3"}

@onready var main: Node = $Main
@onready var info: Label = %Info

var teleports: Array[Vector2] = [] ## (r, θ라디안)
var teleport_index := 0
var log_index := 0
var paused_world := false

func _enter_tree() -> void:
	# 자식(main)의 _ready보다 먼저 저장 경로를 바꾼다.
	SaveService.use_path(DEBUG_SAVE_PATH)

func _ready() -> void:
	var g := GameData.data.gravity
	teleports = preset_positions(g, GameData.data.endings)

## 디버그 순간이동 지점 (r GDD, θ 라디안). 시작, 작용권 바로 안, 중층 가운데, 상층 25/50/85%, 각 엔딩 도달 경계 바로 앞.
static func preset_positions(g: GravityConfig, endings: Array[Dictionary]) -> Array[Vector2]:
	var out: Array[Vector2] = [Vector2(g.r_start, 0.0), Vector2(g.r_ergo - 40.0, 0.0),
		Vector2((g.r_lower_band_end + g.r_middle_band_end) * 0.5, 0.0)]
	for f in [0.25, 0.5, 0.85]:
		out.append(Vector2(lerpf(g.r_middle_band_end, g.r_target, f), 0.0))
	for row in endings:
		out.append(Vector2(row.r - float(row.trigger_radius) - 60.0, deg_to_rad(row.theta_deg)))
	return out

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key: Key = event.physical_keycode
	var player: Node = main.get_node("%Player")
	match key:
		KEY_F1:
			info.visible = not info.visible
		KEY_F3:
			paused_world = not paused_world
			main.get_node("%WorldRoot").process_mode = Node.PROCESS_MODE_DISABLED if paused_world else Node.PROCESS_MODE_INHERIT
		KEY_F2:
			teleport_index = (teleport_index + 1) % teleports.size()
			_place(player, teleports[teleport_index].x, teleports[teleport_index].y)
		KEY_PAGEUP:
			_place(player, player.r + (1000.0 if event.shift_pressed else 100.0), player.theta)
		KEY_PAGEDOWN:
			_place(player, player.r - (1000.0 if event.shift_pressed else 100.0), player.theta)
		KEY_F4:
			main.skip_tutorial()
		KEY_F6:
			AudioManager.dsp_enabled = not AudioManager.dsp_enabled
		KEY_F7:
			AudioManager.dsp_extreme = not AudioManager.dsp_extreme
		KEY_BRACKETLEFT:
			_place(player, player.r, player.theta - deg_to_rad(5.0))
		KEY_BRACKETRIGHT:
			_place(player, player.r, player.theta + deg_to_rad(5.0))
		KEY_L:
			var logs := GameData.data.logs
			main.read_log(StringName(logs[log_index % logs.size()].log_id))
			log_index += 1
		KEY_F9:
			SaveService.delete_save()
		_:
			if ENDING_KEYS.has(key):
				main.trigger_ending(ENDING_KEYS[key])

## 순간이동은 자유 시점에서만 의미가 있다: 튜토리얼 중이면 먼저 건너뛴다.
func _place(player: Node, r: float, theta: float) -> void:
	if main.has_method(&"skip_tutorial"):
		main.skip_tutorial()
	if player.has_method("place_at_polar"):
		player.place_at_polar(r, PolarMath.wrap_angle(theta))

func _process(_delta: float) -> void:
	if not info.visible:
		return
	var player: Node = main.get_node("%Player")
	var window := get_window()
	var errors := GameData.get_errors()
	var lines := PackedStringArray([
		"[DEBUG] F1 숨김 F2 이동 F3 정지 F4 튜토리얼 건너뛰기 1-4 엔딩 L 로그 F6/F7 DSP",
		"FPS %d  physics %d Hz" % [Engine.get_frames_per_second(), Engine.physics_ticks_per_second],
		"창 %s  배율 %s" % [window.size, window.content_scale_factor if window.content_scale_factor != 1.0 else _integer_scale(window)],
		"논리 화면 %s  월드 버퍼 %s" % [Vector2i(get_viewport().get_visible_rect().size), main.get_node("%WorldViewport").size],
		"r %.0f θ %.1f° %s" % [player.r, rad_to_deg(player.theta), GameData.data.gravity.band_for_radius(player.r)],
		"데이터 오류 %d%s" % [errors.size(), ("  " + errors[0]) if not errors.is_empty() else ""],
		"저장 %s" % SaveService.save_path,
		"엔딩 %s" % [SaveService.unlocked_endings.keys()],
		"로그 %d/%d" % [SaveService.read_logs.size(), GameData.data.logs.size()],
		"월드 %s  튜토리얼 %s" % ["정지" if paused_world else "진행", String(main.tutorial.step_name()) if main.is_tutorial_active() else "끝/없음"],
		AudioManager.describe(),
	])
	info.text = "\n".join(lines)

func _integer_scale(window: Window) -> int:
	return maxi(1, mini(window.size.x / 480, window.size.y / 270))
