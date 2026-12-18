extends PanelContainer

## 취소 의도만 발행하며 실제 복귀·정지는 항해 시스템이 결정합니다.
signal travel_cancel_requested

var spaceship: Spaceship
var navigation_system: NavigationSystem
var planets: Array[CsvPlanetData] = []
var departure := Vector2.ZERO
var destination := Vector2.ZERO
var has_route := false
var _extra_destinations: Dictionary = {}

@onready var route: Label = $Margin/Content/Route
@onready var progress: ProgressBar = $Margin/Content/Progress
@onready var status: Label = $Margin/Content/Details/Status
@onready var eta: Label = $Margin/Content/Details/ETA
@onready var coordinates: Label = $Margin/Content/Coordinates
@onready var cancel_button: Button = $Margin/Content/CancelButton

## 항로 표시는 우주선 상태 신호만 구독하고 이동 상태를 변경하지 않습니다.
func setup(ship: Spaceship, known_planets: Array[CsvPlanetData], system: NavigationSystem = null) -> void:
	spaceship = ship
	planets = known_planets
	navigation_system = system
	cancel_button.pressed.connect(func() -> void: travel_cancel_requested.emit())
	spaceship.travel_state_changed.connect(_on_travel_state_changed)
	spaceship.galactic_position_changed.connect(_on_position_changed)
	if navigation_system != null:
		navigation_system.travel_phase_changed.connect(_on_navigation_phase_changed)
	_on_travel_state_changed(spaceship.is_travelling)

func register_destination(point: Vector2, display_name: String) -> void:
	_extra_destinations[point] = display_name
	_refresh()

func _place_name(point: Vector2) -> String:
	if _extra_destinations.has(point):
		return _extra_destinations[point]
	for planet in planets:
		if point.distance_to(planet.galactic_position) <= 0.01:
			return planet.display_name
	return "우주"

func _on_travel_state_changed(travelling: bool) -> void:
	if travelling:
		departure = spaceship.galactic_position
		destination = spaceship.target_position
		has_route = true
	_refresh()

func _on_position_changed(_point: Vector2) -> void:
	_refresh()

func _on_navigation_phase_changed(_phase: int) -> void:
	_refresh()

func _refresh() -> void:
	var point := spaceship.galactic_position
	coordinates.text = "현재 좌표  (%.1f, %.1f)" % [point.x, point.y]
	var session: TravelSession = navigation_system.get_active_session() if navigation_system != null else null
	var travelling := navigation_system.is_travelling() if session != null else spaceship.is_travelling
	cancel_button.visible = travelling and navigation_system != null
	cancel_button.disabled = navigation_system == null or not navigation_system.can_cancel_travel()
	cancel_button.tooltip_text = "출발지로 복귀합니다." if session != null and session.phase == TravelSession.Phase.DEPARTURE_GRACE else "현재 우주 좌표에서 항해를 멈춥니다."
	if session != null and session.phase == TravelSession.Phase.RETURNING:
		cancel_button.tooltip_text = "출발지로 복귀 중입니다."
	if travelling:
		if session != null:
			departure = session.origin
			destination = session.destination
		route.text = "%s → %s" % [_place_name(departure), _place_name(destination)]
		var is_returning := session != null and session.phase == TravelSession.Phase.RETURNING
		var remaining := point.distance_to(departure if is_returning else destination)
		progress.value = 100.0 * session.get_progress() if session != null else 100.0 * (1.0 - remaining / maxf(departure.distance_to(destination), 0.001))
		if is_returning:
			status.text = "● 원래 행성으로 복귀"
		elif session != null and session.phase == TravelSession.Phase.DEPARTURE_GRACE:
			status.text = "● 출발 보호 구간"
		else:
			status.text = "● 항해 중"
		status.modulate = Color("7ee7ff")
		if spaceship.travel_speed > 0.0:
			var seconds := ceili(maxf(0.0, remaining - spaceship.arrival_distance) / spaceship.travel_speed)
			eta.text = "도착까지 %02d:%02d" % [seconds / 60, seconds % 60]
		else:
			eta.text = "도착 시간 계산 대기"
	else:
		var arrived := has_route and point.distance_to(destination) <= 0.01
		route.text = "현재 위치 · %s" % _place_name(point)
		progress.value = 100.0 if arrived else 0.0
		status.text = "● 도착" if arrived else ("● 항해 중지" if has_route else "● 정지")
		status.modulate = Color("b9c6df")
		eta.text = ""
	progress.visible = travelling or (has_route and point.distance_to(destination) <= 0.01)
	route.tooltip_text = route.text
