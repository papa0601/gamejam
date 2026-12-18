extends RichTextLabel

func _on_star_essence_changed(current) -> void:
	text = EconomyFormat.number(current)
