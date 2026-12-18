extends "res://tests/support/test_case.gd"

## R 재시작(장면 재생성) 후 오토로드 신호 연결이 늘어나지 않는지. bootstrap._exit_tree가 연결을 끊는다.

const WATCHED := [&"altitude_changed", &"ending_triggered", &"log_buoy_read", &"l3_revealed", &"player_fell_into_horizon",
	&"beam_energy_changed", &"player_landed", &"platforms_fused"]

func _count(bus: Node) -> int:
	var total := 0
	for sig in WATCHED:
		total += bus.get_signal_connection_list(sig).size()
	return total

func run() -> void:
	var bus := tree.root.get_node("EventBus")
	var baseline := _count(bus)
	for i in 3:
		var main: Node = load("res://scenes/main.tscn").instantiate()
		tree.root.add_child(main)
		await tree.process_frame
		check(_count(bus) > baseline, "장면이 있는 동안 연결됨 (%d회차)" % i)
		main.queue_free()
		await tree.process_frame
		check_eq(_count(bus), baseline, "장면 제거 후 연결 원상복구 (%d회차)" % i)

	var scene := load("res://scenes/main.tscn") as PackedScene
	tree.change_scene_to_packed(scene)
	await tree.scene_changed
	var original_id := tree.current_scene.get_instance_id()
	var before_restart := _count(bus)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_R
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	for i in 5:
		await tree.process_frame
		if tree.current_scene != null and tree.current_scene.get_instance_id() != original_id:
			break
	var release := InputEventKey.new()
	release.physical_keycode = KEY_R
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	check(tree.current_scene != null and tree.current_scene.get_instance_id() != original_id, "실제 R 입력 경로로 본 씬 재시작")
	check_eq(_count(bus), before_restart, "R 재시작 뒤 오토로드 연결 수 유지")
	tree.unload_current_scene()
	await tree.process_frame
	check_eq(_count(bus), baseline, "R 테스트 씬 제거 후 연결 원상복구")
