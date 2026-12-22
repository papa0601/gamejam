extends Node

## [singularity3] 오토로드 LanguageSettings — 언어 선택의 단일 창구.
## 저장: SaveService.options.language ("ko" / "en"). 고른 적이 없으면("") 시스템·브라우저 언어가 한국어일 때만 한국어, 아니면 영어.

func _ready() -> void:
	Lang.install()
	SaveService.progress_changed.connect(apply)
	apply()


func current() -> String:
	var chosen: Variant = SaveService.options.get("language", "")
	if chosen is String and chosen in [Lang.KOREAN, Lang.ENGLISH]:
		return chosen
	return Lang.KOREAN if OS.get_locale_language() == Lang.KOREAN else Lang.ENGLISH


func choose(language: String) -> void:
	SaveService.set_option("language", language) # progress_changed → apply


func apply() -> void:
	if TranslationServer.get_locale() != current():
		TranslationServer.set_locale(current())
