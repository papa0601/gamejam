class_name GameScene
extends Node2D

const VIEW_W: float = 960.0
const VIEW_H: float = 540.0

const TURN_FOLLOW: float = 10.0
const ZOOM_FOLLOW: float = 4.0
const REACH_FOLLOW: float = 14.0
const LOOK_DOWN_FOLLOW: float = 3.0
const LOOK_DOWN_MARGIN: float = 60.0
const LOOK_DOWN_TOP: float = 165.0
const CLOSE_ZOOM: float = 0.74
const CLOSE_FOLLOW: float = 2.5
const TOP_MARGIN: float = 70.0
## 비행 구간 카메라: 떨어지면 아래를 먼저 보여 주고(LEAD), 솟을 때는 위를 비운다
const SKY_LEAD: float = 330.0
const SKY_LEAD_FOLLOW: float = 3.0
const SKY_FOLLOW: float = 8.0
const SKY_UP_FOLLOW: float = 6.0
const SKY_UP_MOST: float = 1250.0
const SKY_TOP: float = 60.0
const SKY_LOW: float = 400.0

const LOUD_FALL: float = 700.0

const WARM_LIGHT: int = 0xff9a4a
const COOL_LIGHT: int = 0xa9d4ff
const DANGER_TINT: int = 0xff7060
const BACK_TINT: int = 0x7d8bb5
const BACK_TINT_COLOR: Color = Color(0x7d / 255.0, 0x8b / 255.0, 0xb5 / 255.0)
const DANGER_LIGHT: int = 0xff5040

@onready var camera: Camera2D = $Camera2D

var assets: AssetsData
var rings: Rings
var sound: TinaSoundBridge
var ambience: AmbienceAudio

var view: Dictionary = {}
var hole: Chase

var backdrop_rect: ColorRect
var backdrop_mat: ShaderMaterial
var blackhole_rect: ColorRect
var blackhole_mat: ShaderMaterial

var background_debris: BackgroundDebris
var world: Node2D
var front: Node2D
var lab: Lab
var orbits: Orbits
var platform_art: Array[PlatformArt] = []
var platform_batch: SpriteBatch  ## [singularity3] 모든 발판 그림을 그리는 노드 1개
var place_calls: int = 0  ## 측정용(tests/perf_probe.gd)
var _debris_items: Array[Dictionary] = []
const ART_CULL_MARGIN: float = 160.0  ## 화면 픽셀 여유(흔들림 포함)
const ART_CULL_EXTENT: float = 220.0  ## 발판 그림이 중심선에서 벗어나는 최대 월드 거리
var junk: Junk
var cells: Cells
var booster: Booster
var impact: Impact
var dust: ParticleSystem
var jet: ParticleSystem
var player_glow: Sprite2D
var boost_fx: BoostFx
var wave: GravityWave
var shelters: Shelters
var chips: Chips
var warning: Warning
var captions: Captions
var player: Player
var opening: Opening
var gun: GravityGun
var reaction_toggle: ReactionToggle
var fork: GamePlatform
var exits: Exits
var radar: Radar
var rests: Rests
var sky_orbits: SkyOrbits
var quake: Quake
var logs: Logs
var wake_alarm: WakeAlarm
var ending: Ending
var title: TitleScreen
var credits: CreditsScreen  ## [singularity3] 크레딧 화면(타이틀 "크레딧" 버튼)
var settings: SettingsMenu  ## [singularity3] 설정창(타이틀 "설정" 버튼 / 게임 중 Esc)
var act2: Act2

var fade_layer: CanvasLayer
var fade_rect: ColorRect

var leftover: float = 0.0
var clock: float = 0.0
var wall_time: float = 0.0
var landed_on: GamePlatform = null
var fell_at: float = 0.0
var flight_apex: float = 0.0

var _shake_time: float = 0.0
var _shake_intensity: float = 0.0
var _camera_tween: Tween = null
var _fade_tween: Tween = null
var _swallow_tween: Tween = null


## [singularity3] 발판 그림 = 데이터만(노드 없음). 보이는 발판의 조각을 GameScene.platform_batch(SpriteBatch 1개)에 넣어 그린다.
## (이전: 발판 하나 = Holder 노드 하나, 639개)
class PlatformArt extends RefCounted:
	const SEAM_FPS: float = 4.5

	class Piece extends RefCounted:
		var quads: Array[Dictionary] = []  ## 프레임별 조각(AssetsData.frame_quad 캐시)
		var frame: int = 0
		var offset: float = 0.0
		var seam: bool = false
		var home: float = 1.0
		var xform: Transform2D = Transform2D.IDENTITY
		var scale: float = 1.0
		var col: Color = Color.WHITE

	var scene: GameScene
	var platform: GamePlatform
	var weight: String
	var order: int
	var placed: Array[Piece] = []
	var built: float = 0.0
	var visible: bool = false
	var shake: Vector2 = Vector2.ZERO  ## 중력장 흔들림(Quake)이 주는 월드 오프셋
	var _drawn: Vector4 = Vector4(NAN, NAN, NAN, NAN)
	var _drawn_seam: int = -1
	var _drawn_path: bool = false

	func _init(game_scene: GameScene, plat: GamePlatform, ord: int) -> void:
		scene = game_scene
		platform = plat
		weight = plat.weight
		order = ord

	## 길이가 바뀌면 조각 목록만 다시 계산한다
	func _build() -> void:
		built = platform.length
		placed.clear()
		_drawn = Vector4(NAN, NAN, NAN, NAN)
		var chosen: Dictionary = scene.assets.choose_pieces(built, weight, order)
		var pieces: Array = chosen["pieces"]
		var sc: float = float(chosen["scale"])
		var left: float = -built * 0.5
		for piece in pieces:
			var w: float = float(piece["width"])
			_add(String(piece["sheet"]), int(piece["frame"]), piece["origin"], left + (w * sc) * 0.5, false, sc)
			left += w * sc
		if weight == "light":
			_fit()

	func _fit() -> void:
		_add("join-ends", 0, AssetsData.JOIN_ENDS[0], -built * 0.5, false, 1.0)
		_add("join-ends", 1, AssetsData.JOIN_ENDS[1], built * 0.5, false, 1.0)
		for i in range(1, platform.mass):
			_add("join-seam", 0, AssetsData.JOIN_SEAM, (float(i) / float(platform.mass) - 0.5) * built, true, 1.0)

	## AssetsData.set_sprite_frame(centered=false, offset=-origin*프레임)과 같은 영역. 이음새는 두 프레임을 번갈아 쓴다
	func _add(sheet: String, frame_idx: int, origin: Vector2, offset: float, seam: bool, home: float) -> void:
		var pc: Piece = Piece.new()
		pc.quads.append(scene.assets.frame_quad(sheet, frame_idx, origin))
		if seam:
			pc.quads.append(scene.assets.frame_quad(sheet, frame_idx + 1, origin))
		pc.offset = offset
		pc.seam = seam
		pc.home = home
		pc.scale = home
		placed.append(pc)

	## 위치를 갱신하고 보이는지 돌려준다(보이면 emit으로 배치에 넣는다)
	func place() -> bool:
		scene.place_calls += 1
		var angle: float = platform.angle
		var depth: float = platform.depth
		var r: float = platform.radius + GimmickTuning.ORBIT_RISE * depth if platform.radius != INF else INF
		var near: float = 1.0 - 0.45 * depth
		if built != platform.length:
			_build()
		visible = r != INF and scene.sees(angle, platform.radius)
		if not visible:
			return false
		var seam_frame: int = int(floor(scene.clock * SEAM_FPS)) % 2
		var key: Vector4 = Vector4(angle, r, near, depth)
		var has_path: bool = platform.path.is_valid()
		if key == _drawn and seam_frame == _drawn_seam and has_path == _drawn_path:
			return true
		_drawn = key
		_drawn_seam = seam_frame
		_drawn_path = has_path
		var col: Color = Color.WHITE
		if depth > 0.0:
			col = BACK_TINT_COLOR
			col.a = 0.75 - 0.3 * depth
		for pc in placed:
			if pc.seam:
				pc.frame = mini(seam_frame, pc.quads.size() - 1)
			var middle: float = angle + (pc.offset * near) / r
			if has_path:
				pc.scale = pc.home * near
				pc.col = col
			pc.xform = Transform2D(middle, Vector2(pc.scale, pc.scale), 0.0, Vector2(sin(middle) * r, -cos(middle) * r))
		return true

	func emit(batch: SpriteBatch) -> void:
		for pc in placed:
			var xf: Transform2D = pc.xform
			xf.origin += shake
			batch.add(pc.quads[pc.frame], xf, pc.col)


func _ready() -> void:
	# [singularity3] 설정창이 트리를 일시정지하면 게임만 멈춘다(부모 World 계층은 ALWAYS라 입력·표시는 계속)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	assets = AssetsData.new()
	rings = Rings.new()

	sound = TinaSoundBridge.new()  # [merge] tina AudioManager로 보냄
	add_child(sound)
	ambience = AmbienceAudio.new()
	ambience.sound_ref = sound
	add_child(ambience)

	view = {
		"x": VIEW_W * 0.5,
		"y": 0.0,
		"angle": 0.0,
		"sway": 0.0,
		"radius": 0.0,
		"reach": 0.0,
		"zoom": 1.0,
		"look_down": 0.0,
		"close": 0.0,
		"sky": 0.0,
		"lead": 0.0,
		"up": 0.0,
	}
	hole = Chase.new(self, rings)

	# 1. Backdrop shader
	backdrop_rect = _make_shader_rect("res://shaders/backdrop.gdshader")
	backdrop_mat = backdrop_rect.material
	add_child(backdrop_rect)

	# 2. Background debris
	background_debris = BackgroundDebris.new(assets, self)

	# 3. World container (origin = black hole center)
	world = Node2D.new()
	add_child(world)
	lab = Lab.new(self, world, rings)
	orbits = Orbits.new(world, rings.orbits)
	sky_orbits = SkyOrbits.new(self, world, rings.platforms)

	platform_batch = SpriteBatch.create(world, "PlatformBatch")
	var weight_counts: Dictionary = {}
	var junk_platforms: Array[GamePlatform] = []
	for p in rings.platforms:
		var ord: int = int(weight_counts.get(p.weight, 0))
		weight_counts[p.weight] = ord + 1
		if p.junk > 0.0:
			junk_platforms.append(p)
		else:
			platform_art.append(PlatformArt.new(self, p, ord))
	junk = Junk.new(self, world, junk_platforms)
	cells = Cells.new(self, world, rings.cell_spots)
	logs = Logs.new(self, world, rings)
	rests = Rests.new(self, world, rings.platforms)

	var booster_hud: Graphics2D = Graphics2D.new()
	booster = _create_booster(booster_hud)
	impact = Impact.new(self)

	# 4. BlackHole shader (in front of world)
	blackhole_rect = _make_shader_rect("res://shaders/blackhole.gdshader")
	blackhole_mat = blackhole_rect.material
	add_child(blackhole_rect)

	# 5. Dust particles (in front of black hole)
	dust = ParticleSystem.new()
	dust.setup_dust(assets.textures["glow"], hole, assets.add_material)
	add_child(dust)

	# Jet particles (inside world, behind black hole)
	jet = ParticleSystem.new()
	jet.setup_jet(assets.textures["glow"], assets.add_material)
	world.add_child(jet)

	# 6. Player glow
	player_glow = assets.make_sprite("glow", 0, Vector2(0.5, 0.5), true)
	player_glow.modulate = Easing.hex_color(COOL_LIGHT)
	add_child(player_glow)

	# 중력장 흔들림: 여기까지 그린 화면을 민다(플레이어와 글자는 그대로)
	quake = Quake.new(self, self)

	# 7. Front container (in front of black hole)
	front = Node2D.new()
	add_child(front)
	boost_fx = BoostFx.new(assets, front, world)

	# 8-11. Gimmick overlays & warning lines
	var wave_platforms: Array[GamePlatform] = []
	for p in rings.platforms:
		if p.wave:
			wave_platforms.append(p)
	wave = GravityWave.new(self, self, wave_platforms)
	shelters = Shelters.new(self, self, rings)
	chips = Chips.new(self, self, rings.platforms)
	warning = Warning.new(self, self, self)
	captions = Captions.new(assets, self)
	logs.add_labels(self)
	wake_alarm = WakeAlarm.new(self, self)

	# 12. Player
	player = Player.new()
	player.setup(assets)
	add_child(player)

	# 13. Booster HUD (on top of player)
	add_child(booster_hud)

	# 14. Opening (GunMoment, prompts, cursor demo)
	opening = Opening.new(self, self, rings)

	# 15. GravityGun
	gun = GravityGun.new(self, self, rings.platforms)

	# 16. Reaction toggle
	reaction_toggle = ReactionToggle.new(self, self)

	# 17. Exits
	fork = rings.find_platform(Flight.PORT)
	radar = Radar.new(self, self)
	exits = Exits.new(self, self, rings, fork)

	# 18. Ending & Title
	ending = Ending.new(self, self, rings)
	title = TitleScreen.new(self, self)
	settings = SettingsMenu.new(self)
	add_child(settings)
	credits = CreditsScreen.new(self)
	add_child(credits)

	# 20. 2막(에르고 링 붕괴)
	act2 = Act2.new(self, world, self)

	# [merge] tina 시각 요소(배경·블랙홀·우주인·빔)를 papa 카메라로 구동
	TinaVisualLink.attach(self)

	# 19. Camera fade overlay
	fade_layer = CanvasLayer.new()
	fade_layer.layer = 20
	add_child(fade_layer)
	fade_rect = ColorRect.new()
	fade_rect.position = Vector2.ZERO
	fade_rect.size = Vector2(VIEW_W, VIEW_H)
	fade_rect.color = Color.BLACK
	fade_rect.modulate.a = 0.0
	fade_rect.visible = false
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade_rect)

	leftover = 0.0
	clock = 0.0
	if "--flight" in OS.get_cmdline_user_args():
		_skip_to_flight()
	restart()
	var user_args: PackedStringArray = OS.get_cmdline_user_args()
	if user_args.has("--act2") or user_args.has("--act2-l3"):
		title.start()
		act2.skip_to(user_args.has("--act2-l3"))


## 확인용: 비행 구간부터 시작 (godot --path . -- --flight)
func _skip_to_flight() -> void:
	title.start()
	opening.checkpoint = fork
	opening.waking = null
	opening.climbed = true
	opening.learned = true
	opening.pickup.state = "done"


func _make_shader_rect(shader_path: String) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.position = Vector2.ZERO
	rect.size = Vector2(VIEW_W, VIEW_H)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(shader_path)
	rect.material = mat
	return rect


func _create_booster(hud_node: Graphics2D) -> Booster:
	return Booster.new(assets, world, hud_node, {
		"hole": hole,
		"spots": rings.debris_spots,
		"sees": func(a: float, r: float) -> bool: return sees(a, r),
		"speed_to_reach": func(from_r: float, to_r: float) -> float:
			return Gravity.speed_to_reach(hole.size, from_r, to_r),
		"in_shaft": func(pl: Player) -> bool:
			return pl.fall_speed > 0.0 and not pl.grounded and not PolarPhysics.has_platform_below(pl, rings.platforms),
		"blocked": func(pl: Player) -> bool:
			return pl.locked or PolarPhysics.jump_comes_first(pl, hole.size, rings.platforms),
		"predict": func(speed: float, scale_at: Callable, steps: int) -> Dictionary:
			return player.predict_launch(
				speed,
				func(step_i: int) -> float: return PolarPhysics.STEP * float(scale_at.call(step_i)),
				hole.size,
				opening.pickup.foresee(),
				steps,
				rings.platforms.filter(func(p: GamePlatform) -> bool: return p.radius != INF and sees(p.angle, p.radius, 3600.0))
			),
	})


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		settings.toggle(title.shown)
		get_viewport().set_input_as_handled()
		return
	# 타이틀의 "아무 키나"는 _unhandled_input에서 받는다(설정 버튼 클릭이 게임 시작으로 새지 않게)
	if title.shown:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		ambience.unlock()
		opening.on_any_key_down()
		var kc: Key = event.keycode
		if kc == KEY_SPACE:
			act2.on_space()
			if not act2.busy:
				player.on_jump_pressed()
				booster.on_space_pressed()
			if ending.ready:
				if act2.active:
					act2.restart_act()
				else:
					back_to_fork()
		elif kc == KEY_E:
			act2.on_interact()
		elif kc == KEY_R:
			if act2.active and not ending.done:
				act2.restart_act()
			else:
				begin_again()
		elif kc == KEY_T:
			reaction_toggle.toggle()
	elif event is InputEventMouseButton and event.pressed:
		ambience.unlock()
		if event.button_index == MOUSE_BUTTON_LEFT:
			opening.pickup.on_left_down()
	elif event is InputEventMouseMotion:
		opening.pickup.on_pointer_move()


func _unhandled_input(event: InputEvent) -> void:
	if not title.shown or settings.is_open:
		return
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
		title.start()


func _process(delta: float) -> void:
	wall_time += delta
	_step_camera_shake(delta)
	if not title.shown:
		leftover += minf(delta, 0.1)
	while leftover >= PolarPhysics.STEP:
		leftover -= PolarPhysics.STEP
		simulate()

	var ts: float = opening.time_scale * act2.time_scale
	clock += delta * ts
	for emitter in [dust, jet, booster.sparks, booster.streaks]:
		emitter.time_scale = ts
		emitter.step_particles(delta)

	_place_world(delta)
	player.update_pose(impact.freeze > 0.0)
	boost_fx.draw_fx(delta * ts, booster, player, player.shape(hole.size))
	ambience.draw_audio(delta, player.center_radius - hole.size, hole.threatening, ending.done)

	var project_cb: Callable = Callable(self, "project")
	orbits.draw_orbits(player, float(view["zoom"]))
	junk.draw_junk(clock, float(view["zoom"]))
	cells.draw_cells(clock, float(view["zoom"]))
	lab.draw_lab(clock, float(view["zoom"]))
	logs.draw_logs(delta, clock)
	rests.draw_rests(clock)
	sky_orbits.draw_orbits(Flight.belt)
	wake_alarm.draw_alarm(delta, opening.waking != null and not title.shown)
	quake.draw_quake(delta, player, project_cb)
	wave.draw_wave(player, view, hole.size, project_cb)
	shelters.draw_shelters(delta, player, float(view["zoom"]), project_cb)
	chips.draw_chips(player, float(view["zoom"]), project_cb, gun)
	warning.draw_warning(hole, player, view, project_cb)
	captions.draw_captions(delta)
	opening.draw_opening(delta, player, booster, float(view["zoom"]), project_cb)
	var gain: float = booster.power(player) if booster.preview != null else 0.0
	gun.draw_gun(delta, player, float(view["zoom"]), project_cb, get_mouse_world(), gain)
	exits.draw_exits(clock, float(view["zoom"]), null if ending.done else opening.checkpoint, project_cb)
	radar.draw_radar(delta, player, hole.size, exits.signs, opening.checkpoint == fork and not ending.done)
	act2.draw_act2(delta, player, float(view["zoom"]), project_cb)
	ending.draw_ending(delta)
	settings.follow_title(title.line_label.modulate.a, title.shown)
	credits.follow_title(title.line_label.modulate.a, title.shown)
	_update_shaders()


func simulate() -> void:
	if ending.done or impact.holds(PolarPhysics.STEP):
		return
	var dt: float = PolarPhysics.STEP * booster.time_scale * opening.time_scale * act2.time_scale
	_step_flight()
	ending.step(PolarPhysics.STEP, player)
	if player.alive:
		hole.step(dt, player, opening.checkpoint)
	var boosted: Variant = booster.step(dt, player)
	if boosted != null:
		impact.play(boosted, player)
		boost_fx.play(boosted, player)
		quake.play(boosted, player)
		flight_apex = float(boosted.get("apex", 0.0))
		gun.release(player, true)
		if boosted["kind"] == "penrose":
			gun.charge(float(boosted["strength"]))
	var carried: bool = opening.step(dt, player)
	if act2.step(dt, player):
		carried = true
	if ending.done:
		return
	var m: Vector2 = get_mouse_world()
	var aim: Dictionary = gun.forced_aim if gun.forced_aim != null else unproject(m.x, m.y)
	gun.step(dt, player, aim, opening.pickup.state == "done" and player.alive)
	_step_platforms(dt)
	if player.alive and not carried:
		shelters.before(player)
		player.step(dt, hole.size, rings.platforms)
		if player.jump_hold > 0.0 and bool(player.controls["jump_held"]):
			_puff()
		var snap: Variant = shelters.after(dt, player, hole.size)
		if snap != null:
			var boost: Dictionary = {"kind": "penrose", "power": 0.4 + 0.6 * float(snap["power"])}
			impact.play(boost, player)
			boost_fx.play(boost, player)
			flight_apex = float(snap["apex"])
		cells.step(dt, player, gun)
		lab.step(player)
		logs.step(player)
		rests.step(player)
		if player.center_radius <= hole.size:
			swallow()
	view["angle"] = float(view["angle"]) + (player.angle_around - float(view["angle"])) * (1.0 - exp(-TURN_FOLLOW * PolarPhysics.STEP))
	booster.after_move(player)
	if player.fall_speed >= 0.0:
		flight_apex = 0.0
	var dive_top: float = player.peak if (booster.held != null and not player.grounded) else 0.0
	var preview_apex: float = float(booster.preview["apex"]) if booster.preview != null else 0.0
	var reach: float = maxf(player.center_radius, maxf(flight_apex, maxf(dive_top, maxf(preview_apex, maxf(opening.pickup.view_reach, act2.view_reach)))))
	view["reach"] = float(view["reach"]) + (reach - float(view["reach"])) * (1.0 - exp(-REACH_FOLLOW * PolarPhysics.STEP))
	view["look_down"] = float(view["look_down"]) + (float(int(hole.swelling)) - float(view["look_down"])) * (1.0 - exp(-LOOK_DOWN_FOLLOW * PolarPhysics.STEP))
	var running: bool = not player.launched and not player.flung and booster.held == null and not hole.active and not opening.checkpoint.wide
	view["close"] = float(view["close"]) + (float(int(running)) - float(view["close"])) * (1.0 - exp(-CLOSE_FOLLOW * PolarPhysics.STEP))
	_follow_sky(maxf(flight_apex, preview_apex))
	if player.alive:
		var wanted: float = player.radius - float(view["lead"])
		var hurry: float = clampf(absf(wanted - float(view["radius"])) / 500.0, 0.0, 1.0) * float(view["sky"])
		view["radius"] = float(view["radius"]) + (wanted - float(view["radius"])) * (1.0 - exp(-lerpf(ZOOM_FOLLOW, SKY_FOLLOW, hurry) * PolarPhysics.STEP))


func _follow_sky(apex: float) -> void:
	var dt: float = PolarPhysics.STEP
	view["sky"] = move_toward(float(view["sky"]), float(int(opening.checkpoint == fork)), dt * 1.5)
	if not player.alive:
		return
	var lead: float = 0.0
	if not player.grounded and gun.target == null:
		lead = SKY_LEAD * smoothstep(200.0, Flight.MAX_FALL, player.fall_speed) * float(view["sky"])
	view["lead"] = float(view["lead"]) + (lead - float(view["lead"])) * (1.0 - exp(-SKY_LEAD_FOLLOW * dt))
	var up: float = clampf(apex - player.center_radius, 0.0, SKY_UP_MOST)
	view["up"] = float(view["up"]) + (up - float(view["up"])) * (1.0 - exp(-SKY_UP_FOLLOW * dt))


## 추격 → 비행: 마지막 펜로즈로 궤도 밖에 나가는 순간 넘어간다. 발판을 밟을 필요는 없다
func _step_flight() -> void:
	var at: String = opening.checkpoint.name
	Flight.open = at in [Flight.FORK, Flight.PORT]
	Flight.belt = at == Flight.PORT
	if Flight.belt and player.grounded:
		Flight.top = maxf(Flight.top, player.radius)
	if at == Flight.FORK:
		Flight.entering = true
		if player.alive and not player.grounded and player.radius > Flight.FLOOR:
			opening.move_on(fork)
			captions.arrive(fork)
			logs.hear(fork)
	elif player.grounded or gun.target != null:
		Flight.entering = false


func _puff() -> void:
	var a: float = player.angle_around
	var r: float = player.radius
	jet.emit_at(sin(a) * r, -cos(a) * r, 2)


func _step_platforms(dt: float) -> void:
	var landing: GamePlatform = player.standing_on if player.grounded else null
	if landing != null and landing != landed_on:
		landing.landed_on()
		captions.arrive(landing)
		sound.play_land(minf(1.0, fell_at / LOUD_FALL))
	elif landing == null and landed_on != null and player.fall_speed < 0.0 and not player.launched:
		sound.play_jump()
	fell_at = player.fall_speed
	landed_on = landing
	wave.step(dt)
	orbits.step(dt)
	junk.step(dt, landing)
	shelters.sink(dt, player)
	for p in rings.platforms:
		p.step(dt, p == landing)
		if act2.active:
			act2.swallow_check(p)
		if p.radius < hole.size - 40.0:
			p.vanish()
	sky_orbits.step(player)
	chips.step(dt, player, gun)


func _place_world(dt: float) -> void:
	var vr: float = float(view["radius"])
	var far: Dictionary = ViewCurve.view_at(vr)
	var far_zoom: float = float(far["zoom"])
	var zoom: float = lerpf(far_zoom, maxf(far_zoom, CLOSE_ZOOM), float(view["close"]))
	var hole_y: float = float(far["hole_y"]) + vr * (zoom - far_zoom)
	var shown: float = VIEW_H - LOOK_DOWN_MARGIN + hole.swell_to * zoom
	var lowest: float = maxf(shown, LOOK_DOWN_TOP + player.center_radius * zoom)
	view["y"] = hole_y - maxf(0.0, hole_y - lowest) * float(view["look_down"])
	view["x"] = VIEW_W * 0.5
	var vy: float = float(view["y"])
	view["zoom"] = minf(zoom, minf((vy - TOP_MARGIN) / player.center_radius, (vy - TOP_MARGIN * 0.5) / maxf(1.0, float(view["reach"]))))
	if float(view["sky"]) > 0.0:
		_aim_sky(vr, far)
	title.frame(dt, view)

	var pos: Vector2 = Vector2(float(view["x"]), float(view["y"]))
	var rot: float = -float(view["angle"]) - float(view["sway"])
	var vz: float = float(view["zoom"])
	for obj in [world, dust, front]:
		obj.position = pos
		obj.rotation = rot
		obj.scale = Vector2(vz, vz)

	_debris_items.clear()
	for sp in rings.debris_spots:
		if float(sp["radius"]) <= Flight.FLOOR:
			_debris_items.append(project(float(sp["angle"]), float(sp["radius"])))
	_debris_items.append(project(float(rings.gun_spot["angle"]), float(rings.gun_spot["radius"])))
	background_debris.draw_debris(clock, view, _debris_items)
	_place_platform_art(vz)

	var lying: float = 12.0 * absf(sin(player.tilt))
	var feet: Dictionary = project(player.angle_around, player.radius + lying)
	var middle: Dictionary = project(player.angle_around, player.center_radius)
	var size: float = vz * Player.PLAYER_SCALE
	player.position = Vector2(float(feet["x"]), float(feet["y"]))
	player.rotation = float(feet["lean"]) + player.tilt
	var sh: Vector2 = player.shape(hole.size)
	player.scale = Vector2(size * sh.x, size * sh.y)
	var danger: float = maxf(booster.danger(player), act2.danger)
	var blink: bool = danger > 0.0 and sin(wall_time * 38.0) > -0.2
	var p_col: Color = Easing.hex_color(DANGER_TINT) if blink else Color.WHITE
	p_col.a = player.modulate.a
	player.modulate = p_col

	var glow_size: float = (150.0 + 130.0 * danger) * vz
	player_glow.position = Vector2(float(middle["x"]), float(middle["y"]))
	player_glow.modulate = Easing.hex_color(DANGER_LIGHT if danger > 0.0 else COOL_LIGHT, 0.45 * player.modulate.a)
	assets.set_glow_size(player_glow, glow_size, glow_size)
	booster.draw_visuals(player, vz, Callable(self, "project"))


## 화면(카메라 줌·흔들림 포함) 밖 발판은 배치를 건너뛴다. 보이는 발판만 platform_batch에 넣어 한 번에 그린다
func _place_platform_art(vz: float) -> void:
	var cam_zoom: float = minf(camera.zoom.x, camera.zoom.y)
	var eye: Vector2 = world.get_transform().affine_inverse() * camera.get_screen_center_position()
	var seen: float = (Vector2(VIEW_W, VIEW_H).length() * 0.5 / maxf(0.05, cam_zoom) + ART_CULL_MARGIN) / maxf(0.0001, vz)
	platform_batch.begin()
	for pa in platform_art:
		var plat: GamePlatform = pa.platform
		var off: bool = plat.radius == INF
		if not off:
			var r: float = plat.radius + GimmickTuning.ORBIT_RISE * plat.depth
			var reach: float = seen + plat.length * 0.5 + ART_CULL_EXTENT
			var at: Vector2 = Vector2(sin(plat.angle) * r, -cos(plat.angle) * r)
			off = at.distance_squared_to(eye) > reach * reach
		if off:
			pa.visible = false
			continue
		if pa.place():
			pa.emit(platform_batch)
	platform_batch.commit()


## 하늘은 높이가 커서 블랙홀이 아니라 주인공을 기준으로 화면을 잡는다
func _aim_sky(vr: float, far: Dictionary) -> void:
	var zoom: float = float(far["zoom"])
	var up: float = float(view["up"])
	if up > 1.0:
		up += maxf(0.0, player.center_radius - vr)
	var base: float = float(far["hole_y"]) - vr * zoom
	var at: float = clampf(SKY_TOP + up * zoom, base, SKY_LOW)
	zoom = minf(zoom, (at - SKY_TOP) / maxf(1.0, up))
	var sky: float = smoothstep(0.0, 1.0, float(view["sky"]))
	view["y"] = lerpf(float(view["y"]), at + vr * zoom, sky)
	view["zoom"] = lerpf(float(view["zoom"]), zoom, sky)


func _update_shaders() -> void:
	var center: Vector2 = Vector2(float(view["x"]), float(view["y"]))
	var vz: float = float(view["zoom"])
	var rot: float = float(view["angle"]) + float(view["sway"])
	var res: Vector2 = Vector2(VIEW_W, VIEW_H)

	backdrop_mat.set_shader_parameter("uTime", clock)
	backdrop_mat.set_shader_parameter("uResolution", res)
	backdrop_mat.set_shader_parameter("uCenter", center)
	backdrop_mat.set_shader_parameter("uRadius", hole.size)
	backdrop_mat.set_shader_parameter("uZoom", vz)
	backdrop_mat.set_shader_parameter("uRotation", rot)

	blackhole_mat.set_shader_parameter("uTime", clock)
	blackhole_mat.set_shader_parameter("uResolution", res)
	blackhole_mat.set_shader_parameter("uCenter", center)
	blackhole_mat.set_shader_parameter("uRadius", hole.size)
	blackhole_mat.set_shader_parameter("uErgoRadius", hole.size + PenroseTuning.ERGO_WIDTH)
	blackhole_mat.set_shader_parameter("uZoom", vz)
	blackhole_mat.set_shader_parameter("uRotation", rot)
	blackhole_mat.set_shader_parameter("uFlare", boost_fx.flare)
	blackhole_mat.set_shader_parameter("uCharge", 0.4 + 1.6 * booster.heat(player) if booster.held != null else 0.0)
	blackhole_mat.set_shader_parameter("uDanger", maxf(booster.danger(player), act2.danger))


## 넓은 하늘에서는 멀리 있는 것을 그리지 않는다(초반 길은 늘 그대로 그린다)
func sees(angle: float, r: float, reach: float = 2000.0) -> bool:
	if r <= Flight.FLOOR or r == INF:
		return true
	var mine: float = float(view["radius"])
	if absf(r - mine) > reach:
		return false
	return absf(sin((angle - float(view["angle"])) * 0.5)) * 2.0 * minf(r, mine) < reach


func project(angle: float, r: float) -> Dictionary:
	var lean: float = angle - float(view["angle"]) - float(view["sway"])
	var dist: float = r * float(view["zoom"])
	return {
		"x": float(view["x"]) + sin(lean) * dist,
		"y": float(view["y"]) - cos(lean) * dist,
		"lean": lean,
	}


func unproject(x: float, y: float) -> Dictionary:
	var dx: float = x - float(view["x"])
	var dy: float = float(view["y"]) - y
	return {
		"angle": float(view["angle"]) + float(view["sway"]) + atan2(dx, dy),
		"radius": sqrt(dx * dx + dy * dy) / maxf(0.0001, float(view["zoom"])),
	}


func get_mouse_world() -> Vector2:
	return get_global_mouse_position()


func swallow() -> void:
	player.alive = false
	ending.deaths += 1
	sound.play_swallow()
	booster.drop()
	impact.kill_stretch_tween()
	if _swallow_tween != null and _swallow_tween.is_valid():
		_swallow_tween.kill()
	_swallow_tween = create_tween()
	_swallow_tween.set_parallel(true)
	_swallow_tween.tween_property(player, "stretch", Vector2(0.1, 2.2), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swallow_tween.tween_property(player, "radius", maxf(hole.size * 0.5, hole.size - 400.0), 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swallow_tween.tween_property(player, "modulate:a", 0.0, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_swallow_tween.chain().tween_callback(func() -> void: restart(Color.BLACK))


func begin_again() -> void:
	impact.kill_stretch_tween()
	if _swallow_tween != null and _swallow_tween.is_valid():
		_swallow_tween.kill()
		_swallow_tween = null
	act2.leave()
	opening.begin()
	hole.calm()
	ending.begin()
	captions.begin()
	lab.begin()
	logs.begin()
	restart()


func back_to_fork() -> void:
	ending.resume()
	opening.checkpoint = fork
	Flight.rest = null
	restart(Color.BLACK)


func restart(fade_color: Variant = null) -> void:
	Flight.entering = false
	Flight.top = 0.0
	var st: Dictionary = opening.get_start()
	hole.restart(opening.checkpoint)
	landed_on = null
	fell_at = 0.0
	player.respawn(float(st["angle"]), float(st["radius"]))
	booster.reset()
	impact.reset()
	boost_fx.reset()
	quake.reset()
	gun.reset()
	# 쓰러진 뒤에는 중력건을 가득 채워 돌려준다
	if opening.pickup.state == "done":
		gun.energy = 1.0
		gun.shown = 1.0
	wave.reset()
	orbits.reset()
	junk.reset()
	cells.reset()
	chips.reset()
	shelters.reset()
	opening.restart(player)
	act2.on_restart()
	view["angle"] = float(st["angle"])
	view["look_down"] = 0.0
	view["close"] = float(int(not hole.active))
	view["sky"] = float(int(opening.checkpoint == fork))
	view["lead"] = 0.0
	view["up"] = 0.0
	view["radius"] = player.radius
	view["reach"] = player.radius
	flight_apex = 0.0
	if fade_color != null:
		fade_in(0.35, fade_color)


func delay_call(delay_sec: float, cb: Callable) -> void:
	var tw: Tween = create_tween()
	tw.tween_interval(delay_sec)
	tw.tween_callback(cb)


func shake_camera(duration: float, intensity: float) -> void:
	_shake_time = maxf(_shake_time, duration)
	_shake_intensity = maxf(_shake_intensity, intensity)


func _step_camera_shake(dt: float) -> void:
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - dt)
		camera.offset = Vector2(
			randf_range(-1.0, 1.0) * _shake_intensity * VIEW_W,
			randf_range(-1.0, 1.0) * _shake_intensity * VIEW_H
		)
		if _shake_time <= 0.0:
			_shake_intensity = 0.0
			camera.offset = Vector2.ZERO


func fade_in(duration: float, color: Color) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	fade_rect.color = color
	fade_rect.modulate.a = 1.0
	fade_rect.visible = true
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_rect, "modulate:a", 0.0, duration)
	_fade_tween.tween_callback(func() -> void: fade_rect.visible = false)


func play_impact_zoom(hold: float, target_zoom: float) -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	_camera_tween = create_tween()
	_camera_tween.tween_property(camera, "zoom", Vector2(target_zoom, target_zoom), hold).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_camera_tween.tween_property(camera, "zoom", Vector2.ONE, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func play_wake_camera(wake_zoom: float) -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
	camera.zoom = Vector2(wake_zoom, wake_zoom)
	fade_in(1.3, Color.BLACK)
	_camera_tween = create_tween()
	_camera_tween.tween_property(camera, "zoom", Vector2.ONE, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func reset_camera_zoom() -> void:
	if _camera_tween != null and _camera_tween.is_valid():
		_camera_tween.kill()
		_camera_tween = null
	if camera != null:
		camera.zoom = Vector2.ONE
