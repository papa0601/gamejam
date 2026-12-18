class_name CsvMap
extends Node2D

signal planet_arrived(planet: CsvPlanetData)
signal travel_requested(planet: CsvPlanetData)
signal travel_stop_requested
signal facility_travel_requested
signal facility_collect_requested
signal facility_upgrade_requested(index: int)
signal detector_toggle_requested

const PLANET_MARKER := preload("res://01 script/Memory/csv_planet_marker.gd")
const DEFAULT_GALAXY_BOUNDS := Rect2(-520, -348, 1056, 912)
const UI_GRID := 4.0
const MAP_PIXELS_PER_UNIT := 4.5
const MAP_PADDING := 144.0

@export var planet_catalog: PlanetCatalog = preload("res://03 data/planets/catalog.tres")

var planets: Array[CsvPlanetData] = []
var spaceship: Spaceship
var memory_system: MemorySystem
var navigation_system: NavigationSystem
var selected_planet: CsvPlanetData
var travelling_to: CsvPlanetData
var planet_markers: Array[CsvPlanetMarker] = []
var current_position_marker: TextureRect
var grid_material: ShaderMaterial
var galaxy_bounds := DEFAULT_GALAXY_BOUNDS
var drag_gesture := MapDragGesture.new()
var drag_armed_marker: CsvPlanetMarker
var last_ship_position := Vector2.ZERO
var ship_visual_offset := Vector2.ZERO
var _encounters: Node
var _facility: Node
var _facility_selected := false
var _facility_armed := false
var _facility_marker: Label
var _detector_button: Button
var _facility_parts: OptionButton
var _facility_upgrade: Button

@onready var position_label: Label = $Canvas/Panel/Margin/VBox/PositionLabel
@onready var selection_label: Label = $Canvas/Panel/Margin/VBox/SelectionLabel
@onready var travel_button: Button = $Canvas/Panel/Margin/VBox/TravelButton
@onready var stop_button: Button = $Canvas/Panel/Margin/VBox/StopButton
@onready var marker_container: Control = $Canvas/Scroll/PlanetMarkers
@onready var scroll: ScrollContainer = $Canvas/Scroll

func _ready() -> void:
	if planet_catalog != null and planet_catalog.is_valid_definition():
		planets.assign(planet_catalog.planets)
	else:
		push_error("행성 카탈로그가 유효하지 않습니다.")
	visible = false
	get_viewport().size_changed.connect(_resize_canvas)
	_resize_canvas()
	selection_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	selection_label.max_lines_visible = 5
	selection_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	travel_button.pressed.connect(_on_travel_pressed)
	stop_button.pressed.connect(func() -> void: travel_stop_requested.emit())
	$Canvas/Panel/Margin/VBox/CloseButton.pressed.connect(close_map)
	$Canvas/Panel/Margin/VBox/CenterButton.pressed.connect(center_on_ship)
	scroll.get_h_scroll_bar().value_changed.connect(_snap_horizontal_scroll)
	scroll.get_v_scroll_bar().value_changed.connect(_snap_vertical_scroll)
	scroll.resized.connect(_on_map_resized)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	grid_material = ShaderMaterial.new()
	grid_material.shader = preload("res://02 sprite/UI/map/map_grid.gdshader")
	grid_material.set_shader_parameter("grid_texture", preload("res://02 sprite/UI/map/map_check.png"))
	scroll.material = grid_material
	scroll.draw.connect(_draw_grid)
	marker_container.custom_minimum_size = galaxy_bounds.size * MAP_PIXELS_PER_UNIT + Vector2.ONE * MAP_PADDING * 2.0
	_create_planet_markers()
	_create_current_position_marker()
	queue_redraw()

func bind(travelling_spaceship: Spaceship, system: MemorySystem) -> void:
	spaceship = travelling_spaceship
	last_ship_position = spaceship.galactic_position
	memory_system = system
	spaceship.galactic_position_changed.connect(_on_galactic_position_changed)
	spaceship.travel_state_changed.connect(_on_travel_state_changed)
	memory_system.memory_detection_changed.connect(_on_memory_detection_changed)
	memory_system.planet_navigation_changed.connect(_on_planet_navigation_changed)
	refresh_ui()

## 메모리 시스템의 탐지 신호를 구독해 행성 마커 표시를 갱신합니다.
func bind_memory_system(system: MemorySystem) -> void:
	if memory_system == system:
		_refresh_memory_detection_markers()
		return
	memory_system = system
	memory_system.memory_detection_changed.connect(_on_memory_detection_changed)
	memory_system.planet_navigation_changed.connect(_on_planet_navigation_changed)
	_refresh_memory_detection_markers()

## 지도는 항해 시스템을 읽기 전용으로 조회해 비용과 출발 가능 상태만 표시합니다.
func bind_navigation_system(system: NavigationSystem) -> void:
	navigation_system = system
	galaxy_bounds = navigation_system.get_galaxy_bounds()
	navigation_system.travel_rejected.connect(func(_destination: Vector2, _fuel_cost: int) -> void: refresh_ui())
	navigation_system.travel_started.connect(_on_travel_started)
	navigation_system.travel_destination_changed.connect(_on_travel_destination_changed)
	navigation_system.travel_phase_changed.connect(func(_phase: int) -> void: refresh_ui())
	navigation_system.player_state.ether_changed.connect(func(_current, _capacity) -> void: refresh_ui())
	marker_container.custom_minimum_size = galaxy_bounds.size * MAP_PIXELS_PER_UNIT + Vector2.ONE * MAP_PADDING * 2.0
	_reposition_planet_markers()

## 기존 지도 콘텐츠의 좌표계에서 탐지 원을 표시합니다.
func bind_encounters(system: Node) -> void:
	_encounters = system
	system.signals_changed.connect(marker_container.queue_redraw)
	system.detector_changed.connect(_refresh_detector)
	marker_container.draw.connect(_draw_encounter_signals)
	_detector_button = _add_map_button("DetectorToggle")
	_detector_button.pressed.connect(func() -> void: detector_toggle_requested.emit())
	_refresh_detector()
	marker_container.queue_redraw()

func _add_map_button(node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	selection_label.get_parent().add_child(button)
	selection_label.get_parent().move_child(button, selection_label.get_index())
	return button

func _refresh_detector() -> void:
	_detector_button.visible = _encounters.detector_unlocked
	_detector_button.text = "탐지기 %s · %d/초" % ["켜짐" if _encounters.detector_active else "꺼짐", _encounters.config.detector_ether_per_second]
	_detector_button.tooltip_text = "작동 중 에테르를 소비합니다."
	marker_container.queue_redraw()

func bind_facility(facility: Node) -> void:
	_facility = facility
	_facility_marker = Label.new()
	_facility_marker.text = "◆ 정수 시설"
	_facility_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_facility_marker.custom_minimum_size = Vector2(112, 32)
	_facility_marker.position = (galactic_to_screen(facility.config.position) - Vector2(56, 16)).snapped(Vector2.ONE * UI_GRID)
	marker_container.add_child(_facility_marker)
	_facility_parts = OptionButton.new()
	selection_label.get_parent().add_child(_facility_parts)
	selection_label.get_parent().move_child(_facility_parts, travel_button.get_index() + 1)
	for part: Dictionary in facility.parts:
		_facility_parts.add_item(part.label)
	_facility_parts.item_selected.connect(func(_index: int) -> void: refresh_ui())
	_facility_upgrade = _add_map_button("FacilityUpgrade")
	_facility_upgrade.pressed.connect(func() -> void: facility_upgrade_requested.emit(_facility_parts.selected))
	facility.changed.connect(refresh_ui)
	refresh_ui()

func _refresh_facility(travelling: bool) -> void:
	_facility_marker.visible = _facility.unlocked
	var docked: bool = _facility.is_docked()
	_facility_parts.visible = _facility_selected and docked
	_facility_upgrade.visible = _facility_parts.visible and _facility_parts.selected >= 0
	if not _facility_selected or not _facility.unlocked:
		return
	var point: Vector2 = _facility.config.position
	selection_label.text = "별빛 정수 시설\n저장 %s / %s\n생산 %s / %d분" % [EconomyFormat.number(_facility.stored), EconomyFormat.number(_facility.capacity()), EconomyFormat.number(_facility.production()), roundi(_facility.config.production_period / 60.0)]
	if docked:
		travel_button.text = "별빛 정수 수령"
		travel_button.disabled = _facility.stored <= 0
		travel_button.tooltip_text = ""
		if _facility_upgrade.visible:
			var part: Dictionary = _facility.parts[_facility_parts.selected]
			var cost: int = _facility.upgrade_cost(part)
			var current: int = navigation_system.player_state.get_encounter_material(part.material)
			var level: int = _facility.level(part)
			var maxed := level >= int(part.max_level)
			_facility_upgrade.disabled = maxed or current < cost
			_facility_upgrade.text = "레벨 %d · %s" % [level, "최대" if maxed else "강화"]
			selection_label.text += "\n소재 %s · %d / %d" % [part.material.to_upper(), current, cost]
	else:
		selection_label.text += "\n연료 %s" % EconomyFormat.number(navigation_system.get_fuel_cost(spaceship.galactic_position, point))
		travel_button.text = "시설로 항로 변경" if travelling else "시설로 항해"
		var can_travel := navigation_system.can_change_destination(point) if travelling else navigation_system.can_start_travel(point)
		travel_button.disabled = not can_travel
		travel_button.tooltip_text = "" if can_travel else "현재 시설로 항해할 수 없습니다."

func _draw_encounter_signals() -> void:
	if spaceship == null:
		return
	for point: Vector2 in _encounters.detected_positions(spaceship.galactic_position):
		var center := galactic_to_screen(point).snapped(Vector2.ONE * UI_GRID)
		for y in range(-3, 4):
			for x in range(-3, 4):
				var distance_squared := x * x + y * y
				if distance_squared >= 5 and distance_squared <= 11:
					var pixel := center + Vector2(x, y) * UI_GRID
					marker_container.draw_rect(Rect2(pixel, Vector2.ONE * UI_GRID), Color("#8fffe9"))

func open_map() -> void:
	visible = true
	if _facility != null and _facility.is_docked():
		_facility_selected = true
		selected_planet = null
	refresh_ui()
	center_on_ship.call_deferred()
	queue_redraw()

func close_map() -> void:
	visible = false
	selected_planet = null
	_facility_selected = false
	_on_pointer_released(Vector2.ZERO)
	for marker in planet_markers:
		marker.set_selected(false)
	refresh_ui()

## 지도 콘텐츠 좌표를 사용해 현재 우주선 주변으로 스크롤합니다.
func center_on_ship() -> void:
	if not is_instance_valid(spaceship):
		return
	var target := galactic_to_screen(spaceship.galactic_position) - scroll.size * 0.5
	scroll.scroll_horizontal = int(snappedf(target.x, UI_GRID))
	scroll.scroll_vertical = int(snappedf(target.y, UI_GRID))

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_pointer_pressed(event.position)
		else:
			_on_pointer_released(event.position)
	elif event is InputEventMouseMotion and drag_gesture.tracking:
		_on_pointer_moved(event.position)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT] and scroll.get_global_rect().has_point(event.position):
		get_viewport().set_input_as_handled()

func _on_pointer_pressed(pointer: Vector2) -> void:
	if $Canvas/Panel.get_global_rect().has_point(pointer):
		return
	if not scroll.get_global_rect().has_point(pointer):
		return
	drag_gesture.begin(pointer, Vector2(scroll.scroll_horizontal, scroll.scroll_vertical))
	drag_armed_marker = _find_marker_at(pointer)
	_facility_armed = is_instance_valid(_facility_marker) and _facility_marker.visible and _facility_marker.get_global_rect().has_point(pointer)

func _on_pointer_moved(pointer: Vector2) -> void:
	if drag_gesture.move(pointer) and drag_armed_marker != null:
		drag_armed_marker.disabled = true
	if drag_gesture.dragging:
		_apply_drag_offset(pointer)

func _apply_drag_offset(pointer: Vector2) -> void:
	var raw := MapDragGesture.raw_offset(drag_gesture.press_scroll_offset, drag_gesture.press_pointer, pointer)
	var max_scroll := Vector2(scroll.get_h_scroll_bar().max_value - scroll.size.x, scroll.get_v_scroll_bar().max_value - scroll.size.y)
	var offset := MapDragGesture.clamp_then_snap(raw, max_scroll, UI_GRID)
	scroll.scroll_horizontal = int(offset.x)
	scroll.scroll_vertical = int(offset.y)

func _on_pointer_released(pointer: Vector2) -> void:
	if _facility_armed and not drag_gesture.dragging and _facility_marker.get_global_rect().has_point(pointer):
		selected_planet = null
		_facility_selected = true
		refresh_ui()
		get_viewport().set_input_as_handled()
	_facility_armed = false
	drag_gesture.end()
	if is_instance_valid(drag_armed_marker):
		drag_armed_marker.set_navigation_unlocked(drag_armed_marker.navigation_unlocked)
	drag_armed_marker = null

func _find_marker_at(pointer: Vector2) -> CsvPlanetMarker:
	for marker in planet_markers:
		if marker.visible and marker.get_global_rect().has_point(pointer):
			return marker
	return null

func _snap_horizontal_scroll(value: float) -> void:
	scroll.get_h_scroll_bar().set_value_no_signal(snappedf(value, UI_GRID))
	scroll.queue_redraw()

func _snap_vertical_scroll(value: float) -> void:
	scroll.get_v_scroll_bar().set_value_no_signal(snappedf(value, UI_GRID))
	scroll.queue_redraw()

func _draw_grid() -> void:
	grid_material.set_shader_parameter("viewport_size", scroll.size)
	grid_material.set_shader_parameter("scroll_offset", Vector2(scroll.scroll_horizontal, scroll.scroll_vertical))
	scroll.draw_rect(Rect2(Vector2.ZERO, scroll.size), Color.WHITE)

func _on_map_resized() -> void:
	scroll.queue_redraw()
	queue_redraw()

func _resize_canvas() -> void:
	$Canvas.size = get_viewport_rect().size.snapped(Vector2.ONE * UI_GRID)
	queue_redraw()

func _on_travel_started(_destination: Vector2, _fuel_cost: int) -> void:
	close_map()
	refresh_ui()

func _on_travel_destination_changed(_destination: Vector2, _fuel_cost: int) -> void:
	close_map()
	refresh_ui()

func _create_planet_markers() -> void:
	for planet in planets:
		var marker := PLANET_MARKER.new() as CsvPlanetMarker
		marker.setup(planet, galactic_to_screen(planet.galactic_position))
		marker.planet_selected.connect(_on_planet_selected)
		marker_container.add_child(marker)
		planet_markers.append(marker)
		marker.set_navigation_unlocked(false)

func _on_planet_selected(planet: CsvPlanetData) -> void:
	if memory_system == null or not memory_system.is_planet_navigation_unlocked(planet):
		return
	selected_planet = planet
	_facility_selected = false
	refresh_ui()

func galactic_to_screen(galactic_position: Vector2) -> Vector2:
	var relative := (galactic_position - galaxy_bounds.position) / galaxy_bounds.size
	var map_rect := get_map_rect()
	return map_rect.position + relative * map_rect.size

func get_map_rect() -> Rect2:
	return Rect2(Vector2.ONE * MAP_PADDING, galaxy_bounds.size * MAP_PIXELS_PER_UNIT)

func _create_current_position_marker() -> void:
	current_position_marker = TextureRect.new()
	current_position_marker.texture = preload("res://02 sprite/UI/map/ship_marker.png")
	current_position_marker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	current_position_marker.size = Vector2(72, 72)
	current_position_marker.pivot_offset = current_position_marker.size * 0.5
	current_position_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	current_position_marker.z_index = 2
	current_position_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker_container.add_child(current_position_marker)
	# 투명 여백을 제외한 행성 외곽 원과 우주선 중심 사이에 8px 여유를 둡니다.
	if not planet_markers.is_empty():
		var marker := planet_markers[0]
		var preview := marker.get_child(0) as TextureRect
		var used := Rect2(preview.texture.get_image().get_used_rect())
		var texture_scale := preview.size / preview.texture.get_size()
		var circle_center := preview.position + used.get_center() * texture_scale
		var circle_radius := minf(used.size.x * texture_scale.x, used.size.y * texture_scale.y) * 0.5
		var center_offset := Vector2.ONE.normalized() * (circle_radius + 8.0 + current_position_marker.size.x * 0.5)
		ship_visual_offset = circle_center - marker.custom_minimum_size * 0.5 + center_offset - current_position_marker.size * 0.5
	_update_current_position_marker()

func _reposition_planet_markers() -> void:
	for marker in planet_markers:
		marker.position = (galactic_to_screen(marker.planet.galactic_position) - marker.custom_minimum_size * 0.5).snapped(Vector2.ONE * UI_GRID)
	_update_current_position_marker()

func _update_current_position_marker() -> void:
	if is_instance_valid(spaceship) and is_instance_valid(current_position_marker):
		current_position_marker.position = (galactic_to_screen(spaceship.galactic_position) + ship_visual_offset).snapped(Vector2.ONE * UI_GRID)

func refresh_ui() -> void:
	if not is_instance_valid(spaceship):
		return
	if selected_planet != null and not memory_system.is_planet_navigation_unlocked(selected_planet):
		selected_planet = null
	position_label.text = "현재 좌표\n(%.1f, %.1f)" % [spaceship.galactic_position.x, spaceship.galactic_position.y]
	if selected_planet:
		var fuel_cost := navigation_system.get_fuel_cost(spaceship.galactic_position, selected_planet.galactic_position) if navigation_system != null else 0
		selection_label.text = "%s\n%s\n(%.1f, %.1f)\n연료 %s · 보유 %s" % [selected_planet.display_name, selected_planet.description, selected_planet.galactic_position.x, selected_planet.galactic_position.y, EconomyFormat.number(fuel_cost), EconomyFormat.number(player_ether())]
	else:
		selection_label.text = "행성을 선택하세요"
	var travelling := navigation_system != null and navigation_system.is_travelling()
	var navigation_unlocked := selected_planet != null and memory_system.is_planet_navigation_unlocked(selected_planet)
	var has_fuel := selected_planet != null and navigation_system != null and (navigation_system.can_change_destination(selected_planet.galactic_position) if travelling else navigation_system.can_start_travel(selected_planet.galactic_position))
	travel_button.visible = true
	travel_button.text = "항로 변경" if travelling else "항해 시작"
	if travelling:
		travel_button.disabled = selected_planet == null or not navigation_unlocked or not has_fuel
		travel_button.tooltip_text = "새 목적지까지 필요한 에테르가 부족합니다." if selected_planet != null and not has_fuel else ""
	else:
		travel_button.disabled = selected_planet == null or not navigation_unlocked or not has_fuel
		travel_button.tooltip_text = "에테르가 부족합니다." if navigation_unlocked and selected_planet != null and not has_fuel else ""
	stop_button.visible = false
	stop_button.disabled = true
	_update_current_position_marker()
	for marker in planet_markers:
		marker.set_selected(marker.planet == selected_planet)
		marker.set_navigation_unlocked(memory_system.is_planet_navigation_unlocked(marker.planet))
	_refresh_memory_detection_markers()
	if _facility != null:
		_refresh_facility(travelling)

func _on_travel_pressed() -> void:
	if _facility_selected and _facility != null and _facility.unlocked:
		if _facility.is_docked():
			facility_collect_requested.emit()
		else:
			facility_travel_requested.emit()
		return
	if selected_planet == null or not is_instance_valid(spaceship) or navigation_system == null or not memory_system.is_planet_navigation_unlocked(selected_planet):
		return
	var can_travel := navigation_system.can_change_destination(selected_planet.galactic_position) if navigation_system.is_travelling() else navigation_system.can_start_travel(selected_planet.galactic_position)
	if not can_travel:
		return
	travelling_to = selected_planet
	travel_requested.emit(selected_planet)
	refresh_ui()

func player_ether():
	return navigation_system.player_state.ether if navigation_system != null and navigation_system.player_state != null else 0

func _on_galactic_position_changed(new_position: Vector2) -> void:
	if _encounters != null:
		marker_container.queue_redraw()
	var movement := new_position - last_ship_position
	if spaceship.is_travelling and not movement.is_zero_approx():
		current_position_marker.rotation = movement.angle() + PI * 0.5
	last_ship_position = new_position
	_update_current_position_marker()
	refresh_ui()

func _on_travel_state_changed(is_travelling: bool) -> void:
	if not is_travelling and travelling_to != null and spaceship.galactic_position.distance_to(travelling_to.galactic_position) <= spaceship.arrival_distance:
		planet_arrived.emit(travelling_to)
		travelling_to = null
	refresh_ui()

## 메모리 탐지 상태가 바뀐 행성의 마커에 즉시 획득 가능 상태를 보여 줍니다.
func _on_memory_detection_changed(_planet: CsvPlanetData, _detected_kind: String) -> void:
	_refresh_memory_detection_markers()

func _on_planet_navigation_changed(_planet: CsvPlanetData, _unlocked: bool) -> void:
	refresh_ui()

## 모든 지도 행성 마커에 현재 탐지 가능한 조각/파편 상태를 반영합니다.
func _refresh_memory_detection_markers() -> void:
	if memory_system == null:
		return
	for marker in planet_markers:
		marker.set_navigation_unlocked(memory_system.is_planet_navigation_unlocked(marker.planet))
		marker.set_memory_detection(memory_system.get_detected_memory_kind(marker.planet))

func _draw() -> void:
	if visible:
		var map_rect := get_viewport_rect()
		draw_rect(map_rect, Color("10182b"), true)
		draw_rect(map_rect, Color("6688b8"), false, 2.0)
