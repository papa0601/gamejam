extends SceneTree

func _initialize() -> void:
	assert(ProjectSettings.get_setting("display/window/stretch/mode") == "canvas_items")
	assert(ProjectSettings.get_setting("display/window/stretch/aspect") == "expand")
	assert(ProjectSettings.get_setting("display/window/stretch/scale_mode") == "integer")
	assert(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0)
	var theme := load("res://04 font/ui_theme.tres") as Theme
	assert(theme != null and theme.default_font != null)
	assert(theme.default_font_size == 24)
	for character in "에테르응집도복원완료":
		assert(theme.default_font.has_char(character.unicode_at(0)))
	print("UI integer pixel scale and Mona glyph coverage: PASS")
	quit()
