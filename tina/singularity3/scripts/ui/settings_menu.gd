class_name SettingsMenu
extends CanvasLayer

## [singularity3] 설정창. 메인 화면(타이틀)의 "설정" 버튼이나 게임 중 Esc로 연다.
## 항목: 언어(한국어·English), 전체 화면 토글(웹은 브라우저 전체 화면), 마스터·BGM·SFX 볼륨, 메인 화면으로, 닫기.
## - 열려 있는 동안 트리를 일시정지한다. 이 노드는 PROCESS_MODE_ALWAYS라 정지 중에도 입력을 받는다.
##   (Main.tscn의 World·WorldView·WorldViewport도 ALWAYS, GameScene은 PAUSABLE — 입력이 SubViewport까지 오게 하려고)
## - 볼륨은 AudioSettings(오토로드)로만 바꾼다. 저장은 AudioSettings → SaveService가 한다.
## - 모양·색은 PixelUi(발판과 같은 금속 재질, 논리 1px 격자)가 맡고 여기서는 배치만 한다.
## - 좌표는 월드 버퍼 960×540 논리 px. 글꼴은 Mona10x12 정수 크기(AssetsData.px_font_size).

signal opened
signal closed

const VIEW := Vector2(960.0, 540.0)
const PANEL_SIZE := Vector2(440.0, 358.0)
## AudioSettings 카테고리(오토로드 상수와 같은 값). 오토로드는 이름 대신 경로로 찾는다 —
## 테스트처럼 오토로드 등록 전에 이 스크립트가 컴파일돼도 깨지지 않게.
const MASTER := &"Master"
const MUSIC := &"Music"
const EFFECTS := &"Effects"

var scene: GameScene
var assets: AssetsData
var is_open := false
var from_title := false

var dim: ColorRect
var panel: PixelUi.Hatch
var fullscreen_button: Button
var language_buttons: Dictionary = {} ## 언어("ko"/"en") → Button
var main_button: Button
var close_button: Button
var title_button: Button
var sliders: Dictionary = {} ## 카테고리 → HSlider
var value_labels: Dictionary = {} ## 카테고리 → Label
var _preview: AudioStreamPlayer
var _mouse_before := Input.MOUSE_MODE_VISIBLE


func _init(game_scene: GameScene) -> void:
	scene = game_scene
	assets = game_scene.assets
	name = "SettingsMenu"
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	# 웹 전체 화면은 늦게 바뀌고 브라우저 Esc로도 풀린다. 화면 크기가 바뀔 때 표시를 맞춘다
	get_tree().root.size_changed.connect(_sync_fullscreen, CONNECT_DEFERRED)
	_build_title_button()
	_build_panel()
	_preview = AudioStreamPlayer.new()
	_preview.bus = &"Sfx"
	add_child(_preview)
	_set_shown(false)


# ── 열고 닫기 ──────────────────────────────────────────────────────────
func open(on_title: bool) -> void:
	if is_open:
		return
	is_open = true
	from_title = on_title
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sync()
	main_button.disabled = on_title
	main_button.tooltip_text = "이미 메인 화면입니다" if on_title else ""
	title_button.visible = false # 정지 중에는 follow_title이 불리지 않으므로 직접 숨긴다
	_set_shown(true)
	get_tree().paused = true
	opened.emit()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_set_shown(false)
	get_tree().paused = false
	Input.mouse_mode = _mouse_before
	closed.emit()


func toggle(on_title: bool) -> void:
	if is_open:
		close()
	else:
		open(on_title)


func _set_shown(on: bool) -> void:
	dim.visible = on
	panel.visible = on


## 메인 화면(타이틀)으로: 씬을 다시 불러 처음 상태로 돌린다. 정적 상태(Flight)도 되돌린다.
func go_to_main() -> void:
	is_open = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Flight.open = false
	Flight.entering = false
	Flight.rest = null
	Flight.top = 0.0
	Flight.belt = false
	get_tree().reload_current_scene()


# ── 입력 ──────────────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


## 타이틀 버튼 알파를 타이틀 글자에 맞춘다(GameScene._process에서 부름)
func follow_title(alpha: float, shown: bool) -> void:
	title_button.visible = shown and alpha > 0.01 and not is_open
	title_button.modulate.a = alpha


# ── 값 ────────────────────────────────────────────────────────────────
func _audio() -> Node:
	return get_node(^"/root/AudioSettings")


func _sync() -> void:
	for category in sliders:
		var slider: HSlider = sliders[category]
		slider.set_value_no_signal(_audio().get_volume(category) * 100.0)
		_show_value(category, slider.value)
	_sync_language()
	_sync_fullscreen()


func _sync_language() -> void:
	var now: String = get_node(^"/root/LanguageSettings").current()
	for language in language_buttons:
		var btn: Button = language_buttons[language]
		btn.set_pressed_no_signal(language == now)
		btn.icon = PixelUi.lamp(language == now)


func _choose_language(language: String) -> void:
	get_node(^"/root/LanguageSettings").choose(language)
	_sync_language()


func _sync_fullscreen() -> void:
	fullscreen_button.set_pressed_no_signal(is_fullscreen())
	fullscreen_button.text = "켜짐" if fullscreen_button.button_pressed else "꺼짐"
	fullscreen_button.icon = PixelUi.lamp(fullscreen_button.button_pressed)


static func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


## 전체 화면 토글. 웹에서는 브라우저가 사용자 입력 중에만 허락하므로 버튼 눌림(입력 처리 중)에서 바로 부른다.
func set_fullscreen(on: bool) -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	get_node(^"/root/SaveService").set_option("fullscreen", on)
	# 웹은 요청이 비동기로 처리되므로 한 프레임 뒤 실제 상태로 다시 맞춘다
	await get_tree().process_frame
	if is_inside_tree():
		_sync_fullscreen()


func _on_volume(value: float, category: StringName) -> void:
	_audio().set_volume(category, value / 100.0)
	_show_value(category, value)


func _on_volume_released(_changed: bool, category: StringName) -> void:
	if category != MUSIC:
		_play_preview()


func _show_value(category: StringName, value: float) -> void:
	(value_labels[category] as Label).text = "%d%%" % roundi(value)


func _play_preview() -> void:
	var manager: Node = get_node_or_null(^"/root/AudioManager")
	var streams: Variant = manager.sfx_streams.get(&"pickup") if manager != null else null
	if streams is Array and not (streams as Array).is_empty():
		_preview.stream = streams[0]
		_preview.play()


# ── 화면 구성 ──────────────────────────────────────────────────────────
func _build_title_button() -> void:
	title_button = _button("설정", 16)
	title_button.position = Vector2(64.0, 388.0)
	title_button.custom_minimum_size = Vector2(96.0, 28.0)
	title_button.size = title_button.custom_minimum_size
	title_button.pressed.connect(func() -> void: open(true))
	title_button.visible = false
	add_child(title_button)


func _build_panel() -> void:
	dim = ColorRect.new()
	dim.color = Color(PixelUi.INK, 0.62)
	dim.size = VIEW
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	panel = PixelUi.Hatch.new()
	panel.size = PANEL_SIZE
	panel.position = ((VIEW - PANEL_SIZE) * 0.5).floor()
	add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)

	# 제목은 덮개판에 새긴 글자
	var heading := _label("설정", 24, PixelUi.HULL_WARM)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.custom_minimum_size = Vector2(0.0, 26.0)
	col.add_child(heading)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 6.0)
	col.add_child(gap)

	var language_row := HBoxContainer.new() # 단추끼리만 붙이고 줄의 시작 위치는 다른 줄과 맞춘다
	language_row.add_theme_constant_override("separation", 8)
	_row(col, "언어").add_child(language_row)
	for entry in [["ko", "한국어"], ["en", "English"]]: # 언어 이름은 번역하지 않는다
		var btn := _button(entry[1], 16)
		btn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		btn.toggle_mode = true
		btn.custom_minimum_size = Vector2(96.0, 28.0)
		btn.pressed.connect(_choose_language.bind(entry[0]))
		language_row.add_child(btn)
		language_buttons[entry[0]] = btn

	var fs_row := _row(col, "전체 화면")
	fullscreen_button = _button("꺼짐", 16)
	fullscreen_button.toggle_mode = true
	fullscreen_button.custom_minimum_size = Vector2(96.0, 28.0)
	fullscreen_button.toggled.connect(set_fullscreen)
	fs_row.add_child(fullscreen_button)

	_volume_row(col, "마스터 볼륨", MASTER)
	_volume_row(col, "배경음 (BGM)", MUSIC)
	_volume_row(col, "효과음 (SFX)", EFFECTS)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 16)
	col.add_child(buttons)
	main_button = _button("메인 화면", 16)
	main_button.custom_minimum_size = Vector2(150.0, 32.0)
	main_button.pressed.connect(go_to_main)
	buttons.add_child(main_button)
	close_button = _button("닫기", 16)
	close_button.custom_minimum_size = Vector2(150.0, 32.0)
	close_button.pressed.connect(close)
	buttons.add_child(close_button)

	var hint := _label("Esc  닫기", 12, PixelUi.TEXT_DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)


func _row(parent: Control, caption: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var lbl := _label(caption, 16, PixelUi.TEXT)
	lbl.custom_minimum_size = Vector2(150.0, 0.0)
	row.add_child(lbl)
	return row


func _volume_row(parent: Control, caption: String, category: StringName) -> void:
	var row := _row(parent, caption)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 5.0
	slider.custom_minimum_size = Vector2(160.0, 24.0) # 8px × 20칸, 한 칸 = 5%
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	PixelUi.dress_slider(slider)
	slider.value_changed.connect(_on_volume.bind(category))
	slider.drag_ended.connect(_on_volume_released.bind(category))
	row.add_child(slider)
	var value := _label("100%", 16, PixelUi.PLATE_EDGE)
	value.custom_minimum_size = Vector2(48.0, 0.0)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	sliders[category] = slider
	value_labels[category] = value


func _label(content: String, size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = content
	lbl.add_theme_font_override("font", assets.font_serif)
	lbl.add_theme_font_size_override("font_size", AssetsData.px_font_size(size))
	lbl.add_theme_color_override("font_color", color)
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return lbl


func _button(content: String, size: int) -> Button:
	var btn := Button.new()
	btn.text = content
	PixelUi.dress_button(btn, assets.font_serif, AssetsData.px_font_size(size))
	return btn
