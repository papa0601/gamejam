class_name PlanetCatalog
extends Resource

@export var planets: Array[CsvPlanetData] = []

func is_valid_definition() -> bool:
	var ids := {}
	var memory_ids := {}
	var closed_groups := {}
	var current_group := &""
	var current_group_size := 0
	for planet in planets:
		if planet == null or not planet.is_valid_definition() or ids.has(planet.planet_id):
			return false
		if planet.group_id != current_group:
			if current_group_size > 0 and (current_group_size < 5 or current_group_size > 8):
				return false
			if closed_groups.has(planet.group_id):
				return false
			if not current_group.is_empty():
				closed_groups[current_group] = true
			current_group = planet.group_id
			current_group_size = 0
		current_group_size += 1
		ids[planet.planet_id] = true
		if memory_ids.has(planet.planet_memory_fragment.fragment_id):
			return false
		memory_ids[planet.planet_memory_fragment.fragment_id] = true
		for fragment in planet.memory_fragment_drops:
			if fragment == null or not fragment.is_valid_definition() or memory_ids.has(fragment.fragment_id):
				return false
			memory_ids[fragment.fragment_id] = true
	return not planets.is_empty() and current_group_size >= 5 and current_group_size <= 8
