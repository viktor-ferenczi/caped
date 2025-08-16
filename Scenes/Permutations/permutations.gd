extends Tree
class_name Permutations

signal changed()
signal selection_changed(selected_row_count: int)

@export var editable: bool = true

@onready var picker := $Picker

var group: Group
var root: TreeItem


func _ready() -> void:
	set_column_custom_minimum_width(0, 380)


func load_group(group_: Group):
	self.group = group_
	clear()
	root = create_item(null)
	for permutation in group.permutations:
		load_permutation(permutation)
	
	
func load_permutation_stack(permutation_stack: Array[Permutation]):
	var tmp_group := Group.new()
	tmp_group.permutations.append_array(permutation_stack)
	load_group(tmp_group)


func notify_change():
	changed.emit()


func get_selected_row_count() -> int:
	if root == null:
		return 0
		
	var count = 0
	for item in root.get_children():
		if item.is_selected(0):
			count += 1
			
	return count


func delete_selected_permutations():
	var del: Array[int] = []
	for item in root.get_children():
		if item.is_selected(0):
			var index = item.get_metadata(0)
			del.append(index)
	
	del.sort()
	del.reverse()
	for index in del:
		group.permutations.remove_at(index)
		
	notify_change()


func load_permutation(p: Permutation):
	var index = root.get_child_count()
	var item := create_item(root)
	item.set_metadata(0, index)
	item.set_text(0, str(1 + index))
	var disabled = not group.enable
	add_color_button(item, index, "Color 1", p.color1, disabled)
	add_color_button(item, index, "Color 2", p.color2, disabled)
	add_checkbox(item, index, "Recolor markers", p.recolor_markers, disabled)
	add_marker_button(item, index, "Marker 1", p.marker1, disabled)
	add_marker_button(item, index, "Marker 2", p.marker2, disabled)
	add_orientation(item, index, "Orientation", p.orientation, disabled)
	add_checkbox(item, index, "Transform markers", p.transform_markers, disabled)


func add_color_button(item: TreeItem, index: int, tooltip: String, color: int, disabled: bool = false):
	item.add_button(0, GraphicsProvider.render_cell(32, color, 0xff).texture, 10 * index + item.get_button_count(0), disabled, tooltip)


func add_marker_button(item: TreeItem, index: int, tooltip: String, marker: int, disabled: bool = false):
	item.add_button(0, GraphicsProvider.render_cell(32, 0xb, marker).texture, 10 * index + item.get_button_count(0), disabled, tooltip)


func add_checkbox(item: TreeItem, index: int, tooltip: String, checked: bool, disabled: bool = false):
	item.add_button(0, GraphicsProvider.render_button(32, GraphicsProvider.ATLAS_PADDING, GraphicsProvider.ATLAS_GRAY_X if checked else GraphicsProvider.ATLAS_PADDING).texture, 10 * index + item.get_button_count(0), disabled, tooltip)


func add_orientation(item: TreeItem, index: int, tooltip: String, orientation: int, disabled: bool = false):
	item.add_button(0, GraphicsProvider.render_button(32, GraphicsProvider.ATLAS_PADDING, GraphicsProvider.ATLAS_ORIENTATIONS + (orientation & 7)).texture, 10 * index + item.get_button_count(0), disabled, tooltip)


func _on_button_clicked(item: TreeItem, _column: int, id: int, mouse_button_index: int) -> void:
	if not editable:
		return
		
	@warning_ignore("integer_division")
	var index = id / 10
	var button = id % 10
	var permutation = group.permutations[index]
	match button:
		0:
			if mouse_button_index == 1:
				picker.prepare_picking_color(id)
				open_picker(item, id)
			else:
				permutation.color1 = 0xf
				notify_change()
		1:
			if mouse_button_index == 1:
				picker.prepare_picking_color(id)
				open_picker(item, id)
			else:
				permutation.color2 = 0xf
				notify_change()
		2:
			permutation.recolor_markers = not permutation.recolor_markers
			notify_change()
		3:
			if mouse_button_index == 1:
				picker.prepare_picking_marker(id)
				open_picker(item, id)
			else:
				permutation.marker1 = 0xff
				notify_change()
		4:
			if mouse_button_index == 1:
				picker.prepare_picking_marker(id)
				open_picker(item, id)
			else:
				permutation.marker2 = 0xff
				notify_change()
		5:
			var delta := 1 if mouse_button_index == 1 else 4
			permutation.orientation = (permutation.orientation + delta) & 7
			notify_change()
		6:
			permutation.transform_markers = not permutation.transform_markers
			notify_change()


func open_picker(item: TreeItem, id: int):
	var item_position := get_item_area_rect(item).position
	# FIXME: Hardcoded numbers depending on the theme and icons izes
	var button := id % 10
	item_position += Vector2(100 + 45 * button, 40)
	picker.open_popup(self, item_position)


func _on_picker_completed(target: Variant, selected_color: int, selected_marker: int) -> void:
	var id = target as int
	@warning_ignore("integer_division")
	var index = id / 10
	var button = id % 10
	var permutation = group.permutations[index]
	match button:
		0:
			permutation.color1 = selected_color
		1:
			permutation.color2 = selected_color
		3:
			permutation.marker1 = selected_marker
		4:
			permutation.marker2 = selected_marker
	notify_change()


func _on_cell_selected() -> void:
	var count := get_selected_row_count()
	selection_changed.emit(count)
