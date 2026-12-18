extends SceneTree

## 중력총 창 모드 캡처. main.tscn에 조립된 GravityGun으로 접지·공중 빔과 커서 및 잔광을 저장한다.
## 실행: <Godot GUI> --path tina/singularity --resolution 1920x1080 --script res://tests/gravgun_capture.gd
## 출력: user://test/gravgun_capture/*.png

var main: Node
var player: Node2D
var gun ## GravityGun (스크립트 모드는 오토로드보다 먼저 컴파일되므로 실행 중 load()로만 참조)
var input := {"repel": false, "attract": false, "aim": Vector2.ZERO}
var out_dir := ""
var target: Node2D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	out_dir = "user://test/gravgun_capture"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var save = root.get_node("SaveService")
	save.use_path("user://test/gravgun_capture.json")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	player = main.get_node("%Player")
	gun = main.get_node("%Effects/GravityGun")
	gun.auto_input = false
	physics_frame.connect(_tick)
	await _frames(90)

	# 1) 접지 인력 + 시안 십자선
	target = _nearest_target(false)
	print("grounded=%s target=%s" % [player.is_grounded(), target])
	input.attract = true
	await _frames(24)
	await _shot("01_ground_pull_crosshair")
	input.attract = false
	await _frames(4)
	await _shot("02_ground_release_afterglow")
	await _frames(30)

	# 2) 공중 척력 + 호박 괄호(반동 중)
	player.place_at_polar(player.r + 70.0, player.theta)
	await _frames(2)
	target = _nearest_target(true) # 공중: 플레이어보다 바깥(화면 위) 발판을 밀어 몸이 아래로 반동받는 장면
	print("airborne=%s target=%s" % [not player.is_grounded(), target])
	input.repel = true
	await _frames(14) # START 7프레임(24fps) 뒤 LOOP가 보이게
	await _shot("03_air_push_brackets")
	input.repel = false
	await _frames(3)
	await _shot("04_air_release_afterglow")
	# 3) 공중 대기 커서(산호 괄호)
	target = null
	player.place_at_polar(player.r + 120.0, player.theta)
	input.aim = player.position + player.position.normalized() * 60.0
	await _frames(2)
	await _shot("05_air_idle_cursor")

	physics_frame.disconnect(_tick)
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)
	quit()

func _tick() -> void:
	if target != null and is_instance_valid(target):
		input.aim = target.world_position()
	gun.simulate(load("res://scripts/physics/sim_clock.gd").step(1.0 / 60.0), input)

func _nearest_target(outward_only: bool) -> Node2D:
	var targeting = load("res://scripts/gravgun/beam_targeting.gd")
	var best: Node2D = null
	var best_d := INF
	for p in gun.field.get_platforms():
		if p == gun.grounded_platform() or p.removed:
			continue
		if outward_only and (p.world_position() - player.position).dot(player.position.normalized()) < 10.0:
			continue
		var d: float = p.world_position().distance_to(player.position)
		if d < best_d and d > 30.0 and d < targeting.range_for(p, gun.settings) * 0.8:
			best_d = d
			best = p
	return best

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := out_dir.path_join(label + ".png")
	image.save_png(path)
	# 커서 확대(월드 버퍼 48×48 → 8배, Nearest)
	var buf: Image = gun.get_viewport().get_texture().get_image()
	var c: Vector2i = Vector2i(gun.reticle.position) - Vector2i(24, 24)
	c = c.clamp(Vector2i.ZERO, buf.get_size() - Vector2i(48, 48))
	var crop := buf.get_region(Rect2i(c, Vector2i(48, 48)))
	crop.resize(384, 384, Image.INTERPOLATE_NEAREST)
	crop.save_png(out_dir.path_join(label + "_cursor_x8.png"))
	if OS.get_environment("GRAVGUN_DEBUG") != "" and target != null:
		print("  ghost=%s pv=%s acc=%s player_v=%s" % [gun.ghost_points(), target.get_polar_velocity(), gun.last_beam_accel, player.velocity])
	print("CAPTURE %s  grounded=%s beaming=%s energy=%.1f beam_visible=%s" % [path, gun.is_player_grounded(), gun.is_beaming(), gun.energy, gun.beam_visual.visible])
