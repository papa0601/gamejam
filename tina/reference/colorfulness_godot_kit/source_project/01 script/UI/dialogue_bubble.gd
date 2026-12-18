class_name DialogueBubble
extends PanelContainer

## UI는 페이지 표시만 진행하며 발화 전환은 토큰과 함께 Director에 요청합니다.
signal advance_requested(token: int)
signal line_finished(token: int)

var config: DialogueConfig
var body: RichTextLabel
var speaker_label: Label
var pages: Array[String] = []
var page_index := 0
var token := -1
var suspended := false
var elapsed := 0.0
var read_elapsed := 0.0
var completed := false
var full_text := ""
var preferred_size := Vector2.ZERO
var _page_width := 0.0
var _last_viewport_size := Vector2.ZERO

func setup(definition: DialogueConfig) -> void:
	config = definition
	theme = preload("res://04 font/ui_theme.tres")
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_meta("blocks_ether_click", true)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if config.panel_style != null:
		var style: StyleBox = config.panel_style.duplicate()
		for side in ["left", "top", "right", "bottom"]:
			style.set("content_margin_" + side, 0.0)
		add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, config.padding)
	add_child(margin)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	margin.add_child(content)
	speaker_label = Label.new()
	speaker_label.clip_text = true
	speaker_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	speaker_label.add_theme_font_size_override("font_size", config.font_size)
	speaker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(speaker_label)
	body = RichTextLabel.new()
	body.bbcode_enabled = false
	body.fit_content = false
	body.scroll_active = false
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("normal_font_size", config.font_size)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	content.add_child(body)
	hide()

## 페이지는 전체 문장을 먼저 측정해 확보하고 스트리밍 중에는 크기를 바꾸지 않습니다.
func show_line(line: DialogueLine, speaker: DialogueSpeaker, playback_token: int) -> void:
	token = playback_token
	full_text = line.text
	speaker_label.text = speaker.display_name
	page_index = 0
	_repaginate(full_text)
	show()
	_show_page()

func _font() -> Font:
	return get_theme_font("font", "Label")

func _measure(text: String, width: float) -> Vector2:
	return _font().get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, config.font_size, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE)

func _repaginate(text: String) -> void:
	_last_viewport_size = get_viewport_rect().size
	var available_width := maxf(64.0, floorf((_last_viewport_size.x - config.screen_margins.x - config.screen_margins.z) / 4.0) * 4.0)
	var outer_width := minf(config.max_width, available_width)
	var max_content_width := outer_width - config.padding * 2
	var natural_width := _font().get_string_size(speaker_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, config.font_size).x
	for line in text.split("\n"):
		natural_width = maxf(natural_width, _font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, config.font_size).x)
	_page_width = minf(max_content_width, maxf(32.0, ceilf(natural_width / 4.0) * 4.0))
	var heading_height := ceilf(_font().get_height(config.font_size) / 4.0) * 4.0
	var max_height := maxf(heading_height, _last_viewport_size.y - config.screen_margins.y - config.screen_margins.w - config.padding * 2 - heading_height - 8.0)
	pages.clear()
	var remainder := text
	while not remainder.is_empty():
		var low := 1
		var high := remainder.length()
		var fit := 1
		while low <= high:
			var middle := (low + high) / 2
			if _measure(remainder.left(middle), _page_width).y <= max_height:
				fit = middle
				low = middle + 1
			else:
				high = middle - 1
		if fit < remainder.length():
			var word_end := remainder.left(fit).rfind(" ")
			if word_end > fit / 2:
				fit = word_end + 1
		pages.append(remainder.left(fit))
		remainder = remainder.substr(fit)
	if pages.is_empty():
		pages.append("")

func _show_page() -> void:
	elapsed = 0.0
	read_elapsed = 0.0
	completed = false
	body.text = pages[page_index]
	body.visible_characters = 0
	var measured := _measure(body.text, _page_width)
	var text_height := ceilf(measured.y / 4.0) * 4.0
	body.custom_minimum_size = Vector2(_page_width, text_height)
	speaker_label.custom_minimum_size.y = ceilf(_font().get_height(config.font_size) / 4.0) * 4.0
	preferred_size = Vector2(_page_width + config.padding * 2, text_height + speaker_label.custom_minimum_size.y + 8 + config.padding * 2)
	custom_minimum_size = preferred_size
	size = preferred_size

func _process(delta: float) -> void:
	step(delta)

## 테스트에서도 같은 시간 진행을 사용합니다. 페이지 완료는 한 번만 발행합니다.
func step(delta: float) -> void:
	if suspended or not visible or completed or token < 0:
		return
	if _last_viewport_size != get_viewport_rect().size:
		var remaining := "".join(pages.slice(page_index))
		_repaginate(remaining)
		page_index = 0
		_show_page()
	var count := body.get_total_character_count()
	var reveal_seconds := count / maxf(config.characters_per_second, 0.001)
	var previous := elapsed
	elapsed += maxf(delta, 0.0)
	body.visible_characters = mini(count, floori(elapsed * config.characters_per_second))
	if elapsed >= reveal_seconds:
		read_elapsed += elapsed - maxf(previous, reveal_seconds)
		if read_elapsed >= maxf(config.minimum_read_seconds, count * config.read_seconds_per_character):
			_next_page(false)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		accept_event()
		click_advance()

## 첫 클릭은 공개를 완료하고 다음 클릭은 대기 시간을 건너뜁니다.
func click_advance() -> void:
	if suspended or completed or token < 0:
		return
	var count := body.get_total_character_count()
	if body.visible_characters < count:
		body.visible_characters = count
		elapsed = count / maxf(config.characters_per_second, 0.001)
	else:
		_next_page(true)

func _next_page(clicked: bool) -> void:
	if page_index + 1 < pages.size():
		page_index += 1
		_show_page()
	else:
		completed = true
		if clicked:
			advance_requested.emit(token)
		else:
			line_finished.emit(token)

func clear() -> void:
	token = -1
	completed = true
	hide()
