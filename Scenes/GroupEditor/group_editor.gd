extends VBoxContainer
class_name GroupEditor


signal changed(group: Group)
signal delete(group: Group)


@onready var flag_enable := $Options/Enable
@onready var flag_repeat := $Options/Repeat
@onready var add_permutation := $Options/AddPermutation
@onready var del_permutation := $Options/DelPermutation
@onready var delete_group := $Options/Delete
@onready var permutations := $Permutations

var group: Group


func load_group(_group: Group):	
	self.group = _group
	visible = true
	flag_enable.set_pressed_no_signal(group.enable)
	flag_repeat.set_pressed_no_signal(group.repeat)
	flag_repeat.disabled = not group.enable
	add_permutation.disabled = not group.enable
	del_permutation.disabled = true		
	flag_enable.disabled = group.is_root
	delete_group.disabled = group.is_root
	permutations.load_group(group)


func unload() -> void:
	visible = false
	group = null


func _ready():
	visible = false


func _on_enable_toggled(toggled_on: bool) -> void:
	group.enable = toggled_on
	changed.emit(group)


func _on_repeat_toggled(toggled_on: bool) -> void:
	group.repeat = toggled_on
	changed.emit(group)


func _on_delete_pressed() -> void:
	delete.emit(group)


func _on_add_permutation_pressed() -> void:
	var permutation = Permutation.new()
	group.permutations.append(permutation)
	changed.emit(group)


func _on_del_permutation_pressed() -> void:
	permutations.delete_selected_permutations()
	changed.emit(group)


func _on_permutations_changed() -> void:
	changed.emit(group)


func _on_permutations_selection_changed(selected_row_count: int) -> void:
	del_permutation.disabled = selected_row_count == 0
