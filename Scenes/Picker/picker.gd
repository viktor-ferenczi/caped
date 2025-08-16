extends Window
class_name Picker

signal completed(selected_color: int, selected_marker: int)
signal canceled()

# Keep in sync with COLUMNS in draw_grid_cells.py
const COLUMNS: int = 25

const MARKER_COLUMN_SPACING: Array[int] = [
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 
	1, 1, 1, 1,
	2, 2, 2, 2,
	3, 3, 3, 3, 3, 3, 3
]
const MAX_COLUMN_SPACING = 3

const ATLAS_MARKER_COUNT = GridGraphicsProvider.ATLAS_MARKER_COUNT
const PICKER_GRID_COLUMNS = ATLAS_MARKER_COUNT + MAX_COLUMN_SPACING


@onready var grid_control := $MarginContainer/GridControl


func _on_close_requested() -> void:
	cancel()
	

func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		cancel()


func _on_focus_exited() -> void:
	pass # Replace with function body.


func cancel():
	canceled.emit()
	hide()


@warning_ignore("unused_parameter")
func _on_grid_control_cell_left_clicked(cell_position: Vector2i, mouse_position: Vector2i) -> void:
	var grid: Grid = grid_control.grid
	
	var selected_color := grid.get_color(cell_position)
	var selected_marker := grid.get_marker(cell_position)
	
	if selected_color == 0xc:
		return
	
	completed.emit(selected_color, selected_marker)
	hide()


func prepare_picking_output_color(limit_to_grid: Grid = null) -> void:
	grid_control.grid = Grid.create(Vector2i(1, 14))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for color in range(10):
		if limit_to_grid == null or limit_to_grid.contains_color(color):
			var p := Vector2i(0, color)
			grid_control.grid.set_color(p, color)
		
	grid_control.grid.set_color(Vector2i(0, 11), 0xe)
	grid_control.grid.set_color(Vector2i(0, 13), 0xf)
	
	grid_control.refresh()


func prepare_picking_output_marker() -> void:
	var columns := PICKER_GRID_COLUMNS
	grid_control.grid = Grid.create(Vector2i(columns, 12))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for color in range(10):
		for marker_shape in range(ATLAS_MARKER_COUNT):
			var p :=  Vector2i(marker_shape + MARKER_COLUMN_SPACING[marker_shape], color)
			grid_control.grid.set_color(p, 0xb)
			grid_control.grid.set_marker(p, ATLAS_MARKER_COUNT * color + marker_shape)
	
	grid_control.grid.set_color(Vector2i(columns - 3, 11), 0xf)
	grid_control.grid.set_marker(Vector2i(columns - 3, 11), 0xfd)

	grid_control.grid.set_color(Vector2i(columns - 1, 11), 0xb)
	grid_control.grid.set_marker(Vector2i(columns - 1, 11), 0xff)
	
	grid_control.refresh()


func prepare_picking_neighborhood_cell_condition(limit_to_grid: Grid = null) -> void:
	var columns := 2 + PICKER_GRID_COLUMNS
	grid_control.grid = Grid.create(Vector2i(columns, 14))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for color in range(10):
		if limit_to_grid == null or limit_to_grid.contains_color(color):
			var p := Vector2i(0, color)
			grid_control.grid.set_color(p, color)
		
		for marker_shape in range(ATLAS_MARKER_COUNT):
			var p :=  Vector2i(2 + marker_shape + MARKER_COLUMN_SPACING[marker_shape], color)
			grid_control.grid.set_color(p, 0xb)
			grid_control.grid.set_marker(p, ATLAS_MARKER_COUNT * color + marker_shape)
	
	grid_control.grid.set_color(Vector2i(0, 11), 0xe)
	grid_control.grid.set_color(Vector2i(0, 13), 0xf)

	grid_control.grid.set_color(Vector2i(columns - 3, 11), 0xb)
	grid_control.grid.set_marker(Vector2i(columns - 3, 11), 0xfe)

	grid_control.grid.set_color(Vector2i(columns - 1, 11), 0xb)
	grid_control.grid.set_marker(Vector2i(columns - 1, 11), 0xff)
	
	grid_control.refresh()
