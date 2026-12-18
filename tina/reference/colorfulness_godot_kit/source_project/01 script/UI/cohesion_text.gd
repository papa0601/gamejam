extends RichTextLabel

var capacity

func _on_cohesion_changed(current, maximum) -> void:
	capacity = maximum
	text = "%s/%s" % [EconomyFormat.number(current), EconomyFormat.number(capacity)]
