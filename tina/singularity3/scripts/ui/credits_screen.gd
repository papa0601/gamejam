class_name CreditsScreen
extends CanvasLayer

## [singularity3] 크레딧 화면. 타이틀의 "크레딧" 버튼(설정 버튼 아래)으로 연다.
## 배경은 타이틀 장면을 그대로 두고 gray_blur 셰이더로 회색으로 흐리게 한다. 닫기는 "메인 화면" 버튼이나 Esc.
## 정지·입력 규칙은 SettingsMenu와 같다(열려 있는 동안 트리 일시정지, 이 노드는 ALWAYS).

const VIEW := Vector2(960.0, 540.0)
const LEFT := 64.0 ## 타이틀 글자와 같은 왼쪽 줄
const ENTRIES := [
	["커 블랙홀 - 탈출", "skyblue_papa"],
	["먼 궤도 - 360도 맵", "PLaTiNa"],
	["에르고 링 - 스토리", "ddakddaguri27"],
]

var scene: GameScene
var is_open := false

var backdrop: ColorRect
var list: GridContainer
var title_button: Button
var back_button: Button


func _init(game_scene: GameScene) -> void:
	scene = game_scene
	name = "CreditsScreen"
	layer = 39 # 설정창(40) 아래
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	title_button = _button("크레딧", Vector2(LEFT, 424.0), Vector2(96.0, 28.0))
	title_button.pressed.connect(open)
	title_button.visible = false

	backdrop = ColorRect.new()
	backdrop.size = VIEW
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/gray_blur.gdshader")
	backdrop.material = mat
	add_child(backdrop)

	list = GridContainer.new()
	list.columns = 2
	list.position = Vector2(LEFT, 196.0)
	list.add_theme_constant_override("h_separation", 40)
	list.add_theme_constant_override("v_separation", 18)
	add_child(list)
	for entry in ENTRIES:
		list.add_child(_label(entry[0], PixelUi.TEXT))
		list.add_child(_label(entry[1], PixelUi.TEXT_BRIGHT))

	back_button = _button("메인 화면", Vector2(LEFT, 388.0), Vector2(150.0, 32.0))
	back_button.pressed.connect(close)

	scene.settings.opened.connect(func() -> void: title_button.visible = false)
	_set_shown(false)


func open() -> void:
	if is_open:
		return
	is_open = true
	title_button.visible = false
	scene.settings.title_button.visible = false
	scene.title.set_text_visible(false)
	_set_shown(true)
	get_tree().paused = true


func close() -> void:
	if not is_open:
		return
	is_open = false
	_set_shown(false)
	scene.title.set_text_visible(true)
	get_tree().paused = false


func _set_shown(on: bool) -> void:
	backdrop.visible = on
	list.visible = on
	back_button.visible = on


## 타이틀 버튼 알파를 타이틀 글자에 맞춘다(GameScene._process에서 부름)
func follow_title(alpha: float, shown: bool) -> void:
	title_button.visible = shown and alpha > 0.01 and not is_open
	title_button.modulate.a = alpha


func _input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()


func _button(content: String, at: Vector2, area: Vector2) -> Button:
	var btn := Button.new()
	btn.text = content
	PixelUi.dress_button(btn, scene.assets.font_serif, AssetsData.px_font_size(16))
	btn.position = at
	btn.custom_minimum_size = area
	btn.size = area
	add_child(btn)
	return btn


func _label(content: String, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = content
	lbl.add_theme_font_override("font", scene.assets.font_serif)
	lbl.add_theme_font_size_override("font_size", AssetsData.px_font_size(24))
	lbl.add_theme_color_override("font_color", color)
	return lbl
