class_name Lang
extends RefCounted

## [singularity3] 언어. 한국어 원문이 곧 번역 키이고, 영어는 data/i18n/en.json(원문 → 영어)에 있다.
## - 정해진 문구를 Label·Button에 그대로 넣으면 Godot이 알아서 번역하고, 언어를 바꾸면 바로 바뀐다.
## - 값을 끼우는 문장은 "..." % [...] 대신 Lang.f("...", [...])를 쓴다(문장과 문자열 값을 각각 번역한 뒤 끼운다).
## - 글자를 잘라 쓰거나 길이를 재는 곳은 Lang.t()로 먼저 번역한다.
## 새 문구를 넣으면 en.json에도 넣는다. 빠지면 tests/language_test.gd가 실패한다.

const KOREAN := "ko"
const ENGLISH := "en"
const TABLE_PATH := "res://data/i18n/en.json"

static var _loaded := false


static func install() -> void:
	if _loaded:
		return
	_loaded = true
	var table: Variant = JSON.parse_string(FileAccess.get_file_as_string(TABLE_PATH))
	if not table is Dictionary:
		push_error("Lang: 번역 표를 읽을 수 없습니다 %s" % TABLE_PATH)
		return
	var translation := Translation.new()
	translation.locale = ENGLISH
	for key in table:
		translation.add_message(key, table[key])
	TranslationServer.add_translation(translation)


static func t(text: String) -> String:
	return String(TranslationServer.translate(text))


static func f(format: String, values: Array) -> String:
	return t(format) % values.map(func(v: Variant) -> Variant: return t(v) if v is String else v)


static func is_english() -> bool:
	return TranslationServer.get_locale().begins_with(ENGLISH)


## 영어는 같은 뜻이라도 글자 수가 두 배쯤이다. 글자 수로 재는 시간에 곱한다.
static func letter_pace() -> float:
	return 0.55 if is_english() else 1.0
