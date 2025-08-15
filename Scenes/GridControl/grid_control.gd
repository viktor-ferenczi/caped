extends ColorRect
class_name GridControl


const INVALID_POSITION = Vector2i(-1, -1)

# Keep these in sync with what draw_grid_cells.py prints out
const MARKER_COUNT = 250
const ATLAS_COLUMNS = 25
const FIRST_MARKER_INDEX = ATLAS_COLUMNS * 2
const ATLAS_CELL_RECT = Rect2i(0, 0, 64, 64)


signal cell_left_clicked(cell_position: Vector2i, mouse_position: Vector2i)
signal cell_right_clicked(cell_position: Vector2i, mouse_position: Vector2i)


@export_range(1, 64, 1) var zoom: int = 8:
	get:
		return zoom
	set(value):
		if zoom == value:
			return
		zoom = value
		update_size()
		
@export var showing_rule: bool

var grid: Grid

var highlight_position = INVALID_POSITION
var pressed_position = INVALID_POSITION


static var atlas_texture_array: Texture2DArray
static var cell_image_cache: Dictionary[int, Image] = {}
static var cell_image_cache_len: int
const cell_image_cache_max_len: int = 0x1000000  # 16MB


static func ensure_texture_atlas():
	if GridControl.atlas_texture_array != null:
		return
		
	var atlas := preload("res://Resources/Grid/Atlas.png")
	GridControl.atlas_texture_array = Utils.texture_array_from_atlas(atlas, Vector2i(64, 64))


static func get_cell_image(size_: int, color_: int, marker: int, for_rule: bool) -> Image:
	var cache_key := color_ + 0x100 * marker + 0x10000 * size_
	var cached_image := cell_image_cache.get(cache_key) as Image
	if cached_image != null:
		return cached_image
	
	ensure_texture_atlas()
	var image := GridControl.render_cell_image(size_, color_, marker, for_rule)

	var size_estimate := 256 + size_ * size_ * 4
	cell_image_cache_len += size_estimate
	if cell_image_cache_len > cell_image_cache_max_len:
		cell_image_cache.clear()
		cell_image_cache_len = size_estimate
	
	cell_image_cache[cache_key] = image
	return image


static func render_cell_image(size_: int, color_: int, marker: int, for_rule: bool) -> Image:
	var button_image := atlas_texture_array.get_layer_data(color_)
	button_image.resize(size_, size_, Image.INTERPOLATE_LANCZOS)
	
	if marker < 0 or marker >= MARKER_COUNT:
		return button_image
		
	var index := FIRST_MARKER_INDEX + marker - 1
	if marker == 0:
		if for_rule:
			index = 17
		else:
			return button_image
	
	var marker_image := atlas_texture_array.get_layer_data(index)
	marker_image.resize(size_, size_, Image.INTERPOLATE_LANCZOS)
	
	button_image.blend_rect(marker_image, ATLAS_CELL_RECT, Vector2i(0, 0))
	return button_image


func refresh():
	load_textures()
	update_size()


func update_size():
	if grid != null:
		custom_minimum_size = zoom * grid.size


func load_grid(_grid: Grid):
	self.grid = _grid
	update_size()
	load_textures()
	

func load_textures():
	var sz := grid.size
	assert(grid.cells.size() == sz.x * sz.y * 3)
	
	var grid_img := Image.create_from_data(sz.x, sz.y, false, Image.FORMAT_RGB8, grid.cells)
	var grid_tex := ImageTexture.create_from_image(grid_img)
	
	material.set_shader_parameter("size", sz)
	material.set_shader_parameter("grid", grid_tex)
	material.set_shader_parameter("atlas", atlas_texture_array)
	material.set_shader_parameter("showing_rule", showing_rule)


@warning_ignore("unused_parameter")
func _process(delta):
	material.set_shader_parameter("time", (Time.get_ticks_msec() % 3600000) * 1e-3)


func _ready():
	mouse_filter = Control.MOUSE_FILTER_STOP
	ensure_texture_atlas()
	
	
func _on_mouse_exited() -> void:
	grid.clear_flag_everywhere(Grid.Flags.Highlight | Grid.Flags.Pressed)
	highlight_position = INVALID_POSITION
	pressed_position = INVALID_POSITION
	load_textures()


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		on_mouse_move(event.position)
	elif event is InputEventMouseButton:
		if event.is_pressed():
			on_mouse_button_pressed(event.position, event.button_index)
		if event.is_released():
			on_mouse_button_released(event.position, event.button_index)


func on_mouse_move(mouse_position: Vector2i) -> void:
	var p := mouse_position / zoom
	if not grid.is_valid_position(p):
		return
		
	if grid.is_valid_position(pressed_position):
		if p == pressed_position:
			return
		grid.clear_flag(pressed_position, Grid.Flags.Pressed)
		pressed_position = p
		grid.set_flag(p, Grid.Flags.Pressed)
		load_textures()
	else:
		if p == highlight_position:
			return
		grid.clear_flag(highlight_position, Grid.Flags.Highlight)
		highlight_position = p
		grid.set_flag(p, Grid.Flags.Highlight)
		load_textures()

	
@warning_ignore("unused_parameter")
func on_mouse_button_pressed(mouse_position: Vector2i, button_index: int) -> void:
	var p := mouse_position / zoom
	if not grid.is_valid_position(p):
		return
	if p == pressed_position:
		return
	grid.clear_flag(pressed_position, Grid.Flags.Pressed)
	pressed_position = p
	grid.set_flag(p, Grid.Flags.Pressed)
	load_textures()


func on_mouse_button_released(mouse_position: Vector2i, button_index: int) -> void:
	if not grid.is_valid_position(pressed_position):
		return
	
	match button_index:
		1:
			cell_left_clicked.emit(pressed_position, mouse_position)
		2:
			cell_right_clicked.emit(pressed_position, mouse_position)
	
	grid.clear_flag(pressed_position, Grid.Flags.Pressed)
	pressed_position = INVALID_POSITION
	load_textures()
