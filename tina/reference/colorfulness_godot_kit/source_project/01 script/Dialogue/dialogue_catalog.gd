class_name DialogueCatalog
extends RefCounted

const HEADERS := ["line_id", "dialogue_id", "order", "speaker_id", "text"]
var dialogues: Dictionary = {}
var speakers: Dictionary = {}
var errors: PackedStringArray = []
var config: DialogueConfig

## 공통 CSV 구조 검사와 대사 참조 검사를 함께 수행하며 잘못된 카탈로그는 사용하지 않습니다.
func load_config(definition: DialogueConfig) -> void:
	config = definition
	dialogues.clear()
	speakers.clear()
	errors.clear()
	for value in [config.max_width, config.padding, config.font_size, config.screen_margins.x, config.screen_margins.y, config.screen_margins.z, config.screen_margins.w]:
		if value < 0 or value % 4 != 0:
			errors.append("대사 표시 수치는 음수가 아닌 4px 격자여야 합니다")
	if config.max_width <= config.padding * 2 or config.font_size <= 0 or config.characters_per_second <= 0.0 or config.minimum_read_seconds < 0.0 or config.read_seconds_per_character < 0.0 or config.queue_limit < 1:
		errors.append("대사 크기·재생 시간·대기열 설정 오류")
	for seconds in [config.lumi_auto_interval_range_seconds.x, config.lumi_auto_interval_range_seconds.y]:
		if seconds < 4.0 or fmod(seconds, 4.0) != 0.0:
			errors.append("루미 자동 대사 간격은 4초 이상의 4초 격자여야 합니다")
	var npc_ids := {}
	for speaker in config.speakers:
		if speaker == null or speaker.speaker_id.is_empty() or speaker.display_name.is_empty():
			errors.append("화자 ID·이름 누락")
			continue
		if speakers.has(speaker.speaker_id):
			errors.append("중복 화자: %s" % speaker.speaker_id)
		if not speaker.npc_id.is_empty():
			if npc_ids.has(speaker.npc_id):
				errors.append("중복 NPC: %s" % speaker.npc_id)
			npc_ids[speaker.npc_id] = true
		speakers[speaker.speaker_id] = speaker
	if not speakers.has(&"lumi"):
		errors.append("루미 화자 정의 누락")
	var document := CsvReader.read_document(config.csv_path)
	errors.append_array(document.errors)
	errors.append_array(validate_rows(document.headers, document.rows, speakers))
	if errors.is_empty():
		for row in document.rows:
			var line := DialogueLine.new()
			line.line_id = StringName(row.line_id)
			line.dialogue_id = StringName(row.dialogue_id)
			line.order = int(row.order)
			line.speaker_id = StringName(row.speaker_id)
			line.text = row.text
			if not dialogues.has(line.dialogue_id):
				dialogues[line.dialogue_id] = []
			dialogues[line.dialogue_id].append(line)
		for lines in dialogues.values():
			lines.sort_custom(func(a: DialogueLine, b: DialogueLine) -> bool: return a.order < b.order)
		for speaker in speakers.values():
			if not dialogues.has(speaker.default_dialogue):
				errors.append("기본 대사 참조 오류: %s" % speaker.speaker_id)
		var event_keys := {}
		for binding in config.events:
			if binding == null:
				errors.append("빈 사건 연결")
				continue
			var key := "%s:%s" % [binding.event, binding.target_id]
			if binding.event.is_empty() or event_keys.has(key) or not dialogues.has(binding.dialogue_id):
				errors.append("사건 연결 오류: %s" % key)
			event_keys[key] = true
		for binding in config.lumi_auto_dialogues:
			if binding == null or binding.progress_key.is_empty() or not dialogues.has(binding.dialogue_id):
				errors.append("루미 자동 대사 연결 오류")
	if not errors.is_empty():
		dialogues.clear()

static func validate_rows(headers: PackedStringArray, rows: Array, known_speakers: Dictionary = {}) -> PackedStringArray:
	var result: PackedStringArray = []
	for header in HEADERS:
		if not headers.has(header):
			result.append("대사 필수 열 누락: %s" % header)
	if not result.is_empty():
		return result
	var ids := {}
	var orders := {}
	for row in rows:
		var key := "%s:%d" % [row.dialogue_id, int(row.order)]
		if row.line_id.is_empty() or ids.has(row.line_id):
			result.append("중복 또는 빈 line_id: %s" % row.line_id)
		if row.dialogue_id.is_empty() or not String(row.order).is_valid_int() or int(row.order) < 0 or orders.has(key):
			result.append("대사 순서 오류: %s" % key)
		if row.text.is_empty() or row.speaker_id.is_empty() or (not known_speakers.is_empty() and not known_speakers.has(StringName(row.speaker_id))):
			result.append("대사 텍스트·화자 오류: %s" % row.line_id)
		ids[row.line_id] = true
		orders[key] = true
	return result

func find_event(event: StringName, target: StringName) -> StringName:
	var fallback: StringName
	for binding in config.events:
		if binding.event != event:
			continue
		if binding.target_id == target:
			return binding.dialogue_id
		if binding.target_id.is_empty():
			fallback = binding.dialogue_id
	return fallback

## 같은 키의 후보 중 하나를 무작위로 고르고, 일치 키가 없으면 default 후보를 사용합니다.
func find_lumi_auto_dialogue(progress_key: StringName) -> StringName:
	var matches: Array[StringName] = []
	var fallback: Array[StringName] = []
	for binding in config.lumi_auto_dialogues:
		if binding.progress_key == progress_key:
			matches.append(binding.dialogue_id)
		elif binding.progress_key == &"default":
			fallback.append(binding.dialogue_id)
	var candidates := matches if not matches.is_empty() else fallback
	return candidates.pick_random() if not candidates.is_empty() else &""
