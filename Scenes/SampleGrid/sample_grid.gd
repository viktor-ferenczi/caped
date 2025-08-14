extends GridContainer
class_name SampleGrid

@export_range(1, 64, 1) var zoom: int = 8

@export var show_input: bool = true
@export var show_output: bool = true
@export var show_rule: bool = false

@onready var label_input := $LabelOriginal
@onready var label_before := $LabelBefore
@onready var label_after := $LabelAfter
@onready var label_output := $LabelExpected

var samples: Array[Sample] = []
var pnid: int = 0
var updating_sizes: bool = false
var max_sample_width: int = 0

@onready var grid_control_scene = preload("res://Scenes/GridControl/GridControl.tscn")


func clear():
	samples.clear()
	pnid = 0
	updating_sizes = false
	max_sample_width = 0
	remove_grid_controls()


func remove_grid_controls() -> void:
	var children = get_children().slice(4)
	children.reverse()
	for child in children:
		remove_child(child)


func load_samples(_samples: Array[Sample], _pnid: int = 0) -> void:
	self.samples = _samples
	self.pnid = _pnid
	
	if show_rule:
		assert(pnid != 0)
	else:
		assert(pnid == 0)

	var cc = calculate_column_count()
	if cc < 1:
		return

	remove_grid_controls()
	columns = cc
	
	if show_rule and not has_states():
		hide_labels()
		return

	update_labels()
	add_samples()


func has_states() -> bool:
	for sample in samples:
		if pnid not in sample.states:
			return false
	return true


func hide_labels() -> void:
	label_input.visible = false
	label_before.visible = false
	label_after.visible = false
	label_output.visible = false


func update_labels() -> void:
	label_input.visible = show_input
	label_before.visible = show_rule
	label_after.visible = show_rule
	label_output.visible = show_output


func calculate_column_count() -> int:
	var cc = 0
	if show_input:
		cc += 1
	if show_rule:
		cc += 2
	if show_output:
		cc += 1
	return cc
	

func add_samples() -> void:
	max_sample_width = 1
	for sample in samples:
		if show_input:
			add_grid(sample.input)
		if show_rule:
			var state = sample.states[pnid]
			add_grid(state.input)
			add_grid(state.output)
		if show_output:
			add_grid(sample.output)


func add_grid(grid: Grid) -> void:
	var grid_control: GridControl = grid_control_scene.instantiate()
	grid_control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(grid_control)
	grid_control.load_grid(grid)
	max_sample_width = max(max_sample_width, grid.size.x)


func update_sizes(width: int) -> void:
	if updating_sizes or max_sample_width == 0:
		return
		
	updating_sizes = true
	
	var padding_and_scrollbar = columns * 24
	var cell_count = columns * max_sample_width
	
	var available = width - padding_and_scrollbar
	
	@warning_ignore("integer_division")
	zoom = min(24, max(8, available / cell_count))
	set_zoom_on_grids()
	
	updating_sizes = false


func set_zoom_on_grids() -> void:
	for child in get_children():
		if child is GridControl:
			child.zoom = zoom


func reload_samples() -> void:
	max_sample_width = 1
	var children = get_children().slice(4)
	var grid_index = 0
	for sample in samples:
		if show_input:
			reload_grid(children[grid_index], sample.input)
			grid_index += 1
		if show_rule:
			var state = sample.states[pnid]
			reload_grid(children[grid_index], state.input)
			grid_index += 1
			reload_grid(children[grid_index], state.output)
			grid_index += 1
		if show_output:
			reload_grid(children[grid_index], sample.output)
			grid_index += 1


func reload_grid(grid_control: GridControl, grid: Grid) -> void:
	grid_control.load_grid(grid)
	max_sample_width = max(max_sample_width, grid.size.x)
