extends Node

const EssenceFacility = preload("res://01 script/Core/essence_facility.gd")

var debug_save_path := "user://debug_autosave.json"

@onready var _main := $Main
@onready var _panel := $DebugPlaytestPanel
@onready var _memory: MemorySystem = $Main/MemorySystem
@onready var _player: PlayerState = $Main/PlayerState
@onready var _save: SaveSystem = $Main/SaveSystem
@onready var _ship: Spaceship = $Main/Spaceship
@onready var _navigation: NavigationSystem = $Main/NavigationSystem
@onready var _parts: SpaceshipPartsSystem = $Main/SpaceshipPartsSystem
@onready var _facility: EssenceFacility = $Main/EssenceFacility

func _enter_tree() -> void:
	# Main이 저장을 읽기 전에 디버그 전용 경로를 설정합니다.
	$Main/SaveSystem.save_path = debug_save_path

func _ready() -> void:
	if not OS.is_debug_build():
		_panel.queue_free()
		return
	_save.process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.toggled.connect(_set_panel_open)
	_panel.route_requested.connect(_open_route)
	_panel.exploration_requested.connect(_finish_exploration)
	_panel.restoration_requested.connect(_restore_memory)
	_panel.credit_requested.connect(_credit_currency)
	_panel.part_level_requested.connect(_set_part_level)
	_panel.set_open(true)

func _set_panel_open(open: bool) -> void:
	_main.process_mode = Node.PROCESS_MODE_DISABLED if open else Node.PROCESS_MODE_INHERIT
	if open:
		_refresh_panel()

func _refresh_panel() -> void:
	var locked: Array[CsvPlanetData] = []
	for planet in _memory.planet_order:
		if not _memory.is_planet_navigation_unlocked(planet):
			locked.append(planet)
	var exploration := "행성에 도착하면 탐사를 완료할 수 있습니다."
	var can_explore := false
	if _is_at_current_planet():
		var planet := _memory.current_planet
		var kind := _memory.get_detected_memory_kind(planet)
		can_explore = not kind.is_empty()
		match kind:
			"faded":
				exploration = "%s · 빛바랜 기억 탐지" % planet.display_name
			"fragment":
				exploration = "%s · 기억 파편 탐지" % planet.display_name
			_:
				exploration = "%s · 탐지된 기억 없음" % planet.display_name
	_panel.show_state(locked, _memory.inventory, exploration, can_explore)
	_refresh_parts()

func _refresh_parts() -> void:
	var options: Array[Dictionary] = []
	for part in _parts.get_definitions():
		options.append({
			"kind": "ship", "id": part.part_id, "label": part.display_name,
			"level": _parts.get_level(part.part_id), "max_level": _parts.get_effective_max_level(part),
		})
	for part in _facility.parts:
		options.append({
			"kind": "facility", "id": StringName(part.id), "label": "시설 · %s" % part.label,
			"level": _facility.level(part), "max_level": int(part.max_level),
		})
	_panel.show_parts(options)

func _set_part_level(kind: String, id: StringName, label: String, level: int) -> void:
	var reason := _facility.debug_set_part_level(id, level) if kind == "facility" else _parts.debug_set_level(id, level)
	if not reason.is_empty():
		_panel.show_result(reason)
		return
	_panel.show_result("%s · Lv.%d 설정" % [label, level])
	_refresh_parts()

func _is_at_current_planet() -> bool:
	var planet := _memory.current_planet
	return planet != null and not _navigation.is_travelling() and _ship.galactic_position.distance_to(planet.galactic_position) <= _ship.arrival_distance

func _open_route(planet: CsvPlanetData) -> void:
	if planet == null:
		return
	var opened := _memory.debug_open_route(planet)
	_panel.show_result("%s 항로 개방" % planet.display_name if opened else "대상 항로의 선행 기억을 확인할 수 없습니다.")
	_refresh_panel()

func _finish_exploration() -> void:
	var completed := _is_at_current_planet() and _memory.debug_complete_exploration()
	_panel.show_result("탐사 완료 · 기억 획득" if completed else "현재 행성에 탐지된 기억이 없습니다.")
	_refresh_panel()

func _restore_memory(piece: MemoryPiece) -> void:
	var restored := _memory.debug_restore_memory(piece)
	_panel.show_result("%s · 복원 완료" % piece.display_name() if restored else "보유한 미복원 기억을 선택하세요.")
	_refresh_panel()

func _credit_currency(kind: String, id: String, amount: Variant) -> void:
	var credited = amount
	match kind:
		"ether":
			credited = _player.credit_ether(amount)
		"essence":
			_player.credit_star_essence(amount)
			_panel.show_result("별빛 정수 +%s · 보유 %s" % [EconomyFormat.number(amount), EconomyFormat.number(_player.star_essence)])
			return
		"color":
			if _player.color_energy[id] > 9223372036854775807 - amount or not _player.credit_color_energy({id: amount}):
				credited = 0
		"material":
			if _player.encounter_material > 9223372036854775807 - amount:
				credited = 0
			else:
				_player.credit_encounter_material(amount, id)
				_save.request_save()
	_panel.show_result("지급량 %s" % EconomyFormat.number(credited))
