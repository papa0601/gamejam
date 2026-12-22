extends SceneTree

## [singularity3] 언어 검사: 화면 문구가 모두 en.json에 있는지, 글꼴에 글자가 있는지, 설정에서 바꾸면 바로 바뀌고 저장되는지.
## 실행: Godot --headless --fixed-fps 60 --path tina/singularity3 -s res://tests/language_test.gd

## 게임 화면에 문구를 내는 곳(개발자용 오류 문구만 있는 core·data·physics와 쓰지 않는 ui/hud.gd는 제외)
const SOURCES := ["act2", "chase", "flight", "gimmicks", "opening", "penrose", "story", "captions.gd", "reaction_toggle.gd",
	"title_screen.gd", "game_scene.gd", "ui/credits_screen.gd", "ui/settings_menu.gd"]
const NOT_TRANSLATED := ["한국어"]

var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("PASS " if ok else "FAIL ") + what)
	if not ok:
		fails += 1

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _files(path: String) -> Array:
	if path.ends_with(".gd"):
		return [path]
	return Array(DirAccess.get_files_at(path)).filter(func(f: String) -> bool: return f.ends_with(".gd")).map(func(f: String) -> String: return path.path_join(f))

func _korean(source: String) -> Array:
	var hangul := RegEx.create_from_string("[가-힣]")
	var token := RegEx.create_from_string("\"((?:\\\\.|[^\"\\\\])*)\"|#.*")
	var out := []
	for line in source.split("\n"):
		for m in token.search_all(line):
			var text := m.get_string(1).c_unescape()
			if hangul.search(text) != null:
				out.append(text)
	return out

func _run() -> void:
	var save: Node = root.get_node("SaveService")
	save.use_path("user://test/language.json", false)
	var language: Node = root.get_node("LanguageSettings")
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en.json"))

	# ── 번역 표 ──
	var used := {}
	for entry in SOURCES:
		for file in _files("res://scripts/" + entry):
			for text in _korean(FileAccess.get_file_as_string(file)):
				used[text] = file
	var missing := used.keys().filter(func(t: String) -> bool: return not table.has(t) and not t in NOT_TRANSLATED)
	_check(used.size() > 250 and missing.is_empty(), "every Korean game text (%d) has English, missing %s" % [used.size(), missing])
	var stale := table.keys().filter(func(t: String) -> bool: return not used.has(t))
	_check(stale.is_empty(), "no unused entries %s" % [stale])
	var slots := RegEx.create_from_string("%[sd]")
	var uneven := table.keys().filter(func(t: String) -> bool:
		return slots.search_all(t).map(func(m: RegExMatch) -> String: return m.get_string()) != slots.search_all(table[t]).map(func(m: RegExMatch) -> String: return m.get_string()))
	_check(uneven.is_empty(), "placeholders match %s" % [uneven])
	var font: Font = load("res://assets/fonts/Mona10x12.ttf")
	var tofu := {}
	for text in table:
		for i in String(table[text]).length():
			var code := String(table[text]).unicode_at(i)
			if code != 10 and not font.has_char(code):
				tofu[char(code)] = true
	print("INFO glyphs not in Mona10x12: ", tofu.keys())
	for c in tofu:
		_check(table.keys().any(func(t: String) -> bool: return c in t), "missing glyph '%s' is also used by the Korean text" % c)

	# ── 화면에서 바꾸기 ──
	language.choose("ko")
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(150)
	var game: Node = main.get_node("World/WorldView/WorldViewport/GameScene")
	var menu = game.settings
	_check(menu.title_button.atr(menu.title_button.text) == "설정", "Korean title button")
	menu.open(true)
	_check(menu.language_buttons["ko"].button_pressed and not menu.language_buttons["en"].button_pressed, "Korean lamp on")
	menu.language_buttons["en"].button_pressed = true
	menu.language_buttons["en"].pressed.emit()
	await _frames(2)
	_check(TranslationServer.get_locale() == "en" and save.options["language"] == "en", "English chosen and stored in options")
	_check(menu.language_buttons["en"].button_pressed and not menu.language_buttons["ko"].button_pressed, "English lamp on")
	_check(menu.title_button.atr(menu.title_button.text) == "Settings" and game.title.hint_label.atr(game.title.hint_label.text) == "Press any key", "title switches at once")
	var panel_bottom: float = menu.panel.position.y + menu.panel.size.y
	_check(menu.panel.size == menu.PANEL_SIZE and panel_bottom < 540.0, "panel keeps its size in English %s" % menu.panel.size)
	menu.close()
	save.save_now()
	save.load_from_disk()
	_check(TranslationServer.get_locale() == "en", "language survives reload")

	# ── 값을 끼우는 문장 ──
	_check(Lang.f("%s 확보 (%d/%d)", ["α 코어", 1, 2]) == "α Core Secured (1/2)", "composed text in English")
	game.logs.say({"who": "정비반", "line": "계기 고장이 아니야. 블랙홀이 떨고 있어."})
	_check(game.logs.who_label.text == "[ Maintenance ]" and game.logs.line_label.text.begins_with("It's not"), "comm log in English")

	# ── 한 줄 문구가 화면 폭을 넘지 않는지(가운데 자막 960px, 결말은 줄마다) ──
	var wide := []
	for text in table:
		for line in String(table[text]).split("\n"):
			var size := 24 if String(text).length() < 16 else 12
			if font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > 930.0:
				wide.append(line)
	_check(wide.is_empty(), "lines fit the 960px view %s" % [wide])

	# ── 2막 화면 틀: 기록 상자, 목표 줄(오른쪽 위 지도 앞까지), 장치 안내 ──
	var hud = game.act2.hud
	var tall := []
	for id in Act2Map.LOGS:
		hud.log_body.text = "\n".join(PackedStringArray(Array(Act2Map.LOGS[id]["lines"]).map(func(l: String) -> String: return Lang.t(l))))
		await _frames(1)
		var need: float = hud.log_body.get_line_count() * (hud.log_body.get_line_height() + 3)
		if need > 116.0:
			tall.append([id, need])
	_check(tall.is_empty(), "act 2 logs fit the box %s" % [tall])
	var act2 = game.act2
	var long := []
	for state in [["", false, 0], ["", true, 0], ["", true, 2], ["", false, 2], ["launch", false, 2], ["anchor", true, 2]]:
		act2.finale = state[0]
		act2.authority = state[1]
		act2.cores = {"alpha": true, "beta": true} if state[2] == 2 else {}
		for power in ["", "orbit", "wave"]:
			act2.power = power
			hud.draw_status(act2)
			for lbl: Label in hud.status_labels:
				var width := font.get_string_size(lbl.atr(lbl.text), HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.get_theme_font_size("font_size")).x
				if lbl.position.x + width > 790.0:
					long.append([lbl.atr(lbl.text), width])
		for dev in act2.devices:
			var text: String = hud.prompt_label.atr(act2.device_text(dev))
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, hud.prompt_label.get_theme_font_size("font_size")).x
			if width > 420.0:
				long.append([text, width])
	_check(long.is_empty(), "act 2 status lines and prompts fit %s" % [long])

	language.choose("ko")
	_check(Lang.f("%s 확보 (%d/%d)", ["α 코어", 1, 2]) == "α 코어 확보 (1/2)", "back to Korean")
	print("language: %s" % ("OK" if fails == 0 else "FAILS %d" % fails))
	save.delete_save()
	quit(1 if fails > 0 else 0)
