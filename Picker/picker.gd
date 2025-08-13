extends Window
class_name Picker


signal completed(selected_color: int, selected_marker: int)
signal canceled()


@onready var grid_control: GridControl = $MarginContainer/GridControl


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
	
	var selected_color = grid.get_color(cell_position)
	var selected_marker = grid.get_marker(cell_position)
	if selected_color == 0xc:
		return
	
	completed.emit(selected_color, selected_marker)
	hide()


func prepare_colors(limit_to_grid: Grid = null) -> void:
	grid_control.grid = Grid.create(Vector2i(14, 1))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for i in range(10):
		if limit_to_grid == null or limit_to_grid.contains_color(i):
			var p = Vector2i(i, 0)
			grid_control.grid.set_color(p, i)
		
	grid_control.grid.set_color(Vector2i(11, 0), 0xe)
	grid_control.grid.set_color(Vector2i(13, 0), 0xf)
	
	grid_control.refresh()


func prepare_markers() -> void:
	grid_control.grid = Grid.create(Vector2i(16, 16))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for i in range(216):
		@warning_ignore("integer_division")
		var p = Vector2i(i % 16, i / 16)
		grid_control.grid.set_color(p, 0xb)
		grid_control.grid.set_marker(p, 1 + i)
	
	grid_control.grid.set_color(Vector2i(13, 15), 0xb)
	grid_control.grid.set_marker(Vector2i(13, 15), 0)
	grid_control.grid.set_color(Vector2i(15, 15), 0xb)
	grid_control.grid.set_marker(Vector2i(15, 15), 0xff)
	
	grid_control.refresh()


func prepare_nb_cell(limit_to_grid: Grid = null) -> void:
	grid_control.grid = Grid.create(Vector2i(16, 18))
	grid_control.grid.fill(0xc, 0xff, 0)
	
	for i in range(10):
		if limit_to_grid == null or limit_to_grid.contains_color(i):
			var p = Vector2i(i, 0)
			grid_control.grid.set_color(p, i)
		
	grid_control.grid.set_color(Vector2i(11, 0), 0xe)
	grid_control.grid.set_color(Vector2i(13, 0), 0xf)

	for i in range(216):
		@warning_ignore("integer_division")
		var p = Vector2i(i % 16, 2 + i / 16)
		grid_control.grid.set_color(p, 0xb)
		grid_control.grid.set_marker(p, 1 + i)
		
	grid_control.grid.set_color(Vector2i(13, 17), 0xb)
	grid_control.grid.set_marker(Vector2i(13, 17), 0)
	grid_control.grid.set_color(Vector2i(15, 17), 0xb)
	grid_control.grid.set_marker(Vector2i(15, 17), 0xff)
	
	grid_control.refresh()
