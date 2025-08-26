extends VBoxContainer
class_name RuleEditor

signal changed(rule: Rule)
signal delete(rule: Rule)

@onready var rule_nb := $Neighborhood as GridControl
@onready var rule_size := $Size/Slider
@onready var rule_nb_label := $Size/Label

@onready var picker := get_tree().root.get_node("/root/Application/Picker") as Picker

var rule: Rule
var copied_color: int = -1
var copied_marker: int = -1


class PickerTarget:
	var cell_position: Vector2i
	func _init(cell_position_: Vector2i):
		cell_position = cell_position_


func _ready() -> void:
	hide()
	picker.connect("canceled", _on_picker_canceled)
	picker.connect("completed", _on_picker_completed)


func load_rule(_rule: Rule):	
	self.rule = _rule
	show()
	reload()


func unload() -> void:
	hide()
	rule = null


func reload():
	var s := rule.neighborhood.size.x
	rule_size.value = s
	rule_nb_label.text = "%dx%d" % [s, s]
	@warning_ignore("integer_division")
	rule_nb.zoom = min(32, size.x / s)
	rule_nb.load_grid(rule.neighborhood)


func refresh_notify():
	rule_nb.refresh()
	changed.emit(rule)


func clear_picked_cell_flag(picked_cell_position: Vector2i):
	rule_nb.grid.clear_flag(picked_cell_position, Grid.Flags.Match)
	rule_nb.refresh()


func _on_rule_size_value_changed(value: float) -> void:
	var s := int(value)
	var sz := Vector2i(s, s)
	if rule != null and rule.neighborhood.size == sz:
		return
		
	rule.resize_neighborhood(sz)
	load_rule(rule)
	changed.emit(rule)


func _on_neighborhood_cell_clicked(grid: Grid, cell_position: Vector2i, button_index: int) -> void:
	if button_index == 1:
		on_nb_cell_left_clicked(grid, cell_position)
	elif button_index == 2:
		on_nb_cell_right_clicked(grid, cell_position)


func on_nb_cell_left_clicked(grid: Grid, cell_position: Vector2i) -> void:
	var nb := rule_nb.grid
	if Input.is_key_pressed(KEY_CTRL):
		copied_color = nb.get_color(cell_position)
		copied_marker = nb.get_marker(cell_position)
	elif Input.is_key_pressed(KEY_SHIFT):
		var modified := false
		if copied_color >= 0:
			if nb.set_color(cell_position, copied_color):
				modified = true
		if copied_marker >= 0:
			if nb.set_marker(cell_position, copied_marker):
				modified = true
		if modified:
			refresh_notify()
	else:
		rule_nb.grid.set_flag(cell_position, Grid.Flags.Match)
		rule_nb.refresh()
		picker.prepare_picking_cell(PickerTarget.new(cell_position), false)
		var cell_coordinates := rule_nb.get_cell_coordinates(cell_position + Vector2i.ONE)
		picker.open_popup(rule_nb, cell_coordinates)


func on_nb_cell_right_clicked(grid: Grid, cell_position: Vector2i) -> void:
	var marker = grid.get_marker(cell_position)
	if marker == 0xff or Input.is_key_pressed(KEY_CTRL):
		grid.set_color(cell_position, 0xf)
	else:
		grid.set_marker(cell_position, 0xff)
	refresh_notify()


func _on_picker_completed(target: Variant, selected_color: int, selected_marker: int) -> void:
	if not rule:
		return
		
	var picked_cell_position: Vector2i
	if target is PickerTarget:
		picked_cell_position = target.cell_position
	else:
		return
		
	copied_color = -1
	copied_marker = -1
	if selected_color == 0xb:
		rule.neighborhood.set_marker(picked_cell_position, selected_marker)
		copied_marker = selected_marker
	else:
		rule.neighborhood.set_color(picked_cell_position, selected_color)
		copied_color = selected_color
	
	clear_picked_cell_flag(picked_cell_position)
	refresh_notify()


func _on_picker_canceled(target: Variant) -> void:
	if not rule:
		return
		
	if target is PickerTarget:
		clear_picked_cell_flag(target.cell_position)


func _on_delete_pressed() -> void:
	delete.emit(rule)
