extends SceneTree

## 창 모드 캡처 도구(러너 대상 아님: *_test.gd가 아니다). main.tscn을 그대로 띄우고 몇 상태에서 화면을 저장한다.
## 실행: <Godot GUI 또는 콘솔> --path tina/singularity --resolution 1920x1080 --script res://tests/capture_main_scene.gd
## 출력: user://test_output/main_capture/*.png (DEV_RULES §4). 콘솔에 각 파일의 절대 경로와 월드 표시 상태를 찍는다.

const OUT_DIR := "user://test_output/main_capture"

var main: Node
var display: WorldDisplay

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var save = root.get_node("SaveService")
	save.use_path("user://test/main_capture.json")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	display = main.get_node("%World")
	var player := main.get_node("%Player")
	await _settle(90)
	await _shot("01_start")
	main.get_node("%Camera").set_tactical(true)
	await _settle(30)
	await _shot("02_start_tactical")
	main.get_node("%Camera").set_tactical(false)
	player.place_at_polar(2000.0, 0.0)
	await _settle(60)
	await _shot("03_r2000")
	main.get_node("%Camera").set_tactical(true)
	await _settle(30)
	await _shot("04_r2000_tactical")
	main.get_node("%Camera").set_tactical(false)
	player.place_at_polar(1500.0, deg_to_rad(140.0))
	await _settle(60)
	await _shot("05_theta140_dark")
	save.delete_save()
	save.use_path(save.DEFAULT_SAVE_PATH)
	quit()

func _settle(frames: int) -> void:
	for i in frames:
		await process_frame

func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := OUT_DIR.path_join(label + ".png")
	image.save_png(path)
	var player := main.get_node("%Player")
	print("CAPTURE %s  window=%s target=%s world=%s scale=%d rect=%s r=%.0f θ=%.1f°" % [
		ProjectSettings.globalize_path(path), root.size, image.get_size(), display.world_size, display.output_scale,
		display.display_rect, player.r, rad_to_deg(player.theta)])
