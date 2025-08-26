extends Window
class_name Picker

signal completed(target: Variant, selected_color: int, selected_marker: int)
signal canceled(target: Variant)

const INVALID_POSITION = Vector2i(-1, -1)

# Keep in sync with COLUMNS in draw_grid_cells.py
const COLUMNS: int = 25

const MARKER_SHAPE_COLUMN_SPACING: Array[int] = [
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 
	0, 0, 0, 0, 0, 0, 0, 0,
	2, 2, 2, 2, 2, 2, 2
]

const MARKER_COLUMN_SPACING: Array[int] = [
	0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 
	1, 1, 1, 1,
	2, 2, 2, 2,
	3, 3, 3, 3, 3, 3, 3
]
const MAX_COLUMN_SPACING = 3

const ATLAS_MARKER_COUNT = GraphicsProvider.ATLAS_MARKER_COUNT
const PICKER_GRID_COLUMNS = ATLAS_MARKER_COUNT + MAX_COLUMN_SPACING

var target: Variant = null

@onready var grid_control := $Margin/Center/GridControl


func open_popup(control: Control, offset: Vector2 = Vector2.INF):
	if offset == Vector2.INF:
		offset = control.size
	popup(Rect2i(control.global_position + offset + Vector2(0, -size.y), size))

	
func prepare_picking_color(target_: Variant, available: Array[int] = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 0xe, 0xf]) -> void:
	self.target = target_
	
	grid_control.grid = Grid.new(Vector2i(14, 1))
	grid_control.grid.fill(0xc, 0xff)
	
	for color in range(10):
		if color in available:
			var p := Vector2i(color, 0)
			grid_control.grid.set_color(p, color)
		
	if 0xe in available:
		grid_control.grid.set_color(Vector2i(11, 0), 0xe)
		
	if 0xf in available:
		grid_control.grid.set_color(Vector2i(13, 0), 0xf)
	
	grid_control.refresh()
	reset_size()


func prepare_picking_marker_shape(target_: Variant) -> void:
	self.target = target_
	
	grid_control.grid = Grid.new(Vector2i(10, 3))
	grid_control.grid.fill(0xc, 0xff)
	
	for marker_shape in range(ATLAS_MARKER_COUNT):
		var i := marker_shape + MARKER_SHAPE_COLUMN_SPACING[marker_shape]
		@warning_ignore("integer_division")
		var p := Vector2i(i % 10, i / 10)
		grid_control.grid.set_color(p, 0xb)
		grid_control.grid.set_marker(p, ATLAS_MARKER_COUNT * 5 + marker_shape)
	
	grid_control.grid.set_color(Vector2i(9, 2), 0xb)
	grid_control.grid.set_marker(Vector2i(9, 2), 0xff)
	
	grid_control.refresh()
	reset_size()


func prepare_picking_marker(target_: Variant) -> void:
	self.target = target_
	
	var columns := PICKER_GRID_COLUMNS
	grid_control.grid = Grid.new(Vector2i(columns, 12))
	grid_control.grid.fill(0xc, 0xff)
	
	for color in range(10):
		for marker_shape in range(ATLAS_MARKER_COUNT):
			var p := Vector2i(marker_shape + MARKER_COLUMN_SPACING[marker_shape], color)
			grid_control.grid.set_color(p, 0xb)
			grid_control.grid.set_marker(p, ATLAS_MARKER_COUNT * color + marker_shape)
	
	grid_control.grid.set_color(Vector2i(columns - 3, 11), 0xf)
	grid_control.grid.set_marker(Vector2i(columns - 3, 11), 0xfd)

	grid_control.grid.set_color(Vector2i(columns - 1, 11), 0xb)
	grid_control.grid.set_marker(Vector2i(columns - 1, 11), 0xff)
	
	grid_control.refresh()
	reset_size()


func prepare_picking_cell(target_: Variant, output_cell: bool, limit_to_grid: Grid = null) -> void:
	self.target = target_
	
	var columns := PICKER_GRID_COLUMNS
	grid_control.grid = Grid.new(Vector2i(columns, 12))
	grid_control.grid.fill(0xc, 0xff)
	
	for color in range(10):
		if limit_to_grid == null or limit_to_grid.contains_color(color):
			var p := Vector2i(color, 11)
			grid_control.grid.set_color(p, color)
		
		for marker_shape in range(ATLAS_MARKER_COUNT):
			var p := Vector2i(marker_shape + MARKER_COLUMN_SPACING[marker_shape], color)
			grid_control.grid.set_color(p, 0xb)
			grid_control.grid.set_marker(p, ATLAS_MARKER_COUNT * color + marker_shape)
	
	grid_control.grid.set_color(Vector2i(11, 11), 0xe)
	grid_control.grid.set_color(Vector2i(13, 11), 0xf)

	grid_control.grid.set_color(Vector2i(columns - 3, 11), 0xb)
	grid_control.grid.set_marker(Vector2i(columns - 3, 11), 0xfd if output_cell else 0xfe)

	grid_control.grid.set_color(Vector2i(columns - 1, 11), 0xb)
	grid_control.grid.set_marker(Vector2i(columns - 1, 11), 0xff)
	
	grid_control.refresh()
	reset_size()


@warning_ignore("unused_parameter")
func _on_grid_control_cell_clicked(grid: Grid, cell_position: Vector2i, button_index: int) -> void:
	var selected_color := grid.get_color(cell_position)
	var selected_marker := grid.get_marker(cell_position)
	
	if selected_color == 0xc:
		return
	
	completed.emit(target, selected_color, selected_marker)
	target = null
	hide()


func _on_popup_hide() -> void:
	if target != null:
		canceled.emit(target)
		target = null


func _unhandled_input(event):
	if event.is_action_pressed("ui_cancel"):
		hide()
