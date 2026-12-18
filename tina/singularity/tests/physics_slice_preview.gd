extends Node

## physics 미리보기 하네스(실행 확인 전용, 러너 대상 아님). 본 게임 씬(main.tscn)을 그대로 쓴다
## (architect 연결 완료: player_body.gd, polar_camera.gd, bootstrap PlatformField, WorldDisplay).
## 실행: <godot> --path tina/singularity res://tests/physics_slice_preview.tscn -- [인자]
## 인자(-- 뒤, 반경은 GDD 고도 단위):
##   --start-r=900 --start-theta-deg=0 : 그 고도로 순간 이동. --stand=1 이면 발 밑에 추락 없는 앵커를 깐다
##   --shelter-h=13 : 발 밑을 쉘터(H px)로 깐다(--stand와 함께)
##   --shots=1.0@C:/tmp/a.png;2.0@C:/tmp/b.png --quit-after=3.0
##   --penrose-demo=1 : 잔해를 든 채 아래가 빈 곳에서 떨어뜨림. --press-jump-at=1.3 : 그 시각에 Space
##   --hold=0.6 : Space 누르는 시간(기본 0.05). --crouch-at=1.0 : 그 시각부터 Space 홀드(공중 웅크림)
##   --tactical=1 : 시작하자마자 Z. --k=0.625 : world_px_per_unit 시험값

const MAIN := preload("res://scenes/main.tscn")

var main: Node
var field: PlatformField
var player: PlayerBody
var args := {}
var _t := 0.0
var _shots: Array = [] ## [시각, 경로]
var _jump_state := 0
var _apex := 0.0
var _base_r := 0.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var kv := a.trim_prefix("--").split("=", true, 1)
			args[kv[0]] = kv[1]
	if args.has("k"):
		WorldScale.set_px_per_unit(float(args["k"]))
	main = MAIN.instantiate()
	add_child(main)
	player = main.get_node("%Player") as PlayerBody
	field = main.platform_field
	var start_theta := deg_to_rad(float(args.get("start-theta-deg", "0")))
	var demo: bool = args.get("penrose-demo", "") == "1"
	if args.has("start-r"):
		var start_r := float(args["start-r"])
		if args.get("stand", "") == "1":
			var kind := &"shelter" if args.has("shelter-h") else &"anchor"
			var p := field.spawn_platform(kind, WorldScale.to_px(start_r), start_theta)
			p.infall_drift = 0.0
			if args.has("shelter-h"):
				p.shelter_clearance = float(args["shelter-h"])
				p._build_children()
			# 같은 고도 근처 다른 발판 치우기(시연 무대)
			for q in field.platforms:
				if q != p and absf(q.orbit_r - p.orbit_r) < 60.0 and absf(PolarMath.wrap_angle(q.orbit_theta - start_theta)) < 0.2:
					q.shatter()
			player.place_at_polar(start_r + float(args.get("drop-px", "1.5")) / WorldScale.px_per_unit, start_theta) # --drop-px=40: 발판 위 몇 px에서 떨어뜨릴지
		else:
			player.place_at_polar(start_r, start_theta)
	if demo:
		var start_r := float(args.get("start-r", str(GameData.data.gravity.r_start)))
		var d := field.attach_debris(field.platforms[1], false)
		d.pick_up()
		player.held_debris = d
		for k in 90:
			var th := start_theta + deg_to_rad(20.0 + 4.0 * k)
			player.place_at_polar(start_r, th)
			if player.in_shaft():
				break
		for p in field.platforms:
			if p.orbit_r < player.position.length() and absf(PolarMath.wrap_angle(p.orbit_theta - player.theta)) < 0.21:
				p.shatter()
	if args.get("tactical", "") == "1":
		main.get_node("%Camera").set_tactical(true)
	for item in String(args.get("shots", "")).split(";", false):
		var parts := item.split("@", true, 1)
		_shots.append([float(parts[0]), parts[1]])

func _process(delta: float) -> void:
	_t += delta
	if player.grounded_on != null:
		_base_r = player.position.length()
		_apex = _base_r
	else:
		_apex = maxf(_apex, player.position.length())
	if args.has("crouch-at") and _t >= float(args["crouch-at"]) and not Input.is_action_pressed(&"jump"):
		Input.action_press(&"jump")
	if args.has("press-jump-at-r") and _jump_state == 0 and player.r < float(args["press-jump-at-r"]):
		args["press-jump-at"] = _t - 0.001 # 숫자로(문자열 반올림 때문에 다시 걸리지 않게)
		if args.has("shot-at-press"):
			_shots.push_front([_t, String(args["shot-at-press"])])
	if args.has("press-jump-at"):
		var at := float(str(args["press-jump-at"])) if args["press-jump-at"] is String else float(args["press-jump-at"])
		var hold := float(args.get("hold", "0.05"))
		if _jump_state == 0 and _t >= at:
			Input.action_press(&"jump")
			_jump_state = 1
		elif _jump_state == 1 and _t >= at + hold:
			Input.action_release(&"jump")
			_jump_state = 2
	if not _shots.is_empty() and _t >= _shots[0][0]:
		var shot: Array = _shots.pop_front()
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path: String = shot[1]
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		img.save_png(path)
		var display: WorldDisplay = main.get_node("%World")
		print("SHOT t=%.2f r=%.0fGDD pos=%.0fpx θ=%.1f° grounded=%s rise=%.0fpx(max %.0f) h=%d w=%d stretch=%.2f compressed=%s buffer=%s world=%s held=%s power=%.2f scale=%.2f last=%s -> %s" % [
			_t, player.r, player.position.length(), rad_to_deg(player.theta), player.grounded_on != null,
			player.position.length() - _base_r, _apex - _base_r, player.visible_height(), roundi(player.body_width), player.stretch, player.compressed,
			display.requested, display.world_size, player.held_debris != null, player.penrose_power, SimClock.dive_scale, player.last_penrose, path])
	if args.has("quit-after") and _t >= float(args["quit-after"]):
		get_tree().quit()
