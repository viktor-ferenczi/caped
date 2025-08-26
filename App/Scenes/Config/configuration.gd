extends MarginContainer


@onready var ui_scale_slider = $Grid/UIScale/Slider as HSlider
@onready var ui_scale_value = $Grid/UIScale/Value as Label
@onready var show_welcome_dialog = $Grid/ShowWelcomeDialog


func _ready() -> void:
	ui_scale_slider.value = Application.ui_scale_override
	update_ui_scale_label()
	show_welcome_dialog.set_pressed_no_signal(Application.show_welcome_dialog)


func _on_slider_value_changed(value: float) -> void:
	update_ui_scale_label()
	Application.ui_scale_override = ui_scale_slider.value
	Application.save_config()
	
	
func update_ui_scale_label():
	var value := ui_scale_slider.value as float
	var text: String
	if value < 0.49:
		ui_scale_slider.set_value_no_signal(0.0)
		text = "Auto"
	else:
		text = "%.3f" % value
	ui_scale_value.text = text


func _on_show_welcome_dialog_pressed() -> void:
	Application.show_welcome_dialog = show_welcome_dialog.button_pressed
	Application.save_config()
