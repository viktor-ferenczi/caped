extends GridContainer
class_name SampleGrid

@export var shows_rule_input_output: bool
@export_range(1, 64, 1) var min_zoom: int = 6
@export_range(1, 64, 1) var max_zoom: int = 24
@export_range(1, 64, 1) var zoom_sample: int = 16
@export_range(1, 64, 1) var zoom_rule: int = 16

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
	grid_control.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(grid_control)
	grid_control.load_grid(grid)
	var i = int(is_rule)
	max_sample_widths[i] = max(max_sample_widths[i], grid.size.x)


func update_sizes(available_width: int) -> void:
	if updating_sizes or available_width < 256 + columns * 24:
		return
		
	updating_sizes = true

	var padding_and_scrollbar := columns * 24

	var width := padding_and_scrollbar
	width += max_sample_widths[0] * 2 * zoom_sample
	width += max_sample_widths[1] * 2 * zoom_rule
	
	var ratio = float(width) / available_width
	var zr = int(max(min_zoom, min(max_zoom, zoom_rule / ratio)))
	var zs = int(max(min_zoom, min(max_zoom, zoom_sample / ratio)))
	
	set_zoom_on_grids([zs, zr, zr, zs])
	
	updating_sizes = false


func set_zoom_on_grids(zooms: Array[int]) -> void:
	var children := get_children()
	var i := 0
	for child in children.slice(4):
		child.zoom = zooms[i % 4]
		i += 1
