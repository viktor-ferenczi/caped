extends CenterContainer
class_name GridControl


const INVALID_POSITION = Vector2i(-1, -1)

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

@onready var color_rect := $ColorRect as ColorRect


static var atlas_texture: Texture2DArray

static func get_atlas_texture() -> Texture2DArray:
	if atlas_texture != null:
		return atlas_texture
		
	atlas_texture = Texture2DArray.new()
	var tiles := GraphicsProvider.get_tiles()
	atlas_texture.create_from_images(tiles)
	return atlas_texture


func refresh():
	load_textures()
	update_size()


func update_size():
	if color_rect == null or grid == null:
		return
	color_rect.custom_minimum_size = zoom * grid.size


func load_grid(_grid: Grid):
	self.grid = _grid
	update_size()
	load_textures()
	

func load_textures():
	var m := color_rect.material
	m.set_shader_parameter("size", grid.size)
	m.set_shader_parameter("grid", ImageTexture.create_from_image(grid.cells))
	m.set_shader_parameter("atlas", GridControl.get_atlas_texture())
	m.set_shader_parameter("showing_rule", showing_rule)


@warning_ignore("unused_parameter")
func _process(delta):
	color_rect.material.set_shader_parameter("time", (Time.get_ticks_msec() % 3600000) * 1e-3)


func _on_color_rect_mouse_exited() -> void:
	if grid == null:
		# Not loaded yet
		return
	
	if highlight_position != INVALID_POSITION:
		grid.clear_flag(highlight_position, Grid.Flags.Highlight | Grid.Flags.Pressed)
		highlight_position = INVALID_POSITION

	if pressed_position != INVALID_POSITION:
		grid.clear_flag(pressed_position, Grid.Flags.Highlight | Grid.Flags.Pressed)
		pressed_position = INVALID_POSITION

	load_textures()


func _on_color_rect_gui_input(event: InputEvent) -> void:
	if grid == null:
		# Not loaded yet
		return
	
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
		if grid.is_valid_position(pressed_position):
			grid.clear_flag(pressed_position, Grid.Flags.Pressed)
		pressed_position = p
		grid.set_flag(p, Grid.Flags.Pressed)
		load_textures()
	else:
		if p == highlight_position:
			return
		if grid.is_valid_position(highlight_position):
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
	if grid.is_valid_position(pressed_position):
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
	
	if grid.is_valid_position(pressed_position):
		grid.clear_flag(pressed_position, Grid.Flags.Pressed)
	pressed_position = INVALID_POSITION
	load_textures()
