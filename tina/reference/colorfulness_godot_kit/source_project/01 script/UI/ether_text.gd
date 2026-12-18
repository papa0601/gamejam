extends RichTextLabel

func _on_ether_changed(current, capacity) -> void:
	text = "%s/%s" % [EconomyFormat.number(current), EconomyFormat.number(capacity)]
