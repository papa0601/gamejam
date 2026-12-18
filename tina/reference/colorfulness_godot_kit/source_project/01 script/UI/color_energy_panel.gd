extends Control

@onready var detail_panel: Panel = $DetailPanel
@onready var toggle_button: Button = $Header/ToggleButton

var is_expanded := false

func _ready() -> void:
	toggle_button.pressed.connect(_on_toggle_button_pressed)
	_set_expanded(false)

func _on_toggle_button_pressed() -> void:
	_set_expanded(not is_expanded)

func _on_color_energy_changed(energies: Dictionary) -> void:
	for row in $DetailPanel/Rows.get_children():
		var color_id: String = row.get_meta("color_id")
		row.get_node("Amount").text = EconomyFormat.number(int(energies.get(color_id, 0)))

func _set_expanded(expanded: bool) -> void:
	is_expanded = expanded
	detail_panel.visible = is_expanded
	toggle_button.text = "색채 에너지 %s" % ("▲" if is_expanded else "▼")
