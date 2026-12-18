extends "res://tests/support/test_case.gd"

## project.godot 표시·물리·입력 규격 (DEV_RULES §2, GDD §5, 슬라이스 결정).

func _key_of(action: StringName) -> int:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			return event.physical_keycode
	return -1

func _mouse_of(action: StringName) -> int:
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			return event.button_index
	return -1

func run() -> void:
	var s := ProjectSettings
	check_eq(s.get_setting("display/window/size/viewport_width"), 480, "논리 폭 480")
	check_eq(s.get_setting("display/window/size/viewport_height"), 270, "논리 높이 270")
	check_eq(s.get_setting("display/window/size/window_width_override"), 1920, "창 폭 1920 (4배)")
	check_eq(s.get_setting("display/window/size/window_height_override"), 1080, "창 높이 1080 (4배)")
	check_eq(s.get_setting("display/window/stretch/mode"), "canvas_items", "stretch canvas_items")
	check_eq(s.get_setting("display/window/stretch/aspect"), "expand", "aspect expand")
	check_eq(s.get_setting("display/window/stretch/scale_mode"), "integer", "정수 배율")
	check_eq(s.get_setting("rendering/textures/canvas_textures/default_texture_filter"), 0, "기본 필터 Nearest")
	check_eq(s.get_setting("rendering/renderer/rendering_method"), "gl_compatibility", "렌더러 Compatibility")
	check_eq(s.get_setting("rendering/anti_aliasing/quality/msaa_2d"), 0, "2D MSAA 끔")
	check(s.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel"), "변환 픽셀 스냅")
	check(s.get_setting("rendering/2d/snap/snap_2d_vertices_to_pixel"), "정점 픽셀 스냅")
	check_eq(s.get_setting("physics/common/physics_ticks_per_second"), 60, "물리 60Hz")
	check_eq(s.get_setting("physics/common/max_physics_steps_per_frame"), 8, "프레임당 최대 8스텝")
	check_eq(s.get_setting("physics/common/physics_jitter_fix"), 0.0, "지터 보정 끔(고정 스텝 재현성)")
	check_eq(s.get_setting("application/run/main_scene"), "res://scenes/main.tscn", "메인 씬")
	check_eq(_key_of(&"move_left"), KEY_A, "move_left = A")
	check_eq(_key_of(&"move_right"), KEY_D, "move_right = D")
	check_eq(_key_of(&"jump"), KEY_SPACE, "jump = Space (공중 펜로즈 겸용)")
	check_eq(_mouse_of(&"beam_repel"), MOUSE_BUTTON_LEFT, "beam_repel = LMB")
	check_eq(_mouse_of(&"beam_attract"), MOUSE_BUTTON_RIGHT, "beam_attract = RMB")
	check_eq(_key_of(&"tactical_zoom"), KEY_Z, "tactical_zoom = Z")
	check_eq(_key_of(&"restart"), KEY_R, "restart = R")
	for removed in [&"mass_drop", &"grapple"]:
		check(not InputMap.has_action(removed), "%s 액션 없음(슬라이스 결정)" % removed)
	# GDD §9-3: E/Shift 질량추 투하 폐지. 펜로즈 부스터는 공중 Space(jump 액션 겸용)
	for action in InputMap.get_actions():
		if String(action).begins_with("ui_"):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				var key: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
				check(key != KEY_E and key != KEY_SHIFT, "%s 액션에 E/Shift 없음(질량추 폐지)" % action)
	check(s.get_setting("autoload/AudioManager", "").ends_with("res://scripts/core/audio_manager.gd"), "AudioManager 오토로드")
	var font_import := FileAccess.get_file_as_string("res://assets/fonts/Mona10x12.ttf.import")
	check(font_import.contains("antialiasing=0") and font_import.contains("subpixel_positioning=0") and font_import.contains("generate_mipmaps=false"), "폰트 AA·서브픽셀·밉맵 끔")
	var gitignore := FileAccess.get_file_as_string("res://.gitignore")
	check(gitignore.contains(".godot/"), ".godot/ 무시")
	check(gitignore.contains("/assets/vfx/pixel_beam/"), "빔 에셋 사본 무시(라이선스)")
