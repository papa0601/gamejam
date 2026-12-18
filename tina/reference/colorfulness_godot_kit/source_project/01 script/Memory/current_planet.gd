class_name CurrentPlanet
extends Node2D

## 조립자는 씬 교체 시 NPC 표현을 재연결하고 출발 시 대화 문맥을 취소합니다.
signal planet_view_changed(view: PlanetView)
signal interaction_availability_changed(planet_id: StringName, available: bool)
signal arrival_presented(planet_id: StringName)

## 행성은 항해 상태와 배경의 가감속 신호를 읽어 연출만 수행합니다.
enum Motion { REST, DEPARTING, ARRIVING, STOPPING, HIDDEN }

@export_range(1, 32) var pixel_grid := 4
@export var surface_from_bottom := 248.0
@export var ship_clearance := 32.0

var spaceship: Spaceship
var resting_ship_bottom := Vector2(960, 800)
var planets: Array[CsvPlanetData] = []
var current_planet: CsvPlanetData
var motion := Motion.HIDDEN
var warp := 0.0
var horizontal_offset := 0.0
var transition_offset := 0.0
var transition_warp := 0.0
var planet_view: PlanetView
var interaction_available := false
var _available_planet: StringName
var _pending_arrival: StringName

func _ready() -> void:
	get_viewport().size_changed.connect(_update_layout)

func setup(ship: Spaceship, known_planets: Array[CsvPlanetData], visual: Sprite2D) -> void:
	spaceship = ship
	if is_instance_valid(visual):
		resting_ship_bottom = visual.get_landing_anchor_global()
	planets = known_planets
	_show_planet(_planet_at(ship.galactic_position))
	motion = Motion.REST if current_planet != null else Motion.HIDDEN
	if ship.is_travelling:
		motion = Motion.DEPARTING
	_update_layout()

## 선체 스킨이 변경될 때만 착륙 기준을 다시 읽습니다.
func update_ship_anchor(visual: Sprite2D) -> void:
	resting_ship_bottom = visual.get_landing_anchor_global()
	_update_layout()

func _planet_at(point: Vector2) -> CsvPlanetData:
	for planet in planets:
		if point.distance_to(planet.galactic_position) <= 0.01:
			return planet
	return null

func _show_planet(planet: CsvPlanetData) -> void:
	if current_planet == planet and is_instance_valid(planet_view):
		planet_view.show()
		return
	_set_interaction(false)
	if is_instance_valid(planet_view):
		remove_child(planet_view)
		planet_view.queue_free()
	planet_view = null
	current_planet = planet
	if planet != null and planet.world_scene != null:
		var instance := planet.world_scene.instantiate()
		if instance is PlanetView and instance.is_valid_view():
			planet_view = instance
			planet_view.scale = Vector2.ONE * pixel_grid
			add_child(planet_view)
		else:
			push_warning("유효하지 않은 행성 씬: %s" % planet.planet_id)
			instance.free()
	elif planet != null:
		push_warning("행성 world_scene 누락: %s" % planet.planet_id)
	planet_view_changed.emit(planet_view)

func has_visible_planet() -> bool:
	return is_instance_valid(planet_view) and planet_view.visible

## NavigationSystem의 정상 완료만 예약합니다. 취소 복귀와 저장 복원은 발행하지 않습니다.
func on_travel_completed(destination: Vector2) -> void:
	var planet := _planet_at(destination)
	_pending_arrival = planet.planet_id if planet != null else &""
	_publish_arrival_if_ready()

func _publish_arrival_if_ready() -> void:
	if interaction_available and not _pending_arrival.is_empty() and current_planet.planet_id == _pending_arrival:
		var arrived_id := _pending_arrival
		_pending_arrival = &""
		arrival_presented.emit(arrived_id)

func _set_interaction(available: bool) -> void:
	var id := current_planet.planet_id if current_planet != null else &""
	if interaction_available == available and _available_planet == id:
		return
	if interaction_available and _available_planet != id:
		interaction_availability_changed.emit(_available_planet, false)
	interaction_available = available
	_available_planet = id
	interaction_availability_changed.emit(id, available)

func _on_position_changed(_position: Vector2) -> void:
	if not spaceship.is_travelling and motion == Motion.REST:
		_show_planet(_planet_at(spaceship.galactic_position))
		_update_layout()

func _on_travel_state_changed(travelling: bool) -> void:
	if travelling:
		_pending_arrival = &""
		_set_interaction(false)
		# 빠른 재출발도 현재 보이는 위치에서 이어가며 스프라이트를 순간 이동시키지 않습니다.
		motion = Motion.DEPARTING if has_visible_planet() else Motion.HIDDEN
		return
	var arrived := _planet_at(spaceship.galactic_position)
	transition_warp = warp
	if arrived != null:
		if current_planet != arrived or not has_visible_planet():
			_show_planet(arrived)
			horizontal_offset = _offscreen_distance()
		transition_offset = horizontal_offset
		motion = Motion.ARRIVING
	else:
		transition_offset = horizontal_offset
		motion = Motion.STOPPING if has_visible_planet() else Motion.HIDDEN
	if warp <= 0.0:
		_finish_transition()
	_update_layout()

## 배경과 같은 속도·감속 곡선으로 이동합니다. 화면상 항해 방향은 +X, 배경 흐름은 -X입니다.
func on_warp_motion(visual_progress: float, scroll_distance: float) -> void:
	warp = visual_progress
	match motion:
		Motion.DEPARTING:
			horizontal_offset -= scroll_distance
			if horizontal_offset <= -_offscreen_distance():
				planet_view.hide()
				motion = Motion.HIDDEN
		Motion.ARRIVING:
			horizontal_offset = transition_offset * clampf(warp / maxf(transition_warp, 0.001), 0.0, 1.0)
			if warp <= 0.0:
				_finish_transition()
		Motion.STOPPING:
			var fraction := 1.0 - clampf(warp / maxf(transition_warp, 0.001), 0.0, 1.0)
			horizontal_offset = lerpf(transition_offset, -_offscreen_distance(), fraction)
			if warp <= 0.0:
				_finish_transition()
	_update_layout()

func _finish_transition() -> void:
	if motion == Motion.ARRIVING:
		horizontal_offset = 0.0
		motion = Motion.REST
	elif motion == Motion.STOPPING:
		_show_planet(null)
		motion = Motion.HIDDEN

## 향후 착륙 애니메이션이 사용할 행성 상단의 씬 좌표입니다.
func get_landing_position() -> Vector2:
	var center_x := resting_ship_bottom.x
	var surface_y := get_viewport_rect().size.y - surface_from_bottom
	surface_y = maxf(surface_y, resting_ship_bottom.y + ship_clearance)
	return Vector2(center_x + horizontal_offset, surface_y).snapped(Vector2.ONE * pixel_grid)

func _offscreen_distance() -> float:
	if not is_instance_valid(planet_view):
		return get_viewport_rect().size.x
	var anchor := planet_view.get_landing_anchor()
	var top := anchor.y - get_landing_position().y / pixel_grid
	var bottom := top + get_viewport_rect().size.y / pixel_grid
	var bounds := planet_view.get_visible_horizontal_bounds(top, bottom)
	return maxf(resting_ship_bottom.x + (bounds.y - anchor.x) * pixel_grid, get_viewport_rect().size.x - resting_ship_bottom.x + (anchor.x - bounds.x) * pixel_grid) + pixel_grid

func _update_layout() -> void:
	if is_instance_valid(planet_view):
		planet_view.position = (get_landing_position() - planet_view.get_landing_anchor() * pixel_grid).snapped(Vector2.ONE * pixel_grid)
	_set_interaction(has_visible_planet() and motion == Motion.REST and spaceship != null and not spaceship.is_travelling and _planet_at(spaceship.galactic_position) == current_planet)
	_publish_arrival_if_ready()
