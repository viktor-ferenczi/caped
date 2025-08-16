extends VBoxContainer

@onready var iteration_box := $Iteration
@onready var iteration_slider := $Iteration/Slider
@onready var iteration_label := $Iteration/Label

const wheel_direction: int = 1
var wheel_scroll_enabled: bool
var cooldown_timer := CooldownTimer.new()


func control_iteration_slider_with_wheel(event: InputEvent):
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if cooldown_timer.check():
				iteration_slider.value += wheel_direction
				cooldown_timer.reset()
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if cooldown_timer.check():
				iteration_slider.value -= wheel_direction
				cooldown_timer.reset()
			accept_event()


func set_iteration(count: int, iteration: int):
	iteration_slider.max_value = max(0, count - 1)
	iteration_slider.set_value_no_signal(iteration)
	
	var color := Color.WHITE if count > 1 else Color.TRANSPARENT
	iteration_slider.modulate = color
	iteration_label.modulate = color
	
	update_iteration_label()
	
	
func update_iteration_label():
	iteration_label.text = "%d / %d" % [1 + iteration_slider.value, 1 + iteration_slider.max_value]


func _on_slider_value_changed(_value: float) -> void:
	update_iteration_label()


func _on_scroll_gui_input(_event: InputEvent) -> void:
	if Input.is_key_pressed(KEY_CTRL):
		wheel_scroll_enabled = true
		$Scroll.mouse_filter = MouseFilter.MOUSE_FILTER_IGNORE
		accept_event()


func _on_gui_input(event: InputEvent) -> void:
	if not Input.is_key_pressed(KEY_CTRL):
		wheel_scroll_enabled = false
		$Scroll.mouse_filter = MouseFilter.MOUSE_FILTER_PASS
	
	if wheel_scroll_enabled:
		control_iteration_slider_with_wheel(event)


func _on_slider_gui_input(event: InputEvent) -> void:
	control_iteration_slider_with_wheel(event)
