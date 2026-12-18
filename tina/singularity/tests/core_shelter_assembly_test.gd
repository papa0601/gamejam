extends "res://tests/support/test_case.gd"

## ShelterAssembly(쉘터 그림 조립): 모든 지원 폭(96~168)·검증 높이(13~25)에서 정수 타일이 빈틈·겹침 없이 폭을 채우는지,
## 바닥 윗면 y=0 / 천장 아랫변 y=-H, 게이트 상태 전환, 원점(가운데/왼쪽), bootstrap 판정 연결.

func run() -> void:
	var shelter := ShelterAssembly.new()
	check(shelter.is_ready_to_draw(), "조립 계약·시트 로드 (res://assets/imported/shelter/)")
	if not shelter.is_ready_to_draw():
		shelter.free()
		return
	var bad := PackedStringArray()
	for w in range(96, 169):
		for h in range(13, 26):
			shelter.width = w
			shelter.clearance = h
			shelter.centered = false
			var err := _check_layout(shelter.tile_layout(), w, h)
			if not err.is_empty():
				bad.append("W%d H%d: %s" % [w, h, err])
	check(bad.is_empty(), "W 96~168 × H 13~25 정수 타일 배치 (%d건 오류: %s)" % [bad.size(), ", ".join(bad.slice(0, 3))])
	# 원점: 가운데면 바닥 윗면 가운데
	shelter.width = 129
	shelter.clearance = 21
	shelter.centered = true
	var xs: Array[int] = []
	for item in shelter.tile_layout():
		xs.append(item.dest.position.x)
	check_eq(xs.min(), -64, "가운데 원점: 왼쪽 끝 = -floor(W/2)")
	# 게이트 상태
	shelter.set_clearance(false, true)
	var tiles := shelter.tile_layout().map(func(i: Dictionary) -> StringName: return i.tile)
	check(tiles.has(&"gate_over_left") and tiles.has(&"gate_over_right") and not tiles.has(&"gate_pass_left"), "진입 불가 → 초과 X 게이트")
	shelter.set_clearance(true)
	tiles = shelter.tile_layout().map(func(i: Dictionary) -> StringName: return i.tile)
	check(tiles.has(&"gate_pass_left") and not tiles.has(&"gate_over_right"), "진입 가능 → 통과 화살표 게이트")
	check_eq(shelter.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "Nearest")
	shelter.free()

	# bootstrap 연결: 월드에 붙은 ShelterAssembly도 쉘터 판정을 받는다
	var root: Window = tree.root
	var save = root.get_node("SaveService")
	save.use_path("user://test/shelter_assembly.json")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await tree.process_frame
	main.get_node("%Player").set_physics_process(false)
	var attached := ShelterAssembly.new()
	main.get_node("%Platforms").add_child(attached)
	root.get_node("EventBus").shelter_clearance_changed.emit(false)
	check(not attached.can_enter, "bootstrap → ShelterAssembly.set_clearance(false)")
	root.get_node("EventBus").shelter_clearance_changed.emit(true)
	check(attached.can_enter, "bootstrap → ShelterAssembly.set_clearance(true)")
	main.queue_free()
	await tree.process_frame
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)

## 한 행(바닥/천장)이 [0, W)를 빈틈·겹침 없이 정수로 채우는지, y 위치가 계약과 같은지.
func _check_layout(items: Array[Dictionary], w: int, h: int) -> String:
	for row in [["floor", 0], ["ceiling", -h - 14]]:
		var covered := PackedByteArray()
		covered.resize(w)
		for item in items:
			var tile := String(item.tile)
			if not tile.begins_with(row[0]):
				continue
			var dest: Rect2i = item.dest
			if dest.position.y != row[1] or dest.size.y != 14:
				return "%s y=%d" % [tile, dest.position.y]
			if dest.size.x != item.src.size.x:
				return "%s 배율 ≠ 1" % tile
			for x in range(dest.position.x, dest.end.x):
				if x < 0 or x >= w or covered[x] == 1:
					return "%s x=%d 겹침/범위" % [tile, x]
				covered[x] = 1
		if covered.count(0) > 0:
			return "%s 빈 열 %d" % [row[0], covered.count(0)]
	var gates := items.filter(func(i: Dictionary) -> bool: return String(i.tile).begins_with("gate_"))
	if gates.size() != 2 or gates.any(func(i: Dictionary) -> bool: return i.dest.position.y != -h - 14):
		return "게이트 위치"
	return ""
