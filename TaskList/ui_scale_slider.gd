extends HSlider


func _on_value_changed(value: float) -> void:
	print("UI scale: %.3f" % value)
	ThemeDB.get_default_theme().default_base_scale = value
	#_reassign_theme(get_tree().root)

func _reassign_theme(node: Node):
	if node is Control:
		var old_theme = node.theme
		node.theme = null
		node.theme = old_theme
	for child in node.get_children():
		_reassign_theme(child)
