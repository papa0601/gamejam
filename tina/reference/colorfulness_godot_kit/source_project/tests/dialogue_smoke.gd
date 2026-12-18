extends SceneTree

class ExchangeStub extends Node:
	signal exchange_succeeded(npc_id: StringName, offer_id: StringName)
	signal exchange_failed(npc_id: StringName, offer_id: StringName, reason: StringName)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://dialogue_smoke_%d.json" % Time.get_ticks_usec()
	root.add_child(main)
	main.process_mode = Node.PROCESS_MODE_DISABLED
	await process_frame
	var director: DialogueDirector = main.dialogue_director
	var ui: DialoguePresentation = main.dialogue_presentation
	var bubble := ui.bubble
	var view: CurrentPlanet = main.get_node("CurrentPlanet")
	main.progression_system.record_planet_arrival(main.map.planet_catalog.planets[5])
	while not main.quest_system.get_active_objective().is_empty():
		main.quest_system.skip_guidance()
	director.cancel_context(&"lumi")
	assert(director != null and director.current.is_empty(), "Loading must not replay arrival")
	assert(view.interaction_available and ui.npcs.has(&"terra_trader"))
	main._on_lumi_auto_dialogue_timeout()
	assert([&"lumi_auto_default", &"lumi_auto_observation", &"lumi_auto_memory", &"lumi_auto_route"].has(director.current.dialogue_id), "Timed Lumi dialogue randomly uses a default progress candidate")
	assert(main.lumi_auto_dialogue_timer.wait_time >= 48.0 and main.lumi_auto_dialogue_timer.wait_time <= 72.0)
	director.cancel_context(&"lumi")
	main._on_lumi_talk_requested()
	assert(director.current.dialogue_id == &"lumi_greeting")
	var first_token := director.token
	var full_size := bubble.preferred_size
	bubble.step(0.1)
	assert(bubble.body.visible_characters == 3)
	assert(bubble.preferred_size == full_size)
	bubble.click_advance()
	assert(bubble.body.visible_characters == bubble.body.get_total_character_count())
	bubble.click_advance()
	assert(director.line_index == 1)
	director.advance(first_token)
	assert(director.line_index == 1, "Stale completion cannot advance a new line")
	main.map.open_map()
	assert(director.suspended and not bubble.visible and not ui.lumi_button.visible)
	var before := bubble.elapsed
	bubble.step(100)
	assert(bubble.elapsed == before)
	main.map.close_map()
	assert(not director.suspended and bubble.visible)
	bubble.step(100)
	assert(director.current.is_empty())
	var restored := MemoryPiece.from_fragment(main.map.planets[0].memory_fragment_drops[0], 1)
	main.memory_system.memory_restored.emit(restored)
	assert(director.current.dialogue_id == &"lumi_restored")
	director.advance()
	main.player_state.credit_color_energy(main.lumi_system.get_next_cost(LumiSystem.OBSERVATION))
	assert(main.lumi_system.try_purchase(LumiSystem.OBSERVATION))
	assert(director.current.dialogue_id == &"lumi_upgrade")
	director.advance()
	var entered: Array[StringName] = []
	main.exchange_entry_requested.connect(func(id: StringName) -> void: entered.append(id))
	main._on_npc_interaction_requested(&"terra_trader")
	assert(director.current.context.npc_id == &"terra_trader")
	main._on_lumi_talk_requested()
	assert(director.current.context.npc_id == &"terra_trader", "User conversations cannot replace each other")
	for i in 12:
		director.request_event(&"algorithm_purchased", StringName("algorithm_%d" % i), {"context_id": &"lumi"})
	assert(director.queue.size() == 8)
	director.request_event(&"algorithm_purchased", &"algorithm_11", {"context_id": &"lumi"})
	assert(director.queue.size() == 8)
	director.advance()
	assert(entered == [&"terra_trader"])
	assert(director.current.dialogue_id == &"lumi_upgrade")
	main._on_npc_interaction_requested(&"terra_trader")
	assert(director.current.context.npc_id == &"terra_trader", "User input preempts automatic speech")
	var cancelled_token := director.token
	main.player_state.credit_ether(2000)
	assert(main.navigation_system.try_start_travel(main.map.planet_catalog.planets[5].galactic_position))
	assert(not view.interaction_available)
	assert(director.current.get("context", {}).get("npc_id", &"") != &"terra_trader")
	director.advance(cancelled_token)
	assert(entered.size() == 1, "Departure cancellation must not enter exchange")
	main.background._process(0.1)
	assert(main.navigation_system.request_cancel_travel())
	main.spaceship._process(1.0)
	main.background._process(10.0)
	assert(view.interaction_available)
	director.cancel_context(&"lumi")
	assert(director.current.is_empty(), "Return must not produce arrival dialogue")
	var stub := ExchangeStub.new()
	main.add_child(stub)
	main.bind_exchange_source(stub)
	main.bind_exchange_source(stub)
	stub.exchange_succeeded.emit(&"terra_trader", &"test_offer")
	assert(director.current.dialogue_id == &"npc_success")
	director.advance()
	stub.exchange_failed.emit(&"terra_trader", &"test_offer", &"insufficient")
	assert(director.current.dialogue_id == &"npc_failure")
	assert(director.current.context.reason == &"insufficient")
	director.advance()
	main.bind_exchange_source(null)
	stub.exchange_succeeded.emit(&"terra_trader", &"test_offer")
	assert(director.current.is_empty())
	assert(main.ether_controller.is_interactive_control(bubble.body))
	assert(main.ether_controller.is_interactive_control(ui.lumi_button))
	assert(main.ether_controller.is_interactive_control(ui.npc_buttons[&"terra_trader"]))
	assert(not main.ether_controller.is_interactive_control(ui))
	main.process_mode = Node.PROCESS_MODE_INHERIT
	ui._update_positions()
	var ether_before = main.player_state.ether
	await _click(ui.lumi_button.get_global_rect().get_center())
	assert(not director.current.is_empty(), "Real GUI click must start Lumi conversation")
	assert(EconomyNumber.compare(main.player_state.ether, ether_before) == 0, "Lumi click must not generate ether")
	await _click(bubble.get_global_rect().get_center())
	assert(EconomyNumber.compare(main.player_state.ether, ether_before) == 0, "Bubble click must not generate ether")
	director.cancel_context(&"lumi")
	await _click(ui.npc_buttons[&"terra_trader"].get_global_rect().get_center())
	assert(director.current.context.npc_id == &"terra_trader")
	assert(EconomyNumber.compare(main.player_state.ether, ether_before) == 0, "NPC click must not generate ether")
	director.cancel_context(&"terra_trader")
	main.process_mode = Node.PROCESS_MODE_DISABLED
	var line := DialogueLine.new()
	line.text = "에테르, 응집도, 복원 완료. " .repeat(800)
	line.speaker_id = &"lumi"
	bubble.show_line(line, director.catalog.speakers[&"lumi"], 1000)
	assert(bubble.pages.size() > 1)
	assert("".join(bubble.pages) == line.text)
	assert(bubble.preferred_size.y < 1080)
	var page := bubble.page_index
	bubble.click_advance()
	bubble.click_advance()
	assert(bubble.page_index == page + 1)
	await process_frame
	assert(bubble.size.x <= 480 and bubble.size.y < 1080, "Bubble actual %s preferred %s" % [bubble.size, bubble.preferred_size])
	main.free()
	print("Dialogue: streaming, skip, queue, suspension, NPC cancellation, exchange contract, paging, input PASS")
	quit()

func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await process_frame
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = point
	event.global_position = point
	event.pressed = true
	root.push_input(event, true)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event, true)
	await process_frame
