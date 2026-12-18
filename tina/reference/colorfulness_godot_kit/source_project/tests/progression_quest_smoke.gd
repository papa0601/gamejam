extends SceneTree

const SAVE_PATH := "user://progression_quest_smoke.json"

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var first := _make_main()
	root.add_child(first)
	await process_frame
	var progression: ProgressionSystem = first.get_node("ProgressionSystem")
	var quests: QuestSystem = first.get_node("QuestSystem")
	var player: PlayerState = first.get_node("PlayerState")
	var modules: SpaceshipUpgradeSystem = first.get_node("SpaceshipUpgradeSystem")
	var parts: SpaceshipPartsSystem = first.get_node("SpaceshipPartsSystem")
	var lumi: LumiSystem = first.get_node("LumiSystem")
	var memory: MemorySystem = first.get_node("MemorySystem")
	_check(progression.is_feature_unlocked(&"module", &"collector_lens"), "첫 렌즈 개방")
	_check(not progression.is_feature_unlocked(&"module", &"photo_panel"), "광전 패널 선행 잠금")
	_check(not modules.can_purchase(modules.get_definitions()[1]), "잠긴 모듈 구매 거절")
	_check(not parts.can_purchase(parts.get_definitions()[0]), "잠긴 파츠 구매 거절")
	_check(not lumi.can_purchase(LumiSystem.ANALYSIS), "잠긴 루미 구매 거절")
	_check(int(player.color_energy.blue) == 3, "새 게임 시작 파랑 지원")
	_check(progression.get_lumi_cap() == 40, "첫 색상 루미 구간")
	var map_button: Button = first.get_node("CanvasLayer/Canvas/MapButton")
	_check(map_button.disabled, "첫 조작 안내의 관련 없는 버튼 제한")
	quests.skip_guidance()
	_check(not map_button.disabled, "안내 건너뛰기 뒤 버튼 제한 해제")
	var save: SaveSystem = first.get_node("SaveSystem")
	var blocked_saves := [0]
	player.star_essence_changed.connect(func(_amount) -> void:
		if quests.is_reward_claim_in_progress():
			if not save.save_now():
				blocked_saves[0] += 1)
	quests.record_essence_collected()
	quests.record_essence_collected()
	_check(player.star_essence == 2, "첫 정수 수집 보상은 한 번")
	var terra: CsvPlanetData = memory.planet_order[0]
	var fragment := MemoryPiece.from_fragment(terra.memory_fragment_drops[0], 1)
	progression.record_memory_acquired(fragment)
	quests.record_memory_acquired(fragment)
	quests.record_memory_acquired(fragment)
	_check(player.star_essence == 6, "첫 일반 파편 보상은 한 번")
	_check(blocked_saves[0] == 2, "보상 지급 중 저장 진입 차단")
	progression.record_planet_arrival(memory.planet_order[1])
	_check(progression.is_feature_unlocked(&"lumi", LumiSystem.ANALYSIS), "방문·파편 조건의 순서 무관 개방")
	_check(first._feature_display_name(&"lumi", LumiSystem.ANALYSIS) == "루미 분석 알고리즘", "개방 알림 이름")
	player.credit_ether(80)
	_check(modules.try_purchase(&"collector_lens"), "개방 모듈 정상 구매")
	var purple := MemoryPiece.from_faded(memory.planet_order[5].planet_memory_fragment)
	progression.record_memory_restored(purple)
	_check(progression.get_lumi_cap() == 100, "첫 보라 기억 뒤 루미 구간 개방")
	_check(save.save_now(), "버전 3 저장")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	_check(int(saved.schema_version) == 3 and saved.has("progression") and saved.has("quests"), "진행·퀘스트 저장 계약")
	first.free()
	await process_frame
	var restored := _make_main()
	root.add_child(restored)
	await process_frame
	_check(restored.get_node("PlayerState").star_essence == 6, "재시작 보상 중복 없음")
	_check(restored.get_node("ProgressionSystem").get_lumi_cap() == 100, "루미 구간 복원")
	_check(restored.get_node("QuestSystem").guidance_skipped, "안내 건너뛰기 복원")
	_check(restored.get_node("SpaceshipUpgradeSystem").get_level(&"collector_lens") == 1, "기존 구매 레벨 보존")
	var later_progression: ProgressionSystem = restored.get_node("ProgressionSystem")
	var later_memory: MemorySystem = restored.get_node("MemorySystem")
	var milestone_caps := {10: 150, 16: 200, 22: 250, 29: 300}
	for index in milestone_caps:
		later_progression.record_memory_restored(MemoryPiece.from_faded(later_memory.planet_order[index].planet_memory_fragment))
		_check(later_progression.get_lumi_cap() == milestone_caps[index], "행성군별 루미 구간 %d" % milestone_caps[index])
	for index in [2, 3, 4, 5, 6, 7, 8, 11]:
		later_progression.record_planet_arrival(later_memory.planet_order[index])
	for row in later_progression.catalog.unlocks:
		if row.target_kind != "lumi_tier":
			_check(later_progression.is_feature_unlocked(StringName(row.target_kind), StringName(row.target_id)), "모든 기능 개방 %s" % row.target_id)
	restored.free()
	await process_frame
	saved.schema_version = 2
	saved.erase("progression")
	saved.erase("quests")
	var legacy := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	legacy.store_string(JSON.stringify(saved))
	legacy.close()
	var migrated := _make_main()
	root.add_child(migrated)
	await process_frame
	_check(migrated.get_node("PlayerState").star_essence == 6, "구버전 저장에 보상 소급 지급 없음")
	_check(migrated.get_node("SpaceshipUpgradeSystem").get_level(&"collector_lens") == 1, "구버전 구매 레벨 보존")
	_check(migrated.get_node("QuestSystem").guidance_skipped, "구버전 강제 안내 없음")
	_check(migrated.get_node("SaveSystem").needs_schema_upgrade, "구버전 재저장 예약")
	migrated.get_node("ProgressionSystem").record_planet_arrival(migrated.get_node("MemorySystem").planet_order[3])
	_check(String(migrated.get_node("QuestSystem").get_active_objective().get("quest_id", "")) == "photo_panel_tutorial", "구버전 저장에서도 새 기능 안내 시작")
	migrated.free()
	quit()

func _make_main() -> Node2D:
	var scene: Node2D = load("res://00 scene/main.tscn").instantiate()
	(scene.get_node("SaveSystem") as SaveSystem).save_path = SAVE_PATH
	return scene

func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error("진행·퀘스트 검증 실패: %s" % label)
		quit(1)
