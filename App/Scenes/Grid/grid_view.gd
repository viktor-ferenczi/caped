extends ColorRect
class_name GridView


@export var zoom: int = 8:
	get:
		return zoom
	set(value):
		if value == zoom:
			return
		zoom = value
		set_minimum_size()


@export var showing_rule: bool:
	get:
		return showing_rule
	set(value):
		if value == showing_rule:
			return
		showing_rule = value
		material.set_shader_parameter("showing_rule", showing_rule)


var grid: Grid:
	get:
		return grid
	set(value):
		if is_same(value, grid):
			return
		grid = value
		refresh()


func refresh():
	if grid == null:
		return
	
	var m := material
	m.set_shader_parameter("size", grid.size)
	m.set_shader_parameter("grid", ImageTexture.create_from_image(grid.cells))
	m.set_shader_parameter("atlas", GraphicsProvider.get_atlas_texture())
	m.set_shader_parameter("showing_rule", showing_rule)
	
	set_minimum_size()


func set_minimum_size():
	if grid == null:
		return
	
	var sz = grid.size
	custom_minimum_size = Vector2i(sz.x * zoom, sz.y * zoom)
	size = custom_minimum_size


func _process(_delta):
	if grid == null:
		return
		
	material.set_shader_parameter("time", (Time.get_ticks_msec() % 3600000) * 1e-3)
