extends Window
class_name CapedConfigDialog


func _ready() -> void:
	$TabContainer/Configuration.show()


func _on_close_requested() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE:
			hide()


func _on_submission_license_accepted() -> void:
	hide()


func _on_submission_license_declined() -> void:
	hide()


func _on_submission_consent_revoked() -> void:
	hide()


func open_for_consent(next: Callable) -> void:
	$TabContainer/Submission.set_next(next)
	$TabContainer/Submission.show()
	popup_centered()


func _on_about_to_popup() -> void:
	$TabContainer/Submission.prepare()
