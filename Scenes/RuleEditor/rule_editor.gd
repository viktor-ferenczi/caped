extends VBoxContainer
class_name RuleEditor

const INVALID_POSITION = Vector2i(-1, -1)
const ZERO_POSITION = Vector2i(0, 0)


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
@onready var out_color := $Options/OutColor as GridControl
@onready var out_marker := $Options/OutMarker as GridControl
@onready var picker := $Picker as PopupPanel

@onready var flags := [flag_repeat, flag_pad, flag_crop, flag_wrap, flag_single, flag_invert]

var rule: Rule


enum PickerMode {
	None,
	OutColor,
	OutMarker,
	NbCell,
}

var picker_mode: PickerMode = PickerMode.None
var picked_cell_position: Vector2i = INVALID_POSITION
var copied_color: int = 0xf
var copied_marker: int = 0xff


func load_rule(_rule: Rule):	
	self.rule = _rule
	cancel_picking()
	visible = true
	reload_flags()
	reload_out_color()
	reload_out_marker()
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

func reload_out_color():	
	var out_color_grid := Grid.create(Vector2i(1, 1))
	out_color_grid.fill(rule.output_color, 0xff, 0)
	out_color.load_grid(out_color_grid)


func reload_out_marker():
	var out_marker_grid := Grid.create(Vector2i(1, 1))
	out_marker_grid.fill(0xf, rule.output_marker, 0)
	out_marker.load_grid(out_marker_grid)
	

func reload_nb():
	var s := rule.neighborhood.size.x
	rule_size.value = s
	rule_nb_label.text = "%dx%d" % [s, s]
	@warning_ignore("integer_division")
	rule_nb.zoom = min(32, size.x / s)
	rule_nb.load_grid(rule.neighborhood)


func open_popup(control: Control, offset: Vector2i = INVALID_POSITION):
	if offset == INVALID_POSITION:
		offset = control.size
	picker.popup(Rect2i(control.global_position + Vector2(offset) + Vector2(0, -picker.size.y), picker.size))


func cancel_picking():
	if picker_mode == PickerMode.NbCell:
		rule_nb.grid.clear_flag(picked_cell_position, Grid.Flags.Match)
		rule_nb.refresh()

	picker_mode = PickerMode.None
	picked_cell_position = INVALID_POSITION


func refresh_notify():
	reload_flags()
	out_color.refresh()
	out_marker.refresh()
	rule_nb.refresh()
	changed.emit(rule)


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
func _on_out_color_cell_left_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	picker_mode = PickerMode.OutColor
	picker.prepare_picking_output_color()
	open_popup(out_color)


@warning_ignore("unused_parameter")
func _on_out_color_cell_right_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	copied_color = rule.neighborhood.get_color(cell_position)
	copied_marker = 0xff
	rule.output_color = 0xf
	reload_out_color()
	refresh_notify()


@warning_ignore("unused_parameter")
func _on_out_marker_cell_left_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	picker_mode = PickerMode.OutMarker
	picker.prepare_picking_output_marker()
	open_popup(out_marker)


@warning_ignore("unused_parameter")
func _on_out_marker_cell_right_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	copied_color = 0xf
	copied_marker = rule.neighborhood.get_marker(cell_position)
	rule.output_marker = 0xff
	reload_out_marker()
	refresh_notify()


@warning_ignore("unused_parameter")
func _on_nb_cell_left_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	var nb := rule_nb.grid
	if Input.is_key_pressed(KEY_CTRL):
		copied_color = nb.get_color(cell_position)
		copied_marker = nb.get_marker(cell_position)
	elif Input.is_key_pressed(KEY_SHIFT):
		var modified := false
		if copied_color != 0xf:
			if nb.set_color(cell_position, copied_color):
				modified = true
		if copied_marker != 0xff:
			if nb.set_marker(cell_position, copied_marker):
				modified = true
		if modified:
			refresh_notify()
	else:
		picked_cell_position = cell_position
		picker_mode = PickerMode.NbCell
		picker.prepare_picking_neighborhood_cell_condition()
		rule_nb.grid.set_flag(cell_position, Grid.Flags.Match)
		rule_nb.refresh()
		open_popup(rule_nb, Vector2((cell_position + Vector2i(1, 1)) * rule_nb.zoom))


@warning_ignore("unused_parameter")
func _on_nb_cell_right_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	var has_no_color := rule_nb.grid.get_color(cell_position) == 0xf
	if has_no_color or Input.is_key_pressed(KEY_CTRL):
		rule_nb.grid.set_marker(cell_position, 0xff)
	else:
		rule_nb.grid.set_color(cell_position, 0xf)
	refresh_notify()


func _on_picker_completed(selected_color: int, selected_marker: int) -> void:
	match picker_mode:
		PickerMode.OutColor:
			rule.output_color = selected_color
			reload_out_color()
		PickerMode.OutMarker:
			rule.output_marker = selected_marker
			reload_out_marker()
		PickerMode.NbCell:
			copied_color = 0xf
			copied_marker = 0xff
			if selected_color == 0xb:
				rule.neighborhood.set_marker(picked_cell_position, selected_marker)
				copied_marker = selected_marker
			else:
				rule.neighborhood.set_color(picked_cell_position, selected_color)
				copied_color = selected_color
			
	cancel_picking()
	refresh_notify()


func _on_picker_canceled() -> void:
	cancel_picking()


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
