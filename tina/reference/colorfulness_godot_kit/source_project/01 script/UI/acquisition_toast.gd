class_name AcquisitionToast
extends Control

@onready var message_label: Label = $Message
var active_tween: Tween
var pending_messages: Array[String] = []

## 획득본과 출처 행성을 받아 화면 상단에 텍스트를 Tween으로 표시합니다.
func show_acquisition(piece: MemoryPiece, planet: CsvPlanetData, is_respawn: bool = false) -> void:
	show_notice("%s에서 %s이(가) 다시 나타났습니다" % [planet.display_name, piece.display_name()] if is_respawn else "%s에서 %s을(를) 획득" % [planet.display_name, piece.display_name()])

func show_notice(message: String) -> void:
	if visible and active_tween != null and active_tween.is_running():
		pending_messages.append(message)
		return
	if active_tween:
		active_tween.kill()
	message_label.text = message
	modulate = Color(1, 1, 1, 0)
	position.y = 120.0
	visible = true
	active_tween = create_tween()
	active_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	active_tween.parallel().tween_property(self, "position:y", 80.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	active_tween.tween_interval(1.8)
	active_tween.tween_property(self, "modulate:a", 0.0, 0.35)
	active_tween.tween_callback(func() -> void:
		visible = false
		if not pending_messages.is_empty():
			show_notice(pending_messages.pop_front()))
