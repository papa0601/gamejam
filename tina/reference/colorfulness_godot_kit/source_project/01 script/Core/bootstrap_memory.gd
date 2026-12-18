extends Node2D

## 인사 완료 뒤 유효한 NPC만 교환 진입을 요청합니다. 실제 교환 UI는 후속 기능입니다.
signal exchange_entry_requested(npc_id: StringName)

var dialogue_director: DialogueDirector
var dialogue_presentation: DialoguePresentation
var lumi_auto_dialogue_timer: Timer
var _exchange_source: Node
var progression_catalog: ProgressionCatalog
var progression_system: ProgressionSystem
var quest_system: QuestSystem
var tutorial_presenter: TutorialPresenter
var _loaded_save := false

var skin_selection := SkinSelectionState.new(preload("res://03 data/skins/catalog.tres"))

@onready var map: CsvMap = $CanvasLayer/Map
@onready var spaceship: Spaceship = $Spaceship
@onready var background: Node2D = $Background
@onready var player_state: PlayerState = $PlayerState
@onready var memory_system: MemorySystem = $MemorySystem
@onready var spaceship_upgrade_system = $SpaceshipUpgradeSystem
@onready var spaceship_parts_system: SpaceshipPartsSystem = $SpaceshipPartsSystem
@onready var navigation_system: NavigationSystem = $NavigationSystem
@onready var lumi_system: LumiSystem = $LumiSystem
@onready var save_system: SaveSystem = $SaveSystem
@onready var memory_restore_panel: MemoryCollectionPanel = $CanvasLayer/Canvas/MemoryRestorePanel
@onready var spaceship_module_dock = $CanvasLayer/Canvas/SpaceshipModuleDock
@onready var spaceship_upgrade_panel: Panel = $CanvasLayer/Canvas/SpaceshipUpgradePanel
@onready var lumi_upgrade_panel: Panel = $CanvasLayer/Canvas/LumiUpgradePanel
@onready var acquisition_toast: AcquisitionToast = $CanvasLayer/Canvas/AcquisitionToast
@onready var ether_controller: EtherController = $PlayerState/EtherController
@onready var essence_controller: EssenceController = $PlayerState/EssenceController
@onready var cohesion_bar = $CanvasLayer/Canvas/CohesionBar/ProgressBar
@onready var cohesion_text = $CanvasLayer/Canvas/CohesionBar/CohesionText
@onready var collection_bar = $CanvasLayer/Canvas/CohesionBar/CollectionBar
@onready var ether_text = $CanvasLayer/Canvas/EtherText/RichTextLabel
@onready var essence_text = $CanvasLayer/Canvas/EssenceText/RichTextLabel
@onready var color_energy_panel = $CanvasLayer/Canvas/ColorEnergyPanel

## 조립 순서 규칙 (God object 방지 기준):
## - 각 _setup_*()는 초기화·signal 연결·save_system.register()만 한다. 판단 로직·조건 분기는 넣지 않는다.
## - 이 파일이 400줄을 넘거나 _setup_*()가 10개를 넘으면 별도 조립자 분리를 재검토한다.
## - 한 _setup_*()가 30줄을 넘으면 관심사가 섞였다는 신호이므로 더 세분화한다.
## - 새 기능은 새 _setup_*()를 추가해 _ready()에 호출 한 줄만 늘린다. 기존 _setup_*() 본문은 건드리지 않는다.
func _ready() -> void:
	_setup_core_systems()
	_setup_encounters()
	_create_essence_facility()
	_setup_save_system()
	_setup_progression_signals()
	_setup_spaceship_visuals()
	_setup_map_and_navigation()
	_bind_essence_facility()
	_setup_hud_bindings()
	_setup_upgrade_panels()
	_setup_tutorial_ui()

func _setup_encounters() -> void:
	var encounters := preload("res://01 script/Core/encounter_system.gd").new()
	encounters.name = "EncounterSystem"
	add_child(encounters)
	encounters.initialize(player_state)
	save_system.register("encounters", encounters)
	encounters.signals_changed.connect(save_system.request_save)
	map.bind_encounters(encounters)
	var pickup := preload("res://01 script/UI/encounter_pickup.gd").new()
	pickup.name = "EncounterPickup"
	$CanvasLayer/Canvas.add_child(pickup)
	encounters.pickup_changed.connect(pickup.show_pickup)
	pickup.pickup_requested.connect(encounters.try_collect)
	encounters.material_recovered.connect(func(id: String, amount: int) -> void:
		acquisition_toast.show_notice("항해 소재 %s +%d · 보유 %d" % [id.to_upper(), amount, player_state.get_encounter_material(id)]))
	map.detector_toggle_requested.connect(encounters.toggle_detector)
	memory_system.planet_navigation_changed.connect(func(planet: CsvPlanetData, unlocked: bool) -> void:
		if unlocked and save_system.is_ready:
			encounters.add_port(planet.planet_id, planet.galactic_position))
	var add_unlocked_ports := func() -> void:
		for planet in map.planets:
			if memory_system.is_planet_navigation_unlocked(planet):
				encounters.add_port(planet.planet_id, planet.galactic_position)
	add_unlocked_ports.call_deferred()
	navigation_system.travel_started.connect(func(_destination: Vector2, _cost: int) -> void:
		encounters.begin_travel())
	var last_position := [spaceship.galactic_position]
	spaceship.galactic_position_changed.connect(func(point: Vector2) -> void:
		var previous: Vector2 = last_position[0]
		last_position[0] = point
		if navigation_system.get_current_phase() == TravelSession.Phase.OUTBOUND:
			encounters.check_passage(previous, point))
	save_system.save_loaded.connect(func(_found: bool) -> void:
		last_position[0] = spaceship.galactic_position)

func _create_essence_facility() -> void:
	var facility := preload("res://01 script/Core/essence_facility.gd").new()
	facility.name = "EssenceFacility"
	add_child(facility)
	facility.initialize(player_state, spaceship)
	save_system.register("essence_facility", facility)
	facility.changed.connect(save_system.request_save)

func _bind_essence_facility() -> void:
	var facility := $EssenceFacility
	var encounters := $EncounterSystem
	map.bind_facility(facility)
	$CanvasLayer/Canvas/NavigationHUD.register_destination(facility.config.position, facility.DISPLAY_NAME)
	player_state.encounter_material_changed.connect(func(_current: int) -> void: map.refresh_ui())
	map.facility_travel_requested.connect(func() -> void:
		if facility.unlocked and not facility.is_docked():
			var point: Vector2 = facility.config.position
			var started := navigation_system.try_change_destination(point) if navigation_system.is_travelling() else navigation_system.try_start_travel(point)
			if started:
				map.travelling_to = null)
	map.facility_upgrade_requested.connect(facility.try_upgrade)
	map.facility_collect_requested.connect(func() -> void:
		var amount: int = facility.collect()
		if amount > 0:
			acquisition_toast.show_notice("시설에서 별빛 정수 %s 수령" % EconomyFormat.number(amount)))
	facility.opened.connect(func() -> void:
		encounters.add_port(facility.ID, facility.config.position)
		_request_facility_tutorial(&"essence_facility_intro"))
	var check_unlock := func(planet: CsvPlanetData, unlocked: bool) -> void:
		if not unlocked:
			return
		if planet.planet_id == encounters.config.detector_unlock_planet:
			encounters.unlock_detector()
			_request_facility_tutorial(&"detector_intro")
		if planet.planet_id == facility.config.unlock_planet:
			facility.unlock()
	memory_system.planet_navigation_changed.connect(check_unlock)
	for planet in map.planets:
		check_unlock.call(planet, memory_system.is_planet_navigation_unlocked(planet))

func _request_facility_tutorial(id: StringName) -> void:
	if dialogue_director != null and not $EssenceFacility.tutorial_completed(id):
		dialogue_director.request_dialogue(id, {"context_id": &"lumi"})

## 핵심 도메인 시스템의 초기화 순서를 소유합니다. 순서 자체가 의존 규칙입니다
## (합성장치 상한 보너스가 업그레이드 상한 계산보다 먼저 반영되어야 하는 것과 같은 이유).
func _setup_core_systems() -> void:
	map.bind(spaceship, memory_system)
	memory_system.initialize(map.planets, player_state, spaceship.galactic_position)
	spaceship_upgrade_system.initialize(player_state, ether_controller, essence_controller)
	navigation_system.initialize(player_state, spaceship, spaceship_parts_system)
	spaceship_parts_system.initialize(player_state, spaceship, spaceship_upgrade_system)
	background.configure_warp(navigation_system.get_warp_acceleration_seconds(), navigation_system.get_warp_deceleration_seconds())
	lumi_system.initialize(player_state)
	memory_system.bind_lumi_system(lumi_system)
	progression_catalog = ProgressionCatalog.new()
	progression_catalog.load_data(map.planets, spaceship_upgrade_system.get_definitions(), spaceship_parts_system.get_definitions())
	if not progression_catalog.errors.is_empty():
		push_error("진행 데이터 오류: %s" % "; ".join(progression_catalog.errors))
	progression_system = ProgressionSystem.new()
	progression_system.name = "ProgressionSystem"
	add_child(progression_system)
	progression_system.initialize(progression_catalog)
	quest_system = QuestSystem.new()
	quest_system.name = "QuestSystem"
	add_child(quest_system)
	quest_system.initialize(progression_catalog, player_state)
	spaceship_upgrade_system.bind_progression(progression_system)
	spaceship_parts_system.bind_progression(progression_system)
	lumi_system.bind_progression(progression_system)

## 저장 대상 시스템 등록과 자동 저장 시작만 담당합니다. 등록 대상 추가는 이 메서드에만 손을 댑니다.
func _setup_save_system() -> void:
	save_system.initialize(player_state, essence_controller, memory_system, spaceship_upgrade_system, spaceship_parts_system, lumi_system, navigation_system, spaceship)
	save_system.skin_selection = skin_selection
	save_system.progression_system = progression_system
	save_system.quest_system = quest_system
	save_system.register("progression", progression_system)
	save_system.register("quests", quest_system)
	collection_bar.set_timer(essence_controller.timer)
	_loaded_save = save_system.load_from_disk()
	if not _loaded_save:
		memory_system.grant_starter_color_energy()
		progression_system.record_planet_arrival(memory_system.current_planet)
		quest_system.activate(&"intro")
		quest_system.activate(&"first_collection_bonus")
		quest_system.activate(&"first_fragment_bonus")
	save_system.begin_auto_save()

## 실제 게임 사건만 진행·퀘스트 명령에 연결해 저장 복원 중의 snapshot을 제외합니다.
func _setup_progression_signals() -> void:
	progression_system.feature_unlocked.connect(func(_kind: StringName, _id: StringName, quest_id: StringName) -> void:
		if not quest_id.is_empty():
			quest_system.activate(quest_id))
	map.planet_arrived.connect(func(planet: CsvPlanetData) -> void:
		progression_system.record_planet_arrival(planet)
		quest_system.record_planet_arrival(planet))
	memory_system.memory_piece_dropped.connect(func(piece: MemoryPiece, _planet: CsvPlanetData) -> void:
		progression_system.record_memory_acquired(piece)
		quest_system.record_memory_acquired(piece))
	memory_system.memory_restored.connect(func(piece: MemoryPiece) -> void:
		progression_system.record_memory_restored(piece)
		quest_system.record_memory_restored(piece))
	ether_controller.manual_ether_generated.connect(func(_amount) -> void: quest_system.record_manual_ether())
	ether_controller.automatic_ether_generated.connect(func(_amount) -> void: quest_system.record_auto_ether())
	essence_controller.star_essence_generated.connect(func(_amount) -> void: quest_system.record_essence_collected())
	spaceship_upgrade_system.upgrade_purchased.connect(func(id: StringName, _level: int) -> void: quest_system.record_module_level(id))
	spaceship_parts_system.part_purchased.connect(func(id: StringName, _level: int) -> void: quest_system.record_part_level(id))
	lumi_system.algorithm_purchased.connect(func(id: StringName, _level: int) -> void: quest_system.record_lumi_level(id))

## 선체·모듈·엔진 불꽃 표시와 스킨 변경 연결을 담당합니다.
func _setup_spaceship_visuals() -> void:
	$Spaceship/Sprite2D.setup_modules(spaceship_upgrade_system, skin_selection)
	skin_selection.skin_changed.connect($Spaceship/Sprite2D.apply_skins)
	$Spaceship/Fire.setup(skin_selection, $Spaceship/Sprite2D, spaceship.is_travelling)
	skin_selection.skin_changed.connect($Spaceship/Fire.apply_skin)
	spaceship.travel_state_changed.connect($Spaceship/Fire.on_travel_state_changed)
	skin_selection.skin_changed.connect(save_system.request_save)
	spaceship_upgrade_system.upgrades_changed.connect($Spaceship/Sprite2D.refresh_modules)

## 지도, 항해 HUD, 하단 현재 행성의 신호 연결을 담당합니다.
func _setup_map_and_navigation() -> void:
	map.bind_navigation_system(navigation_system)
	map.bind_memory_system(memory_system)
	$CanvasLayer/Canvas/NavigationHUD.setup(spaceship, map.planets, navigation_system)
	$CanvasLayer/Canvas/NavigationHUD.travel_cancel_requested.connect(navigation_system.request_cancel_travel)
	spaceship.travel_state_changed.connect($CurrentPlanet._on_travel_state_changed)
	spaceship.galactic_position_changed.connect($CurrentPlanet._on_position_changed)
	navigation_system.travel_completed.connect($CurrentPlanet.on_travel_completed)
	_setup_dialogue()
	$CurrentPlanet.setup(spaceship, map.planets, $Spaceship/Sprite2D)
	skin_selection.skin_changed.connect(func() -> void: $CurrentPlanet.update_ship_anchor($Spaceship/Sprite2D))
	background.warp_motion_changed.connect($CurrentPlanet.on_warp_motion)
	map.planet_arrived.connect(memory_system.set_current_planet)
	map.travel_requested.connect(_on_travel_requested)
	map.travel_stop_requested.connect(navigation_system.request_cancel_travel)
	spaceship.travel_state_changed.connect(_on_travel_state_changed)

## 재화·응집도 표시 위젯을 도메인 signal에 연결합니다.
func _setup_hud_bindings() -> void:
	ether_controller.ether_generated.connect(_on_ether_generated)
	essence_controller.cohesion_changed.connect(_on_cohesion_changed)
	essence_controller.essence_collection_started.connect(collection_bar._on_essence_collection_started)
	essence_controller.star_essence_generated.connect(player_state.credit_star_essence)
	player_state.ether_changed.connect(ether_text._on_ether_changed)
	player_state.star_essence_changed.connect(essence_text._on_star_essence_changed)
	player_state.color_energy_changed.connect(color_energy_panel._on_color_energy_changed)
	player_state.publish_snapshot()
	essence_controller.publish_snapshot()

## 기억·업그레이드 패널의 setup()과 화면 전환 버튼 연결을 담당합니다.
func _setup_upgrade_panels() -> void:
	memory_restore_panel.setup(memory_system, player_state)
	spaceship_module_dock.setup(spaceship_upgrade_system)
	$CanvasLayer/Canvas/SpaceshipUpgradePanel/Margin/Content/Parts.setup(spaceship_parts_system)
	$CanvasLayer/Canvas/LumiUpgradePanel/Margin/Content/LumiUpgradeDock.setup(lumi_system)
	$CanvasLayer/Canvas/MapButton.pressed.connect(_open_map)
	$CanvasLayer/Canvas/MemoryRestoreButton.pressed.connect(_open_memory_restore)
	$CanvasLayer/Canvas/SpaceshipUpgradeButton.pressed.connect(_open_spaceship_upgrade)
	$CanvasLayer/Canvas/LumiButton.pressed.connect(_open_lumi_upgrade)
	$CanvasLayer/Canvas/SpaceshipUpgradePanel/Margin/Content/Header/CloseButton.pressed.connect(_close_spaceship_upgrade)
	$CanvasLayer/Canvas/LumiUpgradePanel/Margin/Content/Header/CloseButton.pressed.connect(_close_lumi_upgrade)
	memory_system.memory_piece_dropped.connect(_on_memory_piece_acquired)
	memory_system.fragment_respawn_accelerated.connect(func(planet: CsvPlanetData, _remaining: float) -> void:
		acquisition_toast.show_notice("%s 기억 파편 재탐지 가속" % planet.display_name))

func _setup_tutorial_ui() -> void:
	tutorial_presenter = TutorialPresenter.new()
	tutorial_presenter.name = "TutorialPresenter"
	dialogue_presentation.add_child(tutorial_presenter)
	tutorial_presenter.setup(quest_system, self)
	progression_system.feature_unlocked.connect(func(kind: StringName, id: StringName, _quest: StringName) -> void:
		acquisition_toast.show_notice("%s 개방" % _feature_display_name(kind, id)))
	quest_system.quest_reward_claimed.connect(func(_id: StringName, reward: StringName, amount: int) -> void:
		if reward != &"none":
			acquisition_toast.show_notice("별빛 정수 +%d" % amount))

func _feature_display_name(kind: StringName, id: StringName) -> String:
	if kind == &"lumi":
		return "루미 %s" % lumi_system.get_algorithm_display_name(id)
	if kind == &"module":
		for definition in spaceship_upgrade_system.get_definitions():
			if definition.upgrade_id == id:
				return definition.display_name
	if kind == &"part":
		for definition in spaceship_parts_system.get_definitions():
			if definition.part_id == id:
				return definition.display_name
	return String(id)

## 맵을 열기 전에 기억 복원 패널을 닫아 화면을 정리합니다.
func _open_map() -> void:
	memory_restore_panel.close()
	_close_spaceship_upgrade()
	_close_lumi_upgrade()
	map.open_map()

## 기억 복원 패널은 빛바랜 기억 조각 목록부터 엽니다.
func _open_memory_restore() -> void:
	map.close_map()
	_close_spaceship_upgrade()
	_close_lumi_upgrade()
	memory_restore_panel.open()

## 선체 업그레이드는 메인 화면의 전용 버튼을 통해서만 열어 현재 작업 화면과 겹치지 않게 합니다.
func _open_spaceship_upgrade() -> void:
	map.close_map()
	memory_restore_panel.close()
	_close_lumi_upgrade()
	spaceship_upgrade_panel.show()

func _open_lumi_upgrade() -> void:
	map.close_map()
	memory_restore_panel.close()
	_close_spaceship_upgrade()
	lumi_upgrade_panel.show()

func _close_spaceship_upgrade() -> void:
	spaceship_upgrade_panel.hide()

func _close_lumi_upgrade() -> void:
	lumi_upgrade_panel.hide()

## 탐사 완주 보상 획득을 Tween 텍스트로 알립니다.
func _on_memory_piece_acquired(piece: MemoryPiece, planet: CsvPlanetData) -> void:
	acquisition_toast.show_acquisition(piece, planet)

func _on_travel_requested(planet: CsvPlanetData) -> void:
	if navigation_system.is_travelling():
		navigation_system.try_change_destination(planet.galactic_position)
	else:
		navigation_system.try_start_travel(planet.galactic_position)

func _on_travel_state_changed(is_travelling: bool) -> void:
	background.is_travelling = is_travelling

## 에테르 보유 한도와 무관하게 생산 이벤트 전체를 응집도·탐사도에 반영합니다.
func _on_ether_generated(amount) -> void:
	player_state.credit_ether(amount)
	essence_controller.add_cohesion(amount)
	if not $EssenceFacility.is_docked():
		memory_system.record_ether_generated(amount)

## 응집도 변경을 기존 게이지와 텍스트 위젯의 현재 API에 맞게 표시합니다.
func _on_cohesion_changed(current, capacity) -> void:
	cohesion_bar._on_cohesion_changed(current, capacity)
	cohesion_text._on_cohesion_changed(current, capacity)

func _setup_dialogue() -> void:
	var catalog := DialogueCatalog.new()
	catalog.load_config(preload("res://03 data/config/dialogue.tres"))
	if not catalog.errors.is_empty():
		push_error("대사 카탈로그 오류: %s" % "; ".join(catalog.errors))
		return
	dialogue_director = DialogueDirector.new()
	dialogue_director.name = "DialogueDirector"
	dialogue_director.catalog = catalog
	add_child(dialogue_director)
	dialogue_presentation = DialoguePresentation.new()
	dialogue_presentation.name = "DialoguePresentation"
	$CanvasLayer/Canvas.add_child(dialogue_presentation)
	dialogue_presentation.setup(catalog)
	dialogue_director.line_started.connect(dialogue_presentation.show_line)
	dialogue_director.dialogue_finished.connect(dialogue_presentation.clear_dialogue)
	dialogue_director.dialogue_cancelled.connect(dialogue_presentation.clear_dialogue)
	dialogue_director.dialogue_finished.connect(_on_dialogue_finished)
	dialogue_director.suspension_changed.connect(dialogue_presentation.set_suspended)
	dialogue_presentation.bubble.advance_requested.connect(dialogue_director.advance)
	dialogue_presentation.bubble.line_finished.connect(dialogue_director.advance)
	dialogue_presentation.talk_requested.connect(_on_lumi_talk_requested)
	dialogue_presentation.interaction_requested.connect(_on_npc_interaction_requested)
	lumi_auto_dialogue_timer = Timer.new()
	lumi_auto_dialogue_timer.name = "LumiAutoDialogueTimer"
	lumi_auto_dialogue_timer.one_shot = true
	lumi_auto_dialogue_timer.timeout.connect(_on_lumi_auto_dialogue_timeout)
	add_child(lumi_auto_dialogue_timer)
	_schedule_lumi_auto_dialogue()
	print("[루미 자동 대사] 평균 1분 간격(48~72초)마다 진행도 키의 후보 중 하나를 무작위로 선택합니다. 현재 키는 default이며, _get_lumi_auto_progress_key()에서 행성·탐사·복원 진행도를 연결할 수 있습니다.")
	$CurrentPlanet.planet_view_changed.connect(_on_planet_view_changed)
	$CurrentPlanet.interaction_availability_changed.connect(_on_planet_interaction_changed)
	$CurrentPlanet.arrival_presented.connect(_on_planet_arrival_presented)
	memory_system.memory_restored.connect(_on_dialogue_memory_restored)
	lumi_system.algorithm_purchased.connect(_on_dialogue_algorithm_purchased)
	for panel in [map, memory_restore_panel, spaceship_upgrade_panel, lumi_upgrade_panel]:
		panel.visibility_changed.connect(_refresh_dialogue_suspension)
	_refresh_dialogue_suspension()

func _refresh_dialogue_suspension() -> void:
	if dialogue_director != null:
		dialogue_director.set_suspended(map.visible or memory_restore_panel.visible or spaceship_upgrade_panel.visible or lumi_upgrade_panel.visible)

func _on_lumi_talk_requested() -> void:
	if dialogue_director.suspended:
		return
	var speaker: DialogueSpeaker = dialogue_director.catalog.speakers[&"lumi"]
	dialogue_director.request_dialogue(speaker.default_dialogue, {"context_id": &"lumi", "user_initiated": true})

## 진행 상태를 읽는 확장 지점입니다. 지금은 기본 대사를 선택해 기존 진행 규칙을 바꾸지 않습니다.
func _get_lumi_auto_progress_key() -> StringName:
	return &"default"

func _on_lumi_auto_dialogue_timeout() -> void:
	if dialogue_director == null or dialogue_director.suspended or not quest_system.get_active_objective().is_empty():
		_schedule_lumi_auto_dialogue()
		return
	dialogue_director.request_lumi_auto_dialogue(_get_lumi_auto_progress_key())
	_schedule_lumi_auto_dialogue()

## 다음 발화 시간도 4초 단위로 다시 뽑아 자동 대사의 리듬을 고정하지 않습니다.
func _schedule_lumi_auto_dialogue() -> void:
	var interval := dialogue_director.catalog.config.lumi_auto_interval_range_seconds
	var minimum := roundi(minf(interval.x, interval.y) / 4.0)
	var maximum := roundi(maxf(interval.x, interval.y) / 4.0)
	lumi_auto_dialogue_timer.start(float(randi_range(minimum, maximum) * 4))

func _can_interact_with_npc(npc_id: StringName) -> bool:
	if dialogue_presentation == null or not $CurrentPlanet.interaction_available:
		return false
	return dialogue_presentation.npcs.has(npc_id) and is_instance_valid(dialogue_presentation.npcs[npc_id])

func _on_npc_interaction_requested(npc_id: StringName) -> void:
	if dialogue_director.suspended or not _can_interact_with_npc(npc_id):
		return
	var npc: PlanetNPC = dialogue_presentation.npcs[npc_id]
	dialogue_director.request_dialogue(npc.definition.default_dialogue, {"context_id": npc_id, "npc_id": npc_id, "user_initiated": true, "open_exchange": true})

func _on_planet_view_changed(view: PlanetView) -> void:
	for npc_id in dialogue_presentation.npcs.keys():
		dialogue_director.cancel_context(npc_id)
	dialogue_presentation.set_planet(view)

func _on_planet_interaction_changed(planet_id: StringName, available: bool) -> void:
	dialogue_presentation.set_interaction_available(planet_id, available)
	if not available:
		for npc_id in dialogue_presentation.npcs.keys():
			dialogue_director.cancel_context(npc_id)

func _on_planet_arrival_presented(planet_id: StringName) -> void:
	dialogue_director.request_event(&"planet_arrived", planet_id, {"context_id": &"lumi"})

func _on_dialogue_memory_restored(piece: MemoryPiece) -> void:
	dialogue_director.request_event(&"memory_restored", piece.source.fragment_id, {"context_id": &"lumi"})

func _on_dialogue_algorithm_purchased(algorithm_id: StringName, _new_level: int) -> void:
	dialogue_director.request_event(&"algorithm_purchased", algorithm_id, {"context_id": &"lumi"})

func _on_dialogue_finished(_dialogue_id: StringName, context: Dictionary) -> void:
	if _dialogue_id in [&"detector_intro", &"essence_facility_intro"]:
		$EssenceFacility.complete_tutorial(_dialogue_id)
	var npc_id: StringName = context.get("npc_id", &"")
	if context.get("open_exchange", false) and _can_interact_with_npc(npc_id):
		exchange_entry_requested.emit(npc_id)

## 교환 도메인이 제공할 성공·실패 계약입니다. 재바인딩 시 이전 구독을 해제합니다.
func bind_exchange_source(source: Node) -> void:
	if source != null and (not source.has_signal("exchange_succeeded") or not source.has_signal("exchange_failed")):
		push_warning("교환 결과 signal 계약 누락")
		return
	if is_instance_valid(_exchange_source):
		_exchange_source.disconnect("exchange_succeeded", _on_exchange_succeeded)
		_exchange_source.disconnect("exchange_failed", _on_exchange_failed)
	_exchange_source = source
	if source != null:
		source.connect("exchange_succeeded", _on_exchange_succeeded)
		source.connect("exchange_failed", _on_exchange_failed)

func _on_exchange_succeeded(npc_id: StringName, _offer_id: StringName) -> void:
	if _can_interact_with_npc(npc_id):
		dialogue_director.request_event(&"exchange_succeeded", npc_id, {"context_id": npc_id, "npc_id": npc_id})

func _on_exchange_failed(npc_id: StringName, _offer_id: StringName, reason: StringName) -> void:
	if _can_interact_with_npc(npc_id):
		dialogue_director.request_event(&"exchange_failed", npc_id, {"context_id": npc_id, "npc_id": npc_id, "reason": reason})
