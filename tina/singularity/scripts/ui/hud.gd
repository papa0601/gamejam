extends Control

## HUD (CanvasLayer 1). 도메인 신호만 구독하고 상태를 직접 바꾸지 않는다.
## 논리 480×270 기준 배치. 글꼴은 프로젝트 Theme(Mona10x12, 12px) 하나만 쓴다.

@onready var altitude_label: Label = %AltitudeLabel
@onready var log_count_label: Label = %LogCountLabel
@onready var radar: Control = %Radar
@onready var log_popup: PanelContainer = %LogPopup
@onready var log_title: Label = %LogTitle
@onready var log_text: Label = %LogText
@onready var ending_panel: PanelContainer = %EndingPanel
@onready var ending_tag: Label = %EndingTag
@onready var ending_title: Label = %EndingTitle
@onready var ending_body: Label = %EndingBody
@onready var beam_energy_bar: ProgressBar = %BeamEnergyBar
@onready var beam_energy_label: Label = %BeamEnergyLabel

const LOG_POPUP_SECONDS := 6.0
const ENERGY_COLOR := Color("#67e8f9")
const OVERHEATED_COLOR := Color("#fb7185")

var data: GameDataSet
var logs_read_this_run := {}
var popup_timer := 0.0

func setup(game_data: GameDataSet) -> void:
	data = game_data
	radar.setup(game_data)
	log_popup.hide()
	ending_panel.hide()
	_update_log_count()

func _process(delta: float) -> void:
	if popup_timer > 0.0:
		popup_timer -= delta
		if popup_timer <= 0.0:
			log_popup.hide()

func on_altitude_changed(r: float, theta: float) -> void:
	var band := String(data.gravity.band_for_radius(r)) if data != null else "?"
	altitude_label.text = "r %d  θ %d°  %s" % [roundi(r), roundi(rad_to_deg(PolarMath.wrap_angle(theta))), band]
	radar.set_player_polar(r, theta)

func on_log_read(log_id: StringName) -> void:
	var row := data.get_log(log_id)
	logs_read_this_run[log_id] = true
	log_title.text = String(row.get("title", log_id))
	log_text.text = String(row.get("text", ""))
	log_popup.show()
	popup_timer = LOG_POPUP_SECONDS
	_update_log_count()

func on_l3_revealed() -> void:
	radar.reveal_l3()

func on_beam_energy_changed(energy: float, capacity: float, overheated: bool) -> void:
	beam_energy_bar.max_value = capacity
	beam_energy_bar.value = energy
	beam_energy_bar.modulate = OVERHEATED_COLOR if overheated else ENERGY_COLOR
	beam_energy_label.text = "BEAM HOT" if overheated else "BEAM %d%%" % roundi(100.0 * energy / capacity)

func on_ending_triggered(ending_id: StringName, _lagrange_id: String) -> void:
	var row := data.get_ending(ending_id)
	ending_tag.text = String(row.get("tag", ""))
	ending_tag.modulate = Color(String(row.get("color", "#ffffff")))
	ending_title.text = String(row.get("title", ""))
	ending_body.text = String(row.get("body", "")) + "\n\n[R] 처음부터 다시"
	log_popup.hide()
	ending_panel.show()

func show_game_over() -> void:
	ending_tag.text = "EVENT HORIZON CROSSED"
	ending_tag.modulate = Color("#fb7185")
	ending_title.text = "사건의 지평선 추락"
	ending_body.text = "극단적 조석력에 의해 슈트와 통신 신호가 사건의 지평선 너머로 소실되었습니다.\n\n[R] 처음부터 다시"
	ending_panel.show()

func _update_log_count() -> void:
	var total := data.logs.size() if data != null else 0
	log_count_label.text = "LOG %d/%d" % [logs_read_this_run.size(), total]
