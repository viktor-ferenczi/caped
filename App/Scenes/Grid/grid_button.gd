extends Button
class_name GridButton

@onready var grid_view := $GridView as GridView

@export var showing_rule: bool:
	get:
		return grid_view.showing_rule
	set(value):
		grid_view.showing_rule = value

@export var border_width: int = 4


var grid: Grid:
	get:
		return grid_view.grid
	set(value):
		grid_view.grid = value
		_on_resized()


func _on_resized() -> void:
	var sz := grid.size if grid != null else Vector2i(3, 3)
	var grid_size_in_cells = Vector2(sz.x, sz.y)
	var border = 2 * Vector2(border_width, border_width)
	var cell_size = (size - border) / grid_size_in_cells
	var zoom = int(min(cell_size.x, cell_size.y))
	grid_view.zoom = zoom
	grid_view.position = Vector2(size - grid_view.size) / 2
