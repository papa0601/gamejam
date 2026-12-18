extends SceneTree

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node2D = load("res://00 scene/main.tscn").instantiate() as Node2D
	root.add_child(main)
	await process_frame
	var lumi: LumiSystem = main.get_node("LumiSystem")
	var progression: ProgressionSystem = main.get_node("ProgressionSystem")
	var planets: Array[CsvPlanetData] = (main.get_node("CanvasLayer/Map") as CsvMap).planets
	progression.record_planet_arrival(planets[1])
	progression.record_memory_acquired(MemoryPiece.from_fragment(planets[0].memory_fragment_drops[0], 1))
	progression.record_planet_arrival(planets[5])
	_assert(lumi.get_level(LumiSystem.OBSERVATION) == 0 and lumi.get_max_level(LumiSystem.OBSERVATION) == 300 and lumi.get_purchase_max_level(LumiSystem.OBSERVATION) == 40, "관측 알고리즘 초기 레벨")
	_assert(lumi.get_grade_index_from_roll(0.35) == 1, "기본 관측 등급 선택")
	player_state(main).credit_color_energy({"blue": 20, "red": 20, "yellow": 20, "green": 20, "orange": 20, "purple": 20})
	_assert(lumi.try_purchase(LumiSystem.OBSERVATION), "관측 알고리즘 구매")
	_assert(lumi.get_level(LumiSystem.OBSERVATION) == 1, "관측 알고리즘 레벨 반영")
	_assert(lumi.get_observation_weights()[3] > 1.0, "관측 레벨 가중치 보정")
	_assert(lumi.get_grade_index_from_roll(0.0) == 0, "관측 가중치 하한")
	_assert(lumi.get_max_level(LumiSystem.ANALYSIS) == 300, "분석 알고리즘 상한")
	_assert(lumi.try_purchase(LumiSystem.ANALYSIS), "분석 알고리즘 구매")
	_assert(lumi.get_analysis_bonus() == 3, "분석 알고리즘 복원도 보너스")
	_assert(lumi.get_restoration_gain_from_roll(0.0) == 13, "분석 알고리즘 보정 적용")
	var memory: MemorySystem = main.get_node("MemorySystem")
	var piece := MemoryPiece.from_fragment((main.get_node("CanvasLayer/Map") as CsvMap).planets[0].memory_fragment_drops[0], 1)
	piece.restoration_requirement = 100
	piece.star_essence_cost_per_attempt = 1
	player_state(main).credit_star_essence(1)
	_assert(memory.attempt_restoration(piece), "분석 보너스 조사 적용")
	_assert(piece.restoration >= 13, "기억 조사 복원도에 분석 보너스 반영")
	var reward_piece := MemoryPiece.from_fragment((main.get_node("CanvasLayer/Map") as CsvMap).planets[0].memory_fragment_drops[0], 1)
	reward_piece.restoration_requirement = 13
	reward_piece.star_essence_cost_per_attempt = 1
	var before_reward: int = player_state(main).color_energy["blue"]
	player_state(main).credit_star_essence(1)
	_assert(memory.attempt_restoration(reward_piece) and reward_piece.restored, "조사 완료 처리")
	var after_reward: int = player_state(main).color_energy["blue"]
	_assert(after_reward == before_reward + 2, "조사 완료 색채 에너지 보상")
	_assert(not memory.attempt_restoration(reward_piece) and player_state(main).color_energy["blue"] == after_reward, "색채 에너지 중복 보상 방지")
	lumi.import_state({"levels": {LumiSystem.OBSERVATION: 100, LumiSystem.ANALYSIS: 100}})
	_assert(is_equal_approx(lumi.get_observation_weights()[3], 1.6), "관측 100레벨 가중치")
	_assert(lumi.get_analysis_bonus() == 300 and not lumi.can_purchase(LumiSystem.ANALYSIS), "분석 100레벨 상한")
	quit()

func player_state(main: Node2D) -> PlayerState:
	return main.get_node("PlayerState") as PlayerState

func _assert(condition: bool, label: String) -> void:
	if condition:
		return
	push_error("관측 알고리즘 검증 실패: %s" % label)
	quit(1)
