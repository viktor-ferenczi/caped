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

const PICKER_GRID_COLUMNS = COLUMNS + MAX_COLUMN_SPACING


@onready var grid_control := $MarginContainer/GridControl


func _on_close_requested() -> void:
	cancel()
	
	
func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		cancel()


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


func prepare_colors(limit_to_grid: Grid = null) -> void:
	grid_control.grid = Grid.create(Vector2i(14, 1))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for i in range(10):
		if limit_to_grid == null or limit_to_grid.contains_color(i):
			var p := Vector2i(i, 0)
			grid_control.grid.set_color(p, i)
		
	grid_control.grid.set_color(Vector2i(11, 0), 0xe)
	grid_control.grid.set_color(Vector2i(13, 0), 0xf)
	
	grid_control.refresh()


func prepare_markers() -> void:
	grid_control.grid = Grid.create(Vector2i(PICKER_GRID_COLUMNS, 12))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for i in range(GridGraphicsProvider.MARKER_COUNT):
		@warning_ignore("integer_division")
		var x := i % COLUMNS
		@warning_ignore("integer_division")
		var p := Vector2i(x + MARKER_COLUMN_SPACING[x], i / COLUMNS)
		grid_control.grid.set_color(p, 0xb)
		grid_control.grid.set_marker(p, 1 + i)
	
	grid_control.grid.set_color(Vector2i(PICKER_GRID_COLUMNS - 3, 11), 0xb)
	grid_control.grid.set_marker(Vector2i(PICKER_GRID_COLUMNS - 3, 11), 0)
	grid_control.grid.set_color(Vector2i(PICKER_GRID_COLUMNS - 1, 11), 0xb)
	grid_control.grid.set_marker(Vector2i(PICKER_GRID_COLUMNS - 1, 11), 0xff)
	
	grid_control.refresh()


func prepare_nb_cell(limit_to_grid: Grid = null) -> void:
	grid_control.grid = Grid.create(Vector2i(PICKER_GRID_COLUMNS, 14))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for i in range(10):
		if limit_to_grid == null or limit_to_grid.contains_color(i):
			var p := Vector2i(i, 0)
			grid_control.grid.set_color(p, i)
		
	grid_control.grid.set_color(Vector2i(11, 0), 0xe)
	grid_control.grid.set_color(Vector2i(13, 0), 0xf)

	for i in range(GridGraphicsProvider.MARKER_COUNT):
		@warning_ignore("integer_division")
		var x := i % COLUMNS
		@warning_ignore("integer_division")
		var p := Vector2i(x + MARKER_COLUMN_SPACING[x], 2 + i / COLUMNS)
		grid_control.grid.set_color(p, 0xb)
		grid_control.grid.set_marker(p, 1 + i)
		
	grid_control.grid.set_color(Vector2i(PICKER_GRID_COLUMNS - 3, 13), 0xb)
	grid_control.grid.set_marker(Vector2i(PICKER_GRID_COLUMNS - 3, 13), 0)
	grid_control.grid.set_color(Vector2i(PICKER_GRID_COLUMNS - 1, 13), 0xb)
	grid_control.grid.set_marker(Vector2i(PICKER_GRID_COLUMNS - 1, 13), 0xff)
	
	grid_control.refresh()
