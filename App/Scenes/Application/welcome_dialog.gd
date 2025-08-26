extends Window
class_name WelcomeDialog


@onready var show_welcome_dialog := $MarginContainer/VBoxContainer/HBoxContainer/Show as CheckBox


func _ready() -> void:
	show_welcome_dialog.set_pressed_no_signal(Application.show_welcome_dialog)


func _on_close_requested() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE:
			hide()


func _on_start_button_pressed() -> void:
	hide()


func _on_show_pressed() -> void:
	Application.show_welcome_dialog = false
	Application.save_config()
	hide()
