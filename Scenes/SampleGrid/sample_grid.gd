extends GridContainer
class_name SampleGrid

@export_range(1, 64, 1) var zoom: int = 8

@onready var label_input := $LabelOriginal
@onready var label_before := $LabelBefore
@onready var label_after := $LabelAfter
@onready var label_output := $LabelExpected

var updating_sizes: bool
var max_sample_width: int

@onready var grid_control_scene = preload("res://Scenes/GridControl/GridControl.tscn")


func clear(for_rule: bool = false):
	var children := get_children().slice(4)
	children.reverse()
	for child in children:
		remove_child(child)
	max_sample_width = 1
	columns = 4 if for_rule else 2
	label_before.visible = for_rule
	label_after.visible = for_rule


func load_samples(samples: Array[Sample]) -> void:
	clear(false)
	for sample in samples:
		add_grid(sample.input)
		add_grid(sample.output)


func load_evaluations(evaluations: Array[SampleEvaluator], pnid: int, iteration: int) -> void:
	clear(true)
	for sample_evaluation in evaluations:
		var sample := sample_evaluation.sample
		var eval_count := sample_evaluation.get_evaluation_count(pnid)
		var eval := sample_evaluation.get_evaluation(pnid, min(iteration, eval_count - 1))
		add_grid(sample.input)
		add_grid(eval.input)
		add_grid(eval.output)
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
	
	var padding_and_scrollbar := columns * 24
	var cell_count := columns * max_sample_width
	
	var available := width - padding_and_scrollbar
	
	@warning_ignore("integer_division")
	zoom = min(24, max(6, available / cell_count))
	set_zoom_on_grids()
	
	updating_sizes = false


func set_zoom_on_grids() -> void:
	for child in get_children():
		if child is GridControl:
			child.zoom = zoom
