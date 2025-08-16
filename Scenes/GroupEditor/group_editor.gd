extends VBoxContainer
class_name GroupEditor


signal changed(group: Group)
signal delete(group: Group)


@onready var flag_enable := $Options/Enable
@onready var flag_repeat := $Options/Repeat

var group: Group


func load_group(_group: Group):	
	self.group = _group
	visible = true
	reload_flags()


func unload() -> void:
	visible = false
	group = null


func reload_flags():
	flag_enable.set_pressed_no_signal(group.enable)
	flag_repeat.set_pressed_no_signal(group.repeat)
	flag_repeat.disabled = not group.enable


func refresh_notify():
	reload_flags()
	changed.emit(group)


func _ready():
	visible = false


func _on_enable_toggled(toggled_on: bool) -> void:
	group.enable = toggled_on
	refresh_notify()


func _on_repeat_toggled(toggled_on: bool) -> void:
	group.repeat = toggled_on
	refresh_notify()


func _on_delete_pressed() -> void:
	delete.emit(group)
