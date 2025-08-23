extends MarginContainer


func _on_slider_value_changed(value: float) -> void:
	$Grid/UIScale/Value.text = "%.3f" % value
