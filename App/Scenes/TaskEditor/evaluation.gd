extends VSplitContainer

@onready var iteration_box := $VBox/Iteration
@onready var iteration_slider := $VBox/Iteration/Slider
@onready var iteration_value := $VBox/Iteration/Value
@onready var sample_state := $VBox2/SampleStates

const wheel_direction: int = 1
var wheel_scroll_enabled: bool
var cooldown_timer := CooldownTimer.new()


func control_iteration_slider_with_wheel(event: InputEvent):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if cooldown_timer.check():
				cooldown_timer.reset()
				iteration_slider.value += wheel_direction
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if cooldown_timer.check():
				cooldown_timer.reset()
				iteration_slider.value -= wheel_direction
			accept_event()


func set_iteration(count: int, iteration: int):
	iteration_box.modulate.a = 1.0 if count > 1 else 0.5
	iteration_slider.max_value = max(0, count - 1)
	iteration_slider.set_value_no_signal(iteration)
	update_iteration_label()
	
	
func update_iteration_label():
	var value = int(round(iteration_slider.value))
	var max_value = int(round(iteration_slider.max_value))
	if max_value > 0:
		iteration_value.text = "%d / %d" % [1 + value, 1 + max_value]
	else:
		iteration_value.text = ""


func _on_slider_value_changed(_value: float) -> void:
	update_iteration_label()


# FIXME:
#func _on_scroll_gui_input(_event: InputEvent) -> void:
	#if Input.is_key_pressed(KEY_CTRL):
		#wheel_scroll_enabled = true
		#$Scroll.mouse_filter = MouseFilter.MOUSE_FILTER_IGNORE
		#accept_event()


# FIXME:
#func _on_gui_input(event: InputEvent) -> void:
	#if not Input.is_key_pressed(KEY_CTRL):
		#wheel_scroll_enabled = false
		#$VBox2/Scroll.mouse_filter = MouseFilter.MOUSE_FILTER_PASS
	#
	#if wheel_scroll_enabled:
		#control_iteration_slider_with_wheel(event)


func _on_slider_gui_input(event: InputEvent) -> void:
	control_iteration_slider_with_wheel(event)


func _on_v_box_2_resized() -> void:
	if sample_state != null:
		sample_state.update_sizes(size.x - 16)
