extends SceneTree

func _initialize() -> void:
	var ship := Spaceship.new()
	ship.travel_speed = 5.0
	ship.arrival_distance = 1.0
	ship.start_travel(Vector2(10, 0))
	ship._process(1.9)
	assert(not ship.is_travelling)
	assert(ship.galactic_position.is_equal_approx(Vector2(10, 0)), "Gameplay arrival must preserve exact destination")
	ship.free()
	print("Gameplay arrival preserves exact destination PASS")
	quit()
