extends Tree

signal unhandled_key_input(event: InputEvent)

func _unhandled_key_input(event: InputEvent) -> void:
	unhandled_key_input.emit(event)
