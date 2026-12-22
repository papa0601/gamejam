extends SceneTree

## [singularity3] 노드 집계: 부모별·종류별로 몇 개가 있는지, 그중 보이는 것은 몇 개인지 찍는다.
## 실행: Godot --headless --path tina/singularity3 -s res://tests/node_census.gd

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	for i in 20:
		await process_frame
	var game: Node = main.get_node("World/WorldView/WorldViewport/GameScene")
	var names := {}
	for key in game.assets.textures:
		names[game.assets.textures[key]] = key
	for host in [game, game.world, game.front, game.background_debris.layer]:
		var tally := {}
		for c in host.get_children():
			var what: String = c.get_class()
			if c.get_script() != null:
				what += ":" + String(c.get_script().resource_path).get_file()
			if c is Sprite2D and c.texture != null:
				what += "[%s%s]" % [names.get(c.texture, c.texture.get_class()), " add" if c.material != null else ""]
			var t: Array = tally.get(what, [0, 0])
			t[0] += 1
			if c is CanvasItem and c.visible:
				t[1] += 1
			tally[what] = t
		print("CENSUS %s: %s" % [host.name, tally])
	print("CENSUS total nodes=%d" % Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	quit(0)
