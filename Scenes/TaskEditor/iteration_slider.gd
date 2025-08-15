extends HSlider

# Dirty hack to prevent double steps with the wheel
var wheel_cooldown_until: int
const wheel_cooldown_time: int = 100 # ms

func _gui_input(event):
	var time = Time.get_ticks_msec()
	var can_handle_the_wheel = time >= wheel_cooldown_until
		
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if can_handle_the_wheel:
				value -= 1
				wheel_cooldown_until = time + wheel_cooldown_time
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if can_handle_the_wheel:
				value += 1
				wheel_cooldown_until = time + wheel_cooldown_time
			accept_event()
