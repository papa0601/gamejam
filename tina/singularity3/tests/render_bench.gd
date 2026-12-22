extends SceneTree

## [singularity3] 실제 렌더링 성능 측정(창 필요, 헤드리스 불가). 수직동기화를 끄고 구간별 프레임 시간·그리기 호출·노드 수를 잰다.
## 실행: Godot --windowed --position 6000,0 --path tina/singularity3 -s res://tests/render_bench.gd [-- --shots=<폴더>]
## --shots=<폴더>: 구간마다 <폴더>/<구간>.png 저장. --fixed-fps 60과 같이 쓰면 같은 순간을 찍어 전후 비교를 할 수 있다

const WARM := 90
const FRAMES := 300

func _initialize() -> void:
	seed(12345)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _measure(label: String, game: Node, world_vp: SubViewport) -> void:
	await _frames(WARM)
	var times: Array[float] = []
	var calls := 0.0
	var cpu := 0.0
	var gpu := 0.0
	var script_us := 0.0
	var before := Time.get_ticks_usec()
	for i in FRAMES:
		await process_frame
		var now := Time.get_ticks_usec()
		times.append(float(now - before) / 1000.0)
		before = now
		calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(world_vp.get_viewport_rid())
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(world_vp.get_viewport_rid())
	# 그리기 목록을 만드는 스크립트 비용만 따로(같은 상태로 200번)
	var project_cb := Callable(game, "project")
	var t0 := Time.get_ticks_usec()
	for i in 200:
		game.cells.draw_cells(game.clock, float(game.view["zoom"]))
		game.booster.draw_visuals(game.player, float(game.view["zoom"]), project_cb)
	script_us = float(Time.get_ticks_usec() - t0) / 200.0
	times.sort()
	print("BENCH %-8s median=%.2fms p95=%.2fms draw_calls=%.0f vp_cpu=%.3fms vp_gpu=%.3fms cells+debris_script=%.0fus nodes=%d" % [
		label, times[FRAMES / 2], times[int(FRAMES * 0.95)], calls / FRAMES, cpu / FRAMES, gpu / FRAMES, script_us,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			await RenderingServer.frame_post_draw
			world_vp.get_texture().get_image().save_png("%s/%s.png" % [arg.trim_prefix("--shots="), label])

func _run() -> void:
	root.get_node("SaveService").use_path("user://test/bench.json", false)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_size(Vector2i(1920, 1080))
	# 화면 밖 + 포커스 없음: 사용 중인 키보드·마우스가 게임에 섞이면 측정이 틀어진다
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_MOUSE_PASSTHROUGH, true)
	DisplayServer.window_set_position(Vector2i(6000, 0))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var t0 := Time.get_ticks_msec()
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	(main.get_node("World/WorldView") as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	(main.get_node("World/WorldView") as Node).set_process_input(false)
	(main.get_node("World/WorldView/WorldViewport/GameScene") as Node).set_process_input(false)
	(main.get_node("World/WorldView/WorldViewport/GameScene") as Node).set_process_unhandled_input(false)
	await _frames(2)
	print("BENCH load=%dms" % (Time.get_ticks_msec() - t0))
	var vp: SubViewport = main.get_node("World/WorldView/WorldViewport")
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var game: Node = vp.get_node("GameScene")
	await _measure("title", game, vp)
	game._skip_to_flight()
	game.restart()
	await _measure("flight", game, vp)
	game.act2.skip_to(false)
	await _measure("act2", game, vp)
	quit(0)
