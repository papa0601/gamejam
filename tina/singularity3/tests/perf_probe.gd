extends SceneTree

## 성능 측정: 메인 씬, 고정 시드, 타이틀을 넘기고 D를 누른 채 10초 뒤 Performance 값과 노드 분포를 찍는다.
## 실행: Godot --headless --path tina/singularity3 -s res://tests/perf_probe.gd

var game: Node

func _initialize() -> void:
	seed(12345)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _key(code: Key, down: bool) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.physical_keycode = code
	k.pressed = down
	Input.parse_input_event(k)

func _run() -> void:
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await _frames(10)
	game = main.get_node("World/WorldView/WorldViewport/GameScene")
	_key(KEY_D, true)
	await _frames(3)
	_key(KEY_D, false)
	await _frames(3)
	_key(KEY_D, true)
	var start: int = Time.get_ticks_msec()
	var proc_sum: float = 0.0
	var place_sum: int = 0
	var frames: int = 0
	var tp_sum: float = 0.0
	while Time.get_ticks_msec() - start < 10000:
		var before: int = game.place_calls
		var t0: int = Time.get_ticks_usec()
		await process_frame
		proc_sum += float(Time.get_ticks_usec() - t0)
		tp_sum += Performance.get_monitor(Performance.TIME_PROCESS)
		place_sum += game.place_calls - before
		frames += 1
	_key(KEY_D, false)
	var shown: int = 0
	for pa in game.platform_art:
		if pa.visible:
			shown += 1
	print("VIEW zoom=%.3f radius=%.0f title=%s shown=%d player_r=%.0f" % [game.view["zoom"], game.view["radius"], game.title.shown, shown, game.player.radius])
	print("PERF frames=%d avg_frame_ms=%.2f TIME_PROCESS_avg_ms=%.2f nodes=%d objects=%d place_per_frame=%.1f art=%d" % [
		frames, proc_sum / frames / 1000.0, tp_sum / frames * 1000.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT),
		float(place_sum) / frames, game.platform_art.size()])
	var by_type: Dictionary = {}
	var by_parent: Dictionary = {}
	_count(root, by_type, by_parent)
	print("TYPES ", _top(by_type, 10))
	print("PARENTS ", _top(by_parent, 14))
	var art_nodes: int = 1 + game.junk.batch.get_child_count()  # [singularity3] 발판 배치 1 + 고철 배치 1
	art_nodes += 1
	print("BATCH platform_pieces=%d junk_pieces=%d" % [game.platform_batch.size(), game.junk.batch.size()])
	var w: Dictionary = {}
	for c in game.world.get_children():
		var tex: String = ""
		if c is Sprite2D and c.texture != null:
			tex = c.texture.resource_path.get_file()
		var k: String = "%s[%s]kids=%d" % [c.get_class(), tex, c.get_child_count()]
		w[k] = int(w.get(k, 0)) + 1
	print("ART nodes=%d  WORLD %s" % [art_nodes, _top(w, 12)])
	quit(0)

func _count(n: Node, by_type: Dictionary, by_parent: Dictionary) -> void:
	by_type[n.get_class()] = int(by_type.get(n.get_class(), 0)) + 1
	var p: Node = n.get_parent()
	if p != null:
		var key: String = "%s(%s)" % [p.name, p.get_class()]
		var s: Script = p.get_script()
		if s != null:
			key += ":" + s.resource_path.get_file()
		by_parent[key] = int(by_parent.get(key, 0)) + 1
	for c in n.get_children():
		_count(c, by_type, by_parent)

func _top(d: Dictionary, n: int) -> String:
	var keys: Array = d.keys()
	keys.sort_custom(func(a, b): return d[a] > d[b])
	var out: PackedStringArray = []
	for i in mini(n, keys.size()):
		out.append("%s=%d" % [keys[i], d[keys[i]]])
	return ", ".join(out)
