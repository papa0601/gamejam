class_name EtherController
extends Node2D

## 에테르 생성은 보유량과 분리합니다. 생산된 양은 조립자가 구독합니다.
signal ether_generated(amount)
signal manual_ether_generated(amount)
signal automatic_ether_generated(amount)

var ether_per_click = 1.0
var ether_per_second = 0.0

var ether_progress: float = 0.0

@onready var timer: Timer = $Timer

func _ready() -> void:
	timer.timeout.connect(_on_timer_timeout)

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("EtherClick") and not _is_pointer_over_interactive_control():
		_add_progress(ether_per_click, true)

func _on_timer_timeout() -> void:
	_add_progress(ether_per_second, false)

func _add_progress(amount, manual := false) -> void:
	if EconomyNumber.compare(amount, 0) <= 0:
		return
	if amount is String:
		ether_generated.emit(amount)
		_emit_source(amount, manual)
		return
	ether_progress += amount
	var generated := floori(ether_progress)
	if generated <= 0:
		return
	ether_progress -= generated
	ether_generated.emit(generated)
	_emit_source(generated, manual)

func _emit_source(amount, manual: bool) -> void:
	if manual:
		manual_ether_generated.emit(amount)
	else:
		automatic_ether_generated.emit(amount)

func _is_pointer_over_interactive_control() -> bool:
	var hovered := get_viewport().gui_get_hovered_control()
	return is_interactive_control(hovered)

## 말풍선 내부 텍스트를 눌러도 상위 입력 영역의 에테르 차단 규칙을 따릅니다.
func is_interactive_control(control: Control) -> bool:
	var current: Node = control
	while current != null:
		if current.get_meta("blocks_ether_click", false) or current is BaseButton or current is Range or current is TextEdit or current is LineEdit or current is ScrollContainer:
			return true
		current = current.get_parent()
	return false
