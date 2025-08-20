extends GridContainer
class_name SampleGrid

@export var shows_rule_input_output: bool
@export_range(1, 64, 1) var min_zoom: int = 2
@export_range(1, 64, 1) var max_zoom: int = 24
@export_range(1, 64, 1) var zoom_sample: int = 8
@export_range(1, 64, 1) var zoom_rule: int = 8

@onready var label_input := $LabelOriginal
@onready var label_before := $LabelBefore
@onready var label_after := $LabelAfter
@onready var label_output := $LabelExpected

var updating_sizes: bool
var max_sample_widths: Array[int] = [0, 0]

@onready var grid_control_scene = preload("res://Scenes/GridControl/GridControl.tscn")


func clear(for_rule: bool = false):
	var children := get_children().slice(4)
	children.reverse()
	for child in children:
		remove_child(child)
	max_sample_widths = [0, 0]
	columns = 4 if for_rule else 2
	label_before.visible = for_rule
	label_after.visible = for_rule


func load_samples(samples: Array[Sample]) -> void:
	clear(false)
	for sample in samples:
		add_grid(sample.input, false)
		add_grid(sample.output, false)


func load_evaluations(evaluations: Array[SampleEvaluator], pnid: int, iteration: int) -> void:
	clear(true)
	for sample_evaluation in evaluations:
		var sample := sample_evaluation.sample
		var eval_count := sample_evaluation.get_evaluation_count(pnid)
		var eval := sample_evaluation.get_evaluation(pnid, min(iteration, eval_count - 1))
		add_grid(sample.input, false)
		add_grid(eval.input, true)
		add_grid(eval.output, true)
		add_grid(sample.output, false)


func add_grid(grid: Grid, is_rule: bool) -> void:
	var grid_control: GridControl = grid_control_scene.instantiate()
	grid_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(grid_control)
	grid_control.zoom = 0
	grid_control.load_grid(grid)
	var i = int(is_rule)
	max_sample_widths[i] = max(max_sample_widths[i], grid.size.x)


func update_sizes(available_width: int) -> void:
	if updating_sizes:
		return
		
	var cs := max_sample_widths[0]
	var cr := max_sample_widths[1]
	if cs + cr == 0:
		return
	
	var grid_horizontal_spacing := 24  # NOTE: Must match the horizontal spacing of the grid
	var active_columns := 4 if shows_rule_input_output else 2
	available_width -= (active_columns - 1) * grid_horizontal_spacing
	
	var units := 2 * (cs * zoom_sample + cr * zoom_rule)
	var unit := available_width / float(units)
	var zs = int(max(min_zoom, min(max_zoom, unit * zoom_sample)))
	var zr = int(max(min_zoom, min(max_zoom, unit * zoom_rule)))
	var zoom_sizes: Array[int] = [zs, zr, zr, zs]

	updating_sizes = true
	set_zoom_on_grids(zoom_sizes)
	updating_sizes = false


func set_zoom_on_grids(zooms: Array[int]) -> void:
	var children := get_children()
	var i := 0
	for child in children.slice(4):
		child.zoom = zooms[i % 4]
		i += 1
