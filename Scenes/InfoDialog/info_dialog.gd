extends Window


func _on_close_requested() -> void:
	hide()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE:
			hide()
