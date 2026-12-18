class_name CsvPlanetMarker
extends Button

signal planet_selected(planet: CsvPlanetData)

const UI_GRID := 4.0
const MARKER_TEXTURE := preload("res://02 sprite/UI/map/planet_marker.png")
const SELECTION_SCENE := preload("res://05 components/UI/selection.tscn")

var planet: CsvPlanetData
var memory_detection_kind: String = ""
var detection_badge: Label
var navigation_unlocked := true
var name_label: Label
var selection_effect: Control
var selection_animation: AnimatedSprite2D

func setup(data: CsvPlanetData, screen_position: Vector2) -> void:
	planet = data
	name = "Planet_%s" % data.display_name.validate_filename()
	toggle_mode = true
	tooltip_text = "%s\n%s" % [data.display_name, data.description]
	custom_minimum_size = Vector2(184, 116)
	position = (screen_position - custom_minimum_size * 0.5).snapped(Vector2.ONE * UI_GRID)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for style in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	self_modulate = Color.WHITE
	var preview := TextureRect.new()
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.texture = MARKER_TEXTURE
	preview.modulate.a = 0.85
	preview.position = Vector2(40, 4)
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.size = Vector2(104, 104)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(preview)
	name_label = Label.new()
	name_label.position = Vector2(0, 120)
	name_label.size = Vector2(184, 36)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_size_override("font_size", 32)
	add_child(name_label)
	pressed.connect(func() -> void: planet_selected.emit(planet))
	_create_detection_badge()
	selection_effect = SELECTION_SCENE.instantiate()
	selection_effect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	selection_effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	selection_effect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	selection_effect.visible = false
	selection_effect.z_index = 1
	add_child(selection_effect)
	selection_animation = selection_effect.get_node("AnimatedSprite2D")
	selection_animation.position = preview.position + preview.size * 0.5
	# 프레임 내부의 작은 브래킷을 4배로 표시해 수축 시 행성 외곽에 닿게 합니다.
	selection_animation.scale = Vector2.ONE * 4.0
	_update_text()

func set_selected(is_selected: bool) -> void:
	if selection_effect.visible != is_selected:
		selection_effect.visible = is_selected
		if is_selected:
			selection_animation.play("default")
		else:
			selection_animation.stop()
	set_pressed_no_signal(is_selected)
	name_label.add_theme_color_override("font_color", Color("7ee7ff") if is_selected else Color.WHITE)
	_update_text()

## 지도에서 탐지 가능한 기억 조각/파편 종류를 행성 마커 위 배지로 표시합니다.
func set_memory_detection(detected_kind: String) -> void:
	memory_detection_kind = detected_kind
	_update_text()

func set_navigation_unlocked(unlocked: bool) -> void:
	navigation_unlocked = unlocked
	visible = unlocked
	disabled = not unlocked
	modulate = Color.WHITE if unlocked else Color(0.55, 0.6, 0.7, 1.0)
	_update_text()

## 행성 마커 위에 표시할 탐지 배지를 만들고 클릭 입력은 버튼에 그대로 전달합니다.
func _create_detection_badge() -> void:
	detection_badge = Label.new()
	detection_badge.name = "MemoryDetectionBadge"
	detection_badge.position = Vector2(-52, -48)
	detection_badge.size = Vector2(288, 36)
	detection_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detection_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detection_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detection_badge.add_theme_font_size_override("font_size", 32)
	detection_badge.add_theme_color_override("font_color", Color("d9f6ff"))
	detection_badge.add_theme_color_override("font_shadow_color", Color("13243a"))
	detection_badge.add_theme_constant_override("shadow_offset_x", 1)
	detection_badge.add_theme_constant_override("shadow_offset_y", 2)
	detection_badge.z_index = 1
	add_child(detection_badge)

## 선택 상태와 탐지 상태를 합쳐 행성명·배지·툴팁을 갱신합니다.
func _update_text() -> void:
	if planet == null:
		return
	var detection_text := "✦ 기억 조각 탐지" if memory_detection_kind == "faded" else "✦ 기억 파편 탐지" if memory_detection_kind == "fragment" else ""
	var lock_text := "궤적 미기록" if not navigation_unlocked else ""
	name_label.text = planet.display_name
	if is_instance_valid(detection_badge):
		detection_badge.text = detection_text
		detection_badge.visible = not detection_text.is_empty()
	tooltip_text = "%s\n%s%s%s" % [planet.display_name, planet.description, "\n" + detection_text if not detection_text.is_empty() else "", "\n" + lock_text if not lock_text.is_empty() else ""]
