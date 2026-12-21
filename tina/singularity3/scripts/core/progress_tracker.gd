class_name ProgressTracker
extends Node

## 진행 판정(데이터 기반): 플레이어 고도·각도(EventBus.altitude_changed)를 받아
## 라그랑주 엔딩 도달, 통신 로그 부표 감청, 레이더 L3 해소, R_EH 추락을 판정하고 조립자의 명령을 부른다.
## 물리 규칙이 아니다. 판정 거리·위치는 data/endings.csv, communication_logs.csv, gravity_config.tres에서 온다.

signal ending_reached(lagrange_id: String)
signal buoy_reached(log_id: StringName)
signal horizon_crossed

var data: GameDataSet
var triggered_endings := {} ## 이번 판에서 이미 발동한 엔딩
var read_this_run := {}
var l3_revealed := false
var enabled := true

func setup(game_data: GameDataSet) -> void:
	data = game_data

func reset_run() -> void:
	triggered_endings.clear()
	read_this_run.clear()
	l3_revealed = false

func on_altitude_changed(r: float, theta: float) -> void:
	if not enabled or data == null:
		return
	var position := PolarMath.to_world(r, theta)
	if not l3_revealed and absf(rad_to_deg(PolarMath.wrap_angle(theta))) > data.gravity.l3_reveal_theta_deg:
		l3_revealed = true
		EventBus.l3_revealed.emit()
	for row in data.logs:
		var log_id := StringName(row.log_id)
		if read_this_run.has(log_id):
			continue
		if position.distance_to(PolarMath.to_world(row.r, deg_to_rad(row.theta_deg))) < row.pickup_radius:
			read_this_run[log_id] = true
			buoy_reached.emit(log_id)
	for row in data.endings:
		var lagrange_id := String(row.lagrange_id)
		if triggered_endings.has(lagrange_id):
			continue
		if position.distance_to(PolarMath.to_world(row.r, deg_to_rad(row.theta_deg))) < row.trigger_radius:
			triggered_endings[lagrange_id] = true
			ending_reached.emit(lagrange_id)
			break
	if r < data.gravity.r_event_horizon:
		enabled = false
		horizon_crossed.emit()
