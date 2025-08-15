extends HSlider

func _gui_input(event):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			self.value -= 1
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			self.value += 1
			accept_event()
