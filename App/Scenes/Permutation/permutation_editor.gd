extends HBoxContainer

signal changed()

@export var editable: bool = true:
	get:
		return editable
	set(value):
		if editable == value:
			return
		editable = value
		if buttons_box1 != null:
			buttons_box1.visible = editable
			buttons_box2.visible = editable
		if permutations != null:
			permutations.deselect_all()

@onready var permutations := $Permutations as Tree
@onready var buttons_box1 := $Buttons1
@onready var buttons_box2 := $Buttons2
@onready var add_digit_permutations_button := $Buttons1/AddDigitPermutations
@onready var add_permutation := $Buttons1/AddPermutation
@onready var del_permutation := $Buttons1/DelPermutation
@onready var rotate_colors_button := $Buttons2/RotateColors
@onready var rotate_digits_button := $Buttons2/RotateDigits
@onready var del_all_permutations := $Buttons2/DelAllPermutations

@onready var empty_icon := preload("res://Resources/Icons/Generated/Empty.png")
@onready var swap_arrow_icon := preload("res://Resources/Icons/Generated/SwapArrow.png")

@onready var picker := get_tree().root.get_node("/root/Application/Picker") as Picker

var group: Group
var root: TreeItem
var button_index_by_id: Dictionary[int, int] = {}


class PickerTarget:
	var index: int
	var button: int
	func _init(index_: int, button_: int):
		index = index_
		button = button_


class DigitColorPickerTarget:
	pass


func _ready() -> void:
	picker.connect("completed", _on_picker_completed)
	buttons_box1.visible = editable
	buttons_box2.visible = editable


func load_permutation_stack(permutation_stack: Array[Permutation]):
	var tmp_group := Group.new()
	tmp_group.permutations.append_array(permutation_stack)
	load_group(tmp_group)


func load_group(group_: Group):
	self.group = group_
	permutations.clear()
	button_index_by_id.clear()
	root = permutations.create_item(null)
	assert(root != null)
	for permutation in group.permutations:
		load_permutation(permutation)
	permutations.deselect_all()
	update_button_availability()
	call_deferred("select_items")
	
	
func select_items():
	if root == null:
		return
		
	for item in root.get_children():
		var index := item.get_metadata(0) as int
		if index < 0 or index >= len(group.permutations):
			continue
		var permutation := group.permutations[index]
		if permutation.selected:
			item.select(0)


func deselect_all_items():
	for item in root.get_children():
		var index := item.get_metadata(0) as int
		if index < 0 or index >= len(group.permutations):
			continue
		var permutation := group.permutations[index]
		permutation.selected = false
		if item.is_selected(0):
			item.deselect(0)


func unload():
	permutations.clear()
	group = null
	root = null
	button_index_by_id.clear()


func load_permutation(p: Permutation):
	var index = root.get_child_count()
	var item := permutations.create_item(root)
	assert(item != null)
	
	item.set_metadata(0, index)
	item.set_text(0, str(1 + index))
	
	var disabled = not group.enabled
	add_marker_button(item, 1, "First marker to swap", p.marker1, disabled)
	add_swap_arrow(item)
	add_marker_button(item, 2, "Second marker to swap", p.marker2, disabled)
	add_separator(item)
	add_color_button(item, 3, "First color to swap", p.color1, disabled)
	add_swap_arrow(item)
	add_color_button(item, 4, "Second color to swap", p.color2, disabled)
	add_separator(item)
	add_orientation(item, 5, "Orientation", p.orientation, disabled)


func count_selected_items() -> int:
	var count := 0
	for item in root.get_children():
		if item.is_selected(0):
			count += 1
	return count


func update_button_availability():
	var selected_count := count_selected_items()
	del_permutation.disabled = selected_count == 0
	var no_permutations := group.permutations.is_empty()
	del_all_permutations.disabled = no_permutations
	rotate_colors_button.disabled = no_permutations
	rotate_digits_button.disabled = no_permutations


func add_swap_arrow(item: TreeItem):
	item.add_button(0, swap_arrow_icon, 6, false)


func add_separator(item: TreeItem):
	item.add_button(0, empty_icon, 6, false)


func add_color_button(item: TreeItem, id: int, tooltip: String, color: int, disabled: bool = false):
	button_index_by_id[id] = item.get_button_count(0)
	item.add_button(0, GraphicsProvider.render_cell(32, color, 0xff).texture, id, disabled, tooltip)


func add_marker_button(item: TreeItem, id: int, tooltip: String, marker: int, disabled: bool = false):
	button_index_by_id[id] = item.get_button_count(0)
	item.add_button(0, GraphicsProvider.render_cell(32, 0xb, marker).texture, id, disabled, tooltip)


func add_orientation(item: TreeItem, id: int, tooltip: String, orientation: int, disabled: bool = false):
	button_index_by_id[id] = item.get_button_count(0)
	item.add_button(0, IconProvider.get_rule_option_icon(IconProvider.ICON_ORIENTATION + (orientation & 7), orientation != 0, not disabled), id, disabled, tooltip)


func _on_permutations_button_clicked(item: TreeItem, _column: int, id: int, mouse_button_index: int) -> void:
	if not editable:
		return
		
	@warning_ignore("integer_division")
	var index = item.get_metadata(0) as int
	var permutation = group.permutations[index]
	match id:
		1, 2:
			if mouse_button_index == 1:
				picker.prepare_picking_marker(PickerTarget.new(index, id))
				open_picker(item, id)
			else:
				if id == 3:
					permutation.marker1 = 0xff
				else:
					permutation.marker2 = 0xff
				changed.emit()
		3, 4:
			if mouse_button_index == 1:
				picker.prepare_picking_color(PickerTarget.new(index, id))
				open_picker(item, id)
			else:
				if id == 1:
					permutation.color1 = 0xf
				else:
					permutation.color2 = 0xf
				changed.emit()
		5:
			if mouse_button_index == 1:
				var delta := 4 if Input.is_key_pressed(KEY_CTRL) else 1
				permutation.orientation = (permutation.orientation + delta) & 7
			else:
				permutation.orientation = 0
			changed.emit()
		6:
			if item.is_selected(0):
				permutation.selected = false
				item.deselect(0)
			else:
				permutation.selected = true
				item.select(0)


func open_picker(item: TreeItem, id: int):
	var button_index := button_index_by_id[id]
	var button_rect := permutations.get_item_area_rect(item, 0, button_index)
	picker.open_popup(self, button_rect.position + button_rect.size)


func _on_picker_completed(target: Variant, selected_color: int, selected_marker: int) -> void:
	if not editable:
		return
		
	if not group:
		return
		
	if target is DigitColorPickerTarget:
		add_digit_permutations(selected_color)
		return
		
	var index: int
	var button: int
	if target is PickerTarget:
		index = target.index
		button = target.button
	else:
		return
		
	var permutation = group.permutations[index]
	match button:
		1:
			permutation.marker1 = selected_marker
		2:
			permutation.marker2 = selected_marker
		3:
			permutation.color1 = selected_color
		4:
			permutation.color2 = selected_color
			
	changed.emit()


func _on_permutations_multi_selected(item: TreeItem, _column: int, selected: bool) -> void:
	if root == null:
		return
		
	if not editable:
		return
		
	var index := item.get_metadata(0) as int
	var p := group.permutations[index]
	p.selected = selected
	
	var has_selection: bool
	for permutation in group.permutations:
		if permutation.selected:
			has_selection = true
			break
	del_permutation.disabled = not has_selection


func _on_add_permutation_pressed() -> void:
	if not editable:
		return
		
	var permutation = Permutation.new()
	group.permutations.append(permutation)
	changed.emit()


func _on_del_permutation_pressed() -> void:
	if not editable:
		return
		
	var count := len(group.permutations)
	if count == 0:
		return
	
	var first_deleted: int = -1
	for i in range(count):
		var index := count - 1 - i
		if group.permutations[index].selected:
			group.permutations.remove_at(index)
			first_deleted = index
	
	var select_index = min(len(group.permutations) - 1, first_deleted)
	if select_index >= 0:
		group.permutations[select_index].selected = true
	
	changed.emit()


func _on_del_all_permutations_pressed() -> void:
	if not editable:
		return
		
	group.permutations.clear()
	changed.emit()


func _on_add_direction_permutations_pressed() -> void:
	for o in range(4):
		var permutation = Permutation.new()
		permutation.orientation = o
		group.permutations.append(permutation)
	changed.emit()


func _on_add_color_permutations_pressed() -> void:
	for c in range(10):
		var permutation = Permutation.new()
		permutation.color1 = 1
		permutation.color2 = (1 + c) % 10
		group.permutations.append(permutation)
	changed.emit()


func _on_add_digit_permutations_pressed() -> void:
	picker.prepare_picking_color(DigitColorPickerTarget.new(), [0, 1, 2, 3, 4, 5, 6, 7, 8, 9])
	picker.open_popup(add_digit_permutations_button)
	
	
func add_digit_permutations(color: int):
	var m = GraphicsProvider.ATLAS_MARKER_COUNT * color
	for d in range(10):
		var permutation = Permutation.new()
		permutation.marker1 = m
		permutation.marker2 = m + d
		group.permutations.append(permutation)
	changed.emit()


func _on_rotate_colors_pressed() -> void:
	var all := count_selected_items() == 0
	for item in root.get_children():
		if all or item.is_selected(0):
			var permutation := group.permutations[item.get_metadata(0) as int]
			permutation.rotate_colors()
	changed.emit()


func _on_rotate_digits_pressed() -> void:
	var all := count_selected_items() == 0
	for item in root.get_children():
		if all or item.is_selected(0):
			var permutation := group.permutations[item.get_metadata(0) as int]
			permutation.rotate_digits()
	changed.emit()


func _on_permutations_unhandled_key_input(event: InputEvent) -> void:
	if not permutations.has_focus():
		return
		
	if event is InputEventKey and event.is_pressed():
		on_permutations_tree_keypress(event)


func on_permutations_tree_keypress(event: InputEventKey) -> void:
	match event.keycode:
		KEY_DELETE:
			_on_del_permutation_pressed()


func _on_permutations_empty_clicked(_click_position: Vector2, _mouse_button_index: int) -> void:
	deselect_all_items()


#func _get_drag_data(at_position: Vector2) -> Variant:
	#return null


#func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	#return false


#func _drop_data(at_position: Vector2, data: Variant) -> void:
	#pass
