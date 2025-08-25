extends HBoxContainer
class_name GroupEditor


signal changed(group: Group)
signal delete(group: Group)


@onready var permutation_editor := $PermutationEditor

var group: Group


func load_group(_group: Group):	
	self.group = _group
	show()
	permutation_editor.load_group(group)


func unload() -> void:
	hide()
	group = null
	permutation_editor.unload()


func _ready():
	hide()


func _on_delete_pressed() -> void:
	delete.emit(group)


func _on_permutation_editor_changed() -> void:
	changed.emit(group)
