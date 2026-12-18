extends SceneTree

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var main = load("res://00 scene/main.tscn").instantiate()
	main.get_node("SaveSystem").save_path = "user://navigation_hud_smoke_unused.json"
	root.add_child(main)
	await process_frame
	main.spaceship.set_process(false)
	var ship = main.spaceship
	var terra_position: Vector2 = main.map.planet_catalog.planets[0].galactic_position
	var aurelia_position: Vector2 = main.map.planet_catalog.planets[5].galactic_position
	var hud = main.get_node("CanvasLayer/Canvas/NavigationHUD")
	assert(hud.route.text.contains("테라"))
	assert(hud.status.text.contains("정지"))
	ship.start_travel(aurelia_position)
	assert(hud.route.text == "테라 → 아우렐리아")
	assert(hud.status.text.contains("항해 중"))
	assert(hud.eta.text.contains("도착까지"))
	ship.galactic_position = (terra_position + aurelia_position) * 0.5
	ship.galactic_position_changed.emit(ship.galactic_position)
	assert(is_equal_approx(hud.progress.value, 50.0))
	main.map.open_map()
	assert(main.map.travel_button.visible and not main.map.stop_button.visible)
	# 지도를 여는 동안에도 항해 HUD는 계속 유효하게 표시되어야 한다(패널 겹침 여부는
	# main.tscn의 UI 레이아웃 문제이며 이 스펙(드래그 팬/좌표 재배치)의 범위 밖이다).
	assert(is_instance_valid(hud) and hud.visible)
	ship.stop_travel()
	assert(not ship.is_travelling)
	assert(hud.status.text.contains("항해 중지"))
	assert(hud.route.text == "현재 위치 · 우주")
	assert(main.map.travel_button.visible and not main.map.stop_button.visible)
	ship.start_travel(aurelia_position)
	assert(hud.progress.value == 0.0)
	ship.galactic_position = aurelia_position
	ship.galactic_position_changed.emit(ship.galactic_position)
	ship.stop_travel()
	assert(hud.route.text == "현재 위치 · 아우렐리아")
	assert(hud.status.text.contains("도착"))
	assert(hud.progress.value == 100.0)
	var timer: Timer = main.essence_controller.timer
	timer.start(20.0)
	main.collection_bar.set_timer(timer)
	main.collection_bar._process(0.0)
	assert(main.collection_bar.value > 0.0 and main.collection_bar.value < 100.0)
	var collection_status := main.get_node_or_null("Canvas/CohesionBar/CollectionStatus") as Label
	if collection_status != null:
		assert(collection_status.text.contains("수집 중"))
	timer.stop()
	main.collection_bar._process(0.0)
	assert(main.collection_bar.value == 0.0)
	print("navigation HUD smoke: PASS")
	main.free()
	quit()
