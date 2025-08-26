extends GridContainer
class_name SampleGrid

signal cell_clicked(grid: Grid, cell_position: Vector2i, mouse_button: int)

@export var shows_rule_input_output: bool
@export_range(1, 64, 1) var min_zoom: int = 2
@export_range(1, 64, 1) var max_zoom: int = 24

@onready var label_input := $LabelOriginal
@onready var label_before := $LabelBefore
@onready var label_after := $LabelAfter
@onready var label_output := $LabelExpected

@onready var grid_control_scene = preload("res://Scenes/Grid/GridControl.tscn")

const grid_horizontal_spacing := 24

var updating_sizes: bool
var max_sample_widths: Array[int] = [0, 0]
var dummy_grid := Grid.new(Vector2i.ONE)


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


func load_sample_eval(sample_evaluation: SampleEvaluator, pnid: int, iteration: int) -> void:
	clear(true)
	var sample := sample_evaluation.sample
	add_grid(sample.input, false)
	var eval_count := sample_evaluation.get_evaluation_count(pnid)
	if eval_count > 0:
		var eval := sample_evaluation.get_evaluation(pnid, min(iteration, eval_count - 1))
		add_grid(eval.input, true)
		add_grid(eval.output, true)
	else:
		add_grid(dummy_grid, true)
		add_grid(dummy_grid, true)
	add_grid(sample.output, false)


func load_node_eval(sample: Sample, eval: Evaluation) -> void:
	clear(true)
	add_grid(sample.input, false)
	add_grid(eval.input, true)
	add_grid(eval.output, true)
	add_grid(sample.output, false)


func add_grid(grid: Grid, is_rule: bool) -> void:
	var grid_control: GridControl = grid_control_scene.instantiate()
	grid_control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid_control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid_control.connect("cell_clicked", on_grid_control_cell_clicked)
	add_child(grid_control)
	grid_control.zoom = 0
	grid_control.load_grid(grid)
	var i = int(is_rule)
	max_sample_widths[i] = max(max_sample_widths[i], grid.size.x)


func on_grid_control_cell_clicked(grid: Grid, cell_position: Vector2i, button_index: int) -> void:
	cell_clicked.emit(grid, cell_position, button_index)


func update_sizes(available_width: float) -> void:
	if updating_sizes:
		return
		
	var sc := max_sample_widths[0] * 2
	var rc := max_sample_widths[1] * 2
	if sc + rc == 0 or available_width < (sc + rc) * min_zoom:
		return
	
	var sz: int
	var rz: int
	var zoom_sizes: Array[int]
	if shows_rule_input_output:
		available_width -= 3 * grid_horizontal_spacing
		rz = max(min_zoom, min(max_zoom, int((available_width - sc * min_zoom) / rc)))
		sz = max(min_zoom, min(max_zoom, int((available_width - rz * rc) / sc)))
		zoom_sizes = [sz, rz, rz, sz]
	else:
		available_width -= grid_horizontal_spacing
		sz = max(min_zoom, min(max_zoom, int(available_width / sc)))
		zoom_sizes = [sz, sz, sz, sz]

	updating_sizes = true
	set_zoom_on_grids(zoom_sizes)
	updating_sizes = false


func set_zoom_on_grids(zooms: Array[int]) -> void:
	var children := get_children()
	var i := 0
	for child in children.slice(4):
		child.zoom = zooms[i % 4]
		i += 1
