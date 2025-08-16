extends VBoxContainer
class_name RuleEditor

signal changed(rule: Rule)
signal delete(rule: Rule)

@onready var rule_nb := $Nb/Center/Nb as GridControl
@onready var rule_size := $Nb/Size/Slider
@onready var rule_nb_label := $Nb/Size/Label
@onready var flag_enable := $Options/Enable
@onready var flag_repeat := $Options/Repeat
@onready var flag_pad := $Options/Pad
@onready var flag_crop := $Options/Crop
@onready var flag_wrap := $Options/Wrap
@onready var flag_single := $Options/Single
@onready var flag_invert := $Options/Invert
@onready var output_cell := $Options/Output as GridControl
@onready var picker := $Picker

@onready var flags := [flag_repeat, flag_pad, flag_crop, flag_wrap, flag_single, flag_invert]

var rule: Rule
var copied_color: int = -1
var copied_marker: int = -1


class PickerTarget:
	pass

class PickerTargetOutputCell extends PickerTarget:
	pass
	
class PickerTargetNeghborhoodCell extends PickerTarget:
	var picked_cell_position: Vector2i
	func _init(picked_cell_position_: Vector2i) -> void:
		picked_cell_position = picked_cell_position_


func load_rule(_rule: Rule):	
	self.rule = _rule
	visible = true
	reload_flags()
	reload_output()
	reload_nb()


func unload() -> void:
	visible = false
	rule = null


func reload_flags():
	flag_enable.set_pressed_no_signal(rule.enable)
	flag_repeat.set_pressed_no_signal(rule.repeat)
	flag_pad.set_pressed_no_signal(rule.pad)
	flag_crop.set_pressed_no_signal(rule.crop)
	flag_wrap.set_pressed_no_signal(rule.wrap_)
	flag_single.set_pressed_no_signal(rule.single)
	flag_invert.set_pressed_no_signal(rule.invert)
	
	for flag in flags:
		flag.disabled = not rule.enable
		
	if rule.crop:
		flag_pad.disabled = true
	if rule.pad:
		flag_crop.disabled = true


func reload_output():	
	var out_color_grid := Grid.create(Vector2i(1, 1))
	out_color_grid.fill(rule.output_color, rule.output_marker, 0)
	output_cell.load_grid(out_color_grid)
	

func reload_nb():
	var s := rule.neighborhood.size.x
	rule_size.value = s
	rule_nb_label.text = "%dx%d" % [s, s]
	@warning_ignore("integer_division")
	rule_nb.zoom = min(32, size.x / s)
	rule_nb.load_grid(rule.neighborhood)


func refresh_notify():
	reload_flags()
	output_cell.refresh()
	rule_nb.refresh()
	changed.emit(rule)


func clear_picked_cell_flag(target: PickerTarget):
	if target is PickerTargetNeghborhoodCell:
		rule_nb.grid.clear_flag(target.picked_cell_position, Grid.Flags.Match)
		rule_nb.refresh()


func _ready():
	visible = false


func _on_rule_size_value_changed(value: float) -> void:
	var s := int(value)
	var sz := Vector2i(s, s)
	if rule != null and rule.neighborhood.size == sz:
		return
		
	rule.neighborhood.resize(sz)
	load_rule(rule)
	changed.emit(rule)


@warning_ignore("unused_parameter")
func _on_output_cell_left_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	picker.prepare_picking_cell(PickerTargetOutputCell.new())
	picker.open_popup(output_cell)


@warning_ignore("unused_parameter")
func _on_output_cell_right_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	if rule.output_marker == 0xff or Input.is_key_pressed(KEY_CTRL):
		rule.output_color = 0xf
	else:
		rule.output_marker = 0xff
	reload_output()
	refresh_notify()


@warning_ignore("unused_parameter")
func _on_nb_cell_left_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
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
		picker.prepare_picking_cell(PickerTargetNeghborhoodCell.new(cell_position))
		picker.open_popup(rule_nb, Vector2((cell_position + Vector2i(1, 1)) * rule_nb.zoom))


@warning_ignore("unused_parameter")
func _on_nb_cell_right_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	var marker = rule_nb.grid.get_marker(cell_position)
	if marker == 0xff or Input.is_key_pressed(KEY_CTRL):
		rule_nb.grid.set_color(cell_position, 0xf)
	else:
		rule_nb.grid.set_marker(cell_position, 0xff)
	refresh_notify()


func _on_picker_completed(target_: Variant, selected_color: int, selected_marker: int) -> void:
	var target = target_ as PickerTarget
	
	if target is PickerTargetOutputCell:
		if selected_color == 0xb:
			rule.output_marker = selected_marker
		else:
			rule.output_color = selected_color
		reload_output()
		
	if target is PickerTargetNeghborhoodCell:
		copied_color = -1
		copied_marker = -1
		if selected_color == 0xb:
			rule.neighborhood.set_marker(target.picked_cell_position, selected_marker)
			copied_marker = selected_marker
		else:
			rule.neighborhood.set_color(target.picked_cell_position, selected_color)
			copied_color = selected_color
		reload_output()
		clear_picked_cell_flag(target)
		
	refresh_notify()


func _on_picker_canceled(target: PickerTarget) -> void:
	clear_picked_cell_flag(target)
	
	
func _on_enable_toggled(toggled_on: bool) -> void:
	rule.enable = toggled_on
	refresh_notify()


func _on_repeat_toggled(toggled_on: bool) -> void:
	rule.repeat = toggled_on
	refresh_notify()


func _on_pad_toggled(toggled_on: bool) -> void:
	rule.pad = toggled_on
	refresh_notify()


func _on_crop_toggled(toggled_on: bool) -> void:
	rule.crop = toggled_on
	refresh_notify()


func _on_wrap_toggled(toggled_on: bool) -> void:
	rule.wrap_ = toggled_on
	refresh_notify()


func _on_single_toggled(toggled_on: bool) -> void:
	rule.single = toggled_on
	refresh_notify()


func _on_invert_toggled(toggled_on: bool) -> void:
	rule.invert = toggled_on
	refresh_notify()


func _on_delete_pressed() -> void:
	delete.emit(rule)
