class_name Act2Hud
extends RefCounted

# 2막 화면 요소: 목표/전력/붕괴 표시, 원형 미니맵, 시설 기록창, 장치 안내, 거점 이름표, 막 전환 카드.

const W: float = 960.0
const H: float = 540.0
const MAP_X: float = 878.0
const MAP_Y: float = 96.0
const MAP_R: float = 70.0
const MAP_WORLD: float = 3700.0
const LOG_TYPE_SPEED: float = 55.0
const LOG_HOLD: float = 7.0
const INK: int = 0x05070f

var scene: Node
var assets: AssetsData

var status_labels: Array[Label] = []
var map_art: Graphics2D
var map_wait: int = 0
var log_bg: ColorRect
var log_title: Label
var log_body: Label
var log_text: String = ""
var log_shown: float = 0.0
var log_left: float = 0.0
var log_queue: Array[Dictionary] = []

var prompt: KeyPrompt
var prompt_label: Label
var tags: Dictionary = {}

var card_bg: ColorRect
var card_labels: Array[Label] = []
var card_time: float = -1.0
var card_lines: Array = []


func _init(game_scene: Node, ui_parent: Node) -> void:
	scene = game_scene
	assets = scene.assets
	for i in range(3):
		var lbl: Label = _label(ui_parent, 15, i == 0)
		lbl.position = Vector2(18.0, 14.0 + 22.0 * float(i))
		lbl.size = Vector2(560.0, 22.0)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		status_labels.append(lbl)
	map_art = Graphics2D.new()
	map_art.z_index = 840
	ui_parent.add_child(map_art)

	log_bg = ColorRect.new()
	log_bg.color = Easing.hex_color(0x070b16, 0.82)
	log_bg.position = Vector2(14.0, H - 150.0)
	log_bg.size = Vector2(520.0, 136.0)
	log_bg.z_index = 845
	log_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_parent.add_child(log_bg)
	log_title = _label(ui_parent, 15, true)
	log_title.position = Vector2(28.0, H - 144.0)
	log_title.size = Vector2(500.0, 24.0)
	log_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	log_title.add_theme_color_override("font_color", Easing.hex_color(0x9fd8ff))
	log_body = _label(ui_parent, 14, false)
	log_body.position = Vector2(28.0, H - 118.0)
	log_body.size = Vector2(496.0, 100.0)
	log_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	log_body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	log_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	log_body.add_theme_constant_override("line_spacing", 3)
	log_body.add_theme_color_override("font_color", Easing.hex_color(0xdfe6f5))

	prompt = KeyPrompt.new(assets, ui_parent, "E")
	prompt_label = _label(ui_parent, 15, true)
	prompt_label.size = Vector2(320.0, 24.0)
	prompt_label.grow_horizontal = Control.GROW_DIRECTION_BOTH # 긴 문구(영어)도 E 키 위 가운데에 남게

	for hub_name in Act2Map.HUBS.keys():
		var info: Dictionary = Act2Map.HUBS[hub_name]
		var tag: Label = _label(ui_parent, 14, true)
		tag.size = Vector2(220.0, 22.0)
		tag.grow_horizontal = Control.GROW_DIRECTION_BOTH
		tag.text = String(info["name"])
		tag.add_theme_color_override("font_color", Easing.hex_color(int(info["color"])))
		tags[hub_name] = tag

	card_bg = ColorRect.new()
	card_bg.color = Color.BLACK
	card_bg.position = Vector2(-W * 0.1, -H * 0.1)
	card_bg.size = Vector2(W * 1.2, H * 1.2)
	card_bg.z_index = 1100
	card_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_parent.add_child(card_bg)
	for i in range(5):
		var cl: Label = _label(ui_parent, 30 if i == 4 else 19, i == 4)
		cl.z_index = 1101
		cl.size = Vector2(W, 40.0)
		cl.position = Vector2(0.0, 150.0 + 46.0 * float(i) + (24.0 if i == 4 else 0.0))
		card_labels.append(cl)
	hide_all()


func _label(parent: Node, size: int, bold: bool) -> Label:
	var lbl: Label = Label.new()
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", assets.font_sans_bold if bold else assets.font_sans)
	lbl.add_theme_font_size_override("font_size", AssetsData.px_font_size(size))
	lbl.add_theme_color_override("font_color", Easing.hex_color(0xf4f8ff))
	lbl.add_theme_color_override("font_outline_color", Easing.hex_color(INK))
	lbl.add_theme_constant_override("outline_size", AssetsData.px_outline(size) * 2)
	lbl.z_index = 846
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(lbl)
	return lbl


func hide_all() -> void:
	for l in status_labels:
		l.visible = false
	map_art.clear()
	log_bg.visible = false
	log_title.visible = false
	log_body.visible = false
	log_queue.clear()
	log_left = 0.0
	prompt_label.visible = false
	prompt.draw_prompt(0.0, null, 0xffffff)
	for t in tags.values():
		(t as Label).visible = false
	card_bg.visible = false
	for cl in card_labels:
		cl.visible = false
	card_time = -1.0


# ---------------------------------------------------------------- 기록창
func say(title: String, lines: Array) -> void:
	log_queue.append({"title": title, "text": "\n".join(PackedStringArray(lines.map(func(l: String) -> String: return Lang.t(l))))})
	if log_left <= 0.0:
		_next_log()


func _next_log() -> void:
	if log_queue.is_empty():
		return
	var item: Dictionary = log_queue.pop_front()
	log_title.text = String(item["title"])
	log_text = String(item["text"])
	log_shown = 0.0
	log_left = float(log_text.length()) * Lang.letter_pace() / LOG_TYPE_SPEED + LOG_HOLD
	scene.sound.play_tone("square", 0.05, 1200.0, 1200.0, 0.025)


func _draw_log(dt: float) -> void:
	if log_left <= 0.0 and not log_queue.is_empty():
		_next_log()
	log_left = maxf(0.0, log_left - dt)
	log_shown = minf(float(log_text.length()), log_shown + dt * LOG_TYPE_SPEED / Lang.letter_pace())
	var a: float = clampf(log_left / 0.4, 0.0, 1.0)
	var on: bool = a > 0.0
	log_bg.visible = on
	log_title.visible = on
	log_body.visible = on
	if not on:
		return
	log_bg.modulate.a = a
	log_title.modulate.a = a
	log_body.modulate.a = a
	log_body.text = log_text.substr(0, int(log_shown))


# ---------------------------------------------------------------- 상태줄
func draw_status(act2: Act2) -> void:
	var have: int = act2.core_count
	var need: int = Act2Map.CORES_NEEDED
	var cores_txt: String = ""
	for id in ["alpha", "beta", "gamma"]:
		var got: bool = bool(act2.cores.get(id, false))
		cores_txt += ("■" if got else "□") + String(Act2Map.CORES[id]["name"]).left(1) + " "
	var relay_txt: String = ""
	for rid in Act2Map.RELAYS.keys():
		relay_txt += ("■" if act2.relay_on(String(rid)) else "□") + Lang.t("동 " if String(rid) == "east" else "서 ")
	var goal: String
	var goal_col: int = 0xf4f8ff
	if act2.finale != "":
		var fin: Dictionary = Act2Map.FINALES[act2.finale]
		var top: GamePlatform = scene.rings.find_platform(String(fin["top"]))
		goal = Lang.f("%s — 꼭대기까지 %dm   ·   블랙홀과의 거리 %dm", [String(fin["name"]), maxi(0, int((top.radius - scene.player.radius) / 10.0)), maxi(0, int((scene.player.radius - float(scene.hole.size) - Act2Map.SWALLOW_MARGIN) / 10.0))])
		goal_col = int(fin["color"])
	elif act2.launch_ready():
		goal = Lang.f("목표  발사탑 기단(링 반대편)에서 코어 직결   ·   코어 %s  중계소 %s", [cores_txt, relay_txt])
		goal_col = 0x7dffb0
	elif act2.authority and have >= need:
		goal = Lang.f("목표  안정탑 기단(착지 갑판 왼쪽 위)에서 안정장치 재기동   ·   코어 %s", [cores_txt])
		goal_col = 0xffc46b
	elif act2.authority:
		goal = Lang.f("목표  코어 %d/%d %s → 안정탑(착지 갑판 왼쪽 위)", [have, need, cores_txt])
	else:
		goal = Lang.f("목표  코어 %d/%d %s  ·  중계소 회로 %d/%d %s → 발사탑", [have, need, cores_txt, act2.relay_count, Act2Map.RELAYS_NEEDED, relay_txt])
	status_labels[0].text = goal
	status_labels[0].add_theme_color_override("font_color", Easing.hex_color(goal_col))
	var p_txt: String = "꺼짐"
	var p_col: int = 0x8a92aa
	if act2.power == "orbit":
		p_txt = "궤도 고리 가동 (동쪽 α 길)"
		p_col = 0xffd98a
	elif act2.power == "wave":
		p_txt = "중력파 발생기 가동 (서쪽 β 길)"
		p_col = 0x82f6f4
	if act2.authority:
		p_txt = Lang.f("%s      ◆ 관리자 권한", [p_txt])
	status_labels[1].text = Lang.f("전력  %s", [p_txt])
	status_labels[1].add_theme_color_override("font_color", Easing.hex_color(p_col))
	var next: Variant = act2.next_surge()
	var c_txt: String
	var c_col: int = 0xa9d4ff
	if act2.finale != "":
		c_txt = "⚠ 블랙홀이 탑을 따라 올라옵니다"
		c_col = 0xff6a5a
	elif act2.surge_pending():
		c_txt =Lang.f("⚠ %s 진행 중", [String(Act2Map.SURGES[act2.stage]["name"])]) if act2.stage < Act2Map.SURGES.size() else "⚠ 붕괴 진행 중"
		c_col = 0xff6a5a
	elif next == null:
		c_txt = Lang.f("붕괴 %d단계 — 더 부풀지 않는다", [act2.stage])
	else:
		var left: float = maxf(0.0, float(next["at"]) - float(next["warn"]) - act2.time)
		c_txt = Lang.f("붕괴 %d단계 · 다음 붕괴까지 %s", [act2.stage, Ending.clock_text(left)])
		if left < 20.0:
			c_col = 0xffb45c
	status_labels[2].text = c_txt
	status_labels[2].add_theme_color_override("font_color", Easing.hex_color(c_col))
	for l in status_labels:
		l.visible = true


# ---------------------------------------------------------------- 미니맵
func _map_point(angle: float, r: float, view_angle: float) -> Vector2:
	var s: float = MAP_R / MAP_WORLD
	var a: float = angle - view_angle
	return Vector2(MAP_X + sin(a) * r * s, MAP_Y - cos(a) * r * s)


func draw_map(act2: Act2, player: Player, view_angle: float) -> void:
	map_art.clear()
	var s: float = MAP_R / MAP_WORLD
	map_art.fill_style(0x070b16, 0.78).fill_circle(MAP_X, MAP_Y, MAP_R + 10.0)
	map_art.line_style(1.5, 0x3a4a6a, 0.9).stroke_circle(MAP_X, MAP_Y, MAP_R + 10.0)
	var hole_r: float = float(scene.hole.size) * s
	map_art.fill_style(0x000000, 1.0).fill_circle(MAP_X, MAP_Y, hole_r)
	map_art.line_style(2.0, 0xff9a4a, 0.85).stroke_circle(MAP_X, MAP_Y, hole_r)
	if act2.surge_pending():
		var blink: float = 0.5 + 0.5 * sin(scene.wall_time * 9.0)
		map_art.line_style(1.5, 0xff3b2e, 0.4 + 0.5 * blink).stroke_circle(MAP_X, MAP_Y, (float(scene.hole.swell_to) + Act2Map.SWALLOW_MARGIN) * s)
	for p in scene.rings.platforms:
		if p.act != 2 or p.radius == INF or p.collapsing > 0.0 or p.name.ends_with("Roof"):
			continue
		var col: int = 0x9aa6c2
		var width: float = 2.0
		var alpha: float = 0.8
		if p.hub:
			col = int(Act2Map.HUBS.get(p.name, {"color": 0xffffff})["color"])
			width = 4.0
			alpha = 1.0
		elif p.power != "" and act2.power != p.power:
			col = 0x56607a
			alpha = 0.5
		var half: float = p.length * 0.5 / p.radius
		var a0: Vector2 = _map_point(p.angle - half, p.radius, view_angle)
		var a1: Vector2 = _map_point(p.angle + half, p.radius, view_angle)
		if a0.distance_to(a1) < 1.5:
			map_art.fill_style(col, alpha).fill_circle((a0.x + a1.x) * 0.5, (a0.y + a1.y) * 0.5, width * 0.5)
		else:
			map_art.line_style(width, col, alpha).line_between(a0.x, a0.y, a1.x, a1.y)
	for orbit in scene.rings.orbits:
		if int(orbit.get("act", 1)) != 2:
			continue
		var on: bool = act2.power == String(orbit["power"])
		var half_o: float = (float(orbit["span"]) + float(orbit["long"])) * 0.5 / float(orbit["radius"])
		var b0: Vector2 = _map_point(float(orbit["middle"]) - half_o, float(orbit["radius"]), view_angle)
		var b1: Vector2 = _map_point(float(orbit["middle"]) + half_o, float(orbit["radius"]), view_angle)
		map_art.line_style(1.5, 0xffd98a if on else 0x56607a, 0.8 if on else 0.4).line_between(b0.x, b0.y, b1.x, b1.y)
	for dev in act2.devices:
		var pl: GamePlatform = dev["platform"]
		if pl.radius == INF:
			continue
		var kind: String = dev["kind"]
		var spot: Vector2 = _map_point(pl.angle + float(dev["x"]) / pl.radius, pl.radius + 60.0, view_angle)
		if kind == "core":
			var id: String = dev["id"]
			var c: int = int(Act2Map.CORES[id]["color"])
			if bool(act2.cores.get(id, false)):
				map_art.line_style(1.5, c, 0.8).stroke_circle(spot.x, spot.y, 3.5)
			else:
				map_art.fill_style(c, 1.0).fill_circle(spot.x, spot.y, 4.0)
		elif kind == "shuttle":
			var ready_now: bool = act2.launch_ready()
			map_art.fill_style(0x7dffb0 if ready_now else 0xf4f8ff, 1.0).fill_triangle(spot.x, spot.y - 6.0, spot.x - 4.5, spot.y + 4.0, spot.x + 4.5, spot.y + 4.0)
		elif kind == "relay":
			var on: bool = act2.relay_on(String(dev["id"]))
			map_art.fill_style(0x8ff3c8 if on else 0xff6a5a, 1.0).fill_rect(spot.x - 3.0, spot.y - 3.0, 6.0, 6.0)
		elif kind == "anchor" and act2.authority:
			map_art.line_style(1.5, 0xffc46b, 1.0).stroke_circle(spot.x, spot.y, 4.0)
		elif kind == "sling":
			map_art.line_style(1.5, 0xffd36b if act2.sling_ready() else 0xff5a4a, 0.9).stroke_circle(spot.x, spot.y, 3.0)
	var me: Vector2 = _map_point(player.angle_around, player.radius, view_angle)
	map_art.fill_style(0xffffff, 1.0).fill_circle(me.x, me.y, 3.2)
	map_art.line_style(1.5, 0xffffff, 0.5 + 0.5 * sin(scene.wall_time * 6.0)).stroke_circle(me.x, me.y, 6.0)


# ---------------------------------------------------------------- 장치 안내와 이름표
func draw_prompt(dt: float, spot: Variant, text: String, color: int) -> void:
	prompt.draw_prompt(dt, spot, color)
	prompt_label.visible = spot != null
	if spot == null:
		return
	prompt_label.text = text
	prompt_label.add_theme_color_override("font_color", Easing.hex_color(color))
	prompt_label.position = Vector2(float(spot["x"]) - 160.0, float(spot["y"]) - 40.0)


func draw_tags(player: Player, zoom: float, project: Callable) -> void:
	for hub_name in tags.keys():
		var tag: Label = tags[hub_name]
		var p: GamePlatform = scene.rings.find_platform(String(hub_name))
		var near: bool = p != null and p.radius != INF and p.collapsing == 0.0 and absf(Easing.wrap_angle(p.angle - player.angle_around)) < 0.42
		tag.visible = near
		if not near:
			continue
		# 화면에 보이는 거점만 이름을 단다(왼쪽 위 목표 줄, 오른쪽 위 지도와 겹치지 않게)
		var spot: Dictionary = project.call(p.angle, p.radius + 175.0)
		var at: Vector2 = Vector2(float(spot["x"]), float(spot["y"]))
		tag.visible = at.x > 40.0 and at.x < W - 40.0 and at.y > 20.0 and at.y < H - 30.0 and not (at.y < 190.0 and at.x > 700.0) and not (at.y < 95.0 and at.x < 560.0)
		tag.position = at - Vector2(110.0, 11.0)


# ---------------------------------------------------------------- 막 전환 카드
func show_card(lines: Array) -> void:
	card_lines = lines
	card_time = 0.0


var card_running: bool:
	get:
		return card_time >= 0.0


func close_card() -> void:
	card_time = -1.0
	card_bg.visible = false
	for cl in card_labels:
		cl.visible = false


func draw_card(dt: float) -> void:
	if card_time < 0.0:
		return
	card_time += dt
	card_bg.visible = true
	card_bg.modulate.a = clampf(card_time / 0.8, 0.0, 1.0)
	for i in range(card_labels.size()):
		var cl: Label = card_labels[i]
		if i >= card_lines.size():
			cl.visible = false
			continue
		var line: Variant = card_lines[i]
		cl.text = String(line["text"])
		cl.add_theme_color_override("font_color", Easing.hex_color(int(line.get("color", 0xdfe6f5))))
		var a: float = clampf((card_time - 0.9 - 0.85 * float(i)) / 0.7, 0.0, 1.0)
		cl.modulate.a = a
		cl.visible = a > 0.0


func draw_hud(dt: float, act2: Act2, player: Player, view: Dictionary, project: Callable) -> void:
	_draw_log(dt)
	draw_card(dt)
	if not act2.active:
		return
	draw_status(act2)
	# 지도는 작아서 세 번에 한 번만 새로 그려도 매끄럽다
	map_wait = (map_wait + 1) % 3
	if map_wait == 0:
		draw_map(act2, player, float(view["angle"]))
	draw_tags(player, float(view["zoom"]), project)
