extends Object
class_name Grid


# Keep in sync with the flags in shader code
enum Flags {
	Pressed=1,
	Highlight=2,
	Target=4,
	Match=8,
}


# R: Color: 0..9 colors, 0xe empty (no color), 0xf free (rule only)
# G: Marker: 0..249 markers, 0xfd delete marker (rule only), 0xfe no marker (rule only), 0xff unconstrained (rule only)
# B: Bit flags: 1 pressed, 2 highlight, 4 rule target cell, 8 matching rule
# A: Used as a mask for blending operations and optimization
var cells: Image


# Grid size in cells
var size: Vector2i:
	get:
		return cells.get_size()


func _init(sz: Vector2i):
	if sz == Vector2i.ZERO:
		return
	assert(sz.x > 0 and sz.x <= 32 and sz.y > 0 and sz.y <= 32)
	cells = Image.create_empty(sz.x, sz.y, false, Image.FORMAT_RGBA8)
	fill(0xf, 0xff)


func clone() -> Grid:
	var grid := Grid.new(Vector2i.ZERO)
	grid.cells = cells.duplicate()
	return grid


func to_json() -> Variant:
	return {
		"size": Utils.v2i_to_json(size), 
		"cells": cells.get_data().hex_encode()
	}


static func from_cells(cells_: Image) -> Grid:
	var grid = Grid.new(Vector2i.ZERO)
	grid.cells = cells_
	return grid


static func from_json(data: Variant) -> Grid:
	# FIXME: Hack, remove the need for the grid text format
	if data is String:
		return Grid.from_grid_text(data)
	
	var grid := Grid.new(Vector2i.ZERO)
	var sz := Utils.v2i_from_json(data["size"])
	assert(sz.x > 0 and sz.x <= 32 and sz.y > 0 and sz.y <= 32)
	var hex_data := data["cells"] as String
	assert(len(hex_data) == 8 * sz.x * sz.y)
	grid.cells = Image.create_from_data(sz.x, sz.y, false, Image.FORMAT_RGBA8, hex_data.hex_decode())
	return grid


static func from_grid_text(text: String) -> Grid:
	var rows := text.split('\n')
	var gh := len(rows)
	var gw := len(rows[0])
	var grid := Grid.new(Vector2i(gw, gh))
	var p := Vector2i.ZERO
	for row in rows:
		p.x = 0
		for c in row:
			if c >= '0' and c <= '9':
				grid.set_color(p, int(c))
			else:
				grid.set_color(p, 0xe)
			p.x += 1
		p.y += 1
	return grid


func is_valid_position(p: Vector2i) -> bool:
	var sz := size
	return p.x >= 0 and p.x < sz.x and p.y >= 0 and p.y < sz.y


func wrap_position(gp: Vector2i) -> Vector2i:
	var sz := size
	return Vector2i((gp.x + sz.x) % sz.x, (gp.y + sz.y) % sz.y)


func get_color(p: Vector2i) -> int:
	return cells.get_pixelv(p).r8


func get_marker(p: Vector2i) -> int:
	return cells.get_pixelv(p).g8


func get_flags(p: Vector2i) -> int:
	return cells.get_pixelv(p).b8


func set_color(p: Vector2i, v: int) -> bool:
	var c = cells.get_pixelv(p)
	if c.r8 == v:
		return false
	c.r8 = v
	cells.set_pixelv(p, c)
	return true


func set_marker(p: Vector2i, v: int) -> bool:
	var c = cells.get_pixelv(p)
	if c.g8 == v:
		return false
	c.g8 = v
	cells.set_pixelv(p, c)
	return true


func set_flags(p: Vector2i, v: int):
	var c = cells.get_pixelv(p)
	c.b8 = v
	cells.set_pixelv(p, c)


func set_flag(p: Vector2i, f: int):
	var c = cells.get_pixelv(p)
	c.b8 |= f
	cells.set_pixelv(p, c)
	
	
func clear_flag(p: Vector2i, f: int):
	var c = cells.get_pixelv(p)
	c.b8 &= ~f
	cells.set_pixelv(p, c)
	

func clear_all_flags() -> void:
	var sz := cells.get_size()
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			if p.b8 != 0:
				p.b8 = 0
				cells.set_pixel(x, y, p)
	

func fill(c: int, m: int, f: int = 0, a: int = 0) -> void:
	cells.fill(Color.from_rgba8(c, m, f, a))


func contains_color(c: int) -> bool:
	var sz := cells.get_size()
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			if p.r8 == c:
				return true
	return false


func contains_marker(m: int) -> bool:
	var sz := cells.get_size()
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			if p.g8 == m:
				return true
	return false


func is_filled_with(c: int, m: int, f: int, ignore_flags: int = 0) -> bool:
	var sz := cells.get_size()
	var mask = ~ignore_flags
	f &= ~ignore_flags
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			if p.r8 != c or p.g8 != m or (p.b8 & mask) != f:
				return false
	return true


func has_same_colors(other: Grid) -> bool:
	if is_same(self, other):
		return true
		
	if size != other.size:
		return false
		
	var sz := cells.get_size()
	var oc = other.cells
	for y in range(sz.y):
		for x in range(sz.x):
			if cells.get_pixel(x, y).r8 != oc.get_pixel(x, y).r8:
				return false
	return true


func has_same_content(other: Grid) -> bool:
	if is_same(self, other):
		return true
	
	if size != other.size:
		return false
		
	return cells == other.cells


func swap_colors(c1: int, c2: int):
	var sz := cells.get_size()
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			p.r8 = Grid.swap_color(p.r8, c1, c2)
			cells.set_pixel(x, y, p)	


func swap_marker_shapes(m1: int, m2: int):
	var sz := cells.get_size()
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			p.g8 = Grid.swap_marker_shape(p.g8, m1, m2)
			cells.set_pixel(x, y, p)	


func swap_marker_colors(c1: int, c2: int):
	var sz := cells.get_size()
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			p.g8 = Grid.swap_marker_color(p.g8, c1, c2)
			cells.set_pixel(x, y, p)	


static func swap_color(v: int, v1: int, v2: int) -> int:
	if v == v1:
		return v2
	if v == v2:
		return v1
	return v


static func swap_marker_shape(m: int, s1: int, s2: int) -> int:
	var mc := GraphicsProvider.ATLAS_MARKER_COUNT
	if m >= 10 * mc:
		return m
	
	var s := m % mc
	if s == s1:
		return m - s + s2
	if s == s2:
		return m - s + s1
		
	return m


static func swap_marker_color(marker: int, c1: int, c2: int) -> int:
	var mc := GraphicsProvider.ATLAS_MARKER_COUNT
	if marker >= 10 * mc:
		return marker
		
	@warning_ignore("integer_division")
	var color = marker / mc
	var shape = marker % mc
	
	if color == c1:
		return c2 * mc + shape
	if color == c2:
		return c1 * mc + shape
	return marker


func create_resized_copy(new_size: Vector2i, offset: Vector2i = Vector2i.MAX, c: int = 0xf, m: int = 0xff, f: int = 0, a: int = 0) -> Grid:
	# Let's prepare for a growing grid
	var ds := new_size - size  # Always even, since the sizes are odd
	if ds == Vector2i.ZERO:
		return clone()
	var dp := ds / 2 if offset == Vector2i.MAX else offset
	
	# Correct if the grid is shrinking
	var cv = dp.clamp(-new_size, Vector2i.ZERO)
	dp += cv
	var rc := Rect2i(Vector2i.ZERO, size)	
	rc.position += cv
	rc.size -= 2 * cv
	
	# Copy over the retained cells
	var new_grid := Grid.new(new_size)
	var growing := ds.x > 0 or ds.y > 0
	if growing:
		new_grid.fill(c, m, f, a)
	new_grid.cells.blit_rect(cells, rc, dp)
	return new_grid


func reorient(orientation: int):
	if (orientation & 4) != 0:
		cells.flip_x()
		
	match orientation & 3:
		0:
			pass
		1:
			cells.rotate_90(CLOCKWISE)
		2:
			cells.rotate_180()
		3:
			cells.rotate_90(COUNTERCLOCKWISE)


func reorient_markers(orientation: int):
	if orientation == 0:
		return
	
	var sz := cells.get_size()
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			p.g8 = Grid.reorient_marker(p.g8, orientation)
			cells.set_pixel(x, y, p)	


# Keep this in sync with what is printed out by draw_grid_cells.py
static var MARKER_ROTATIONS: Array[int] = [
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12, 13, 11, 10, 15, 17, 14, 16, 19, 18, 20, 22, 21, 23, 24,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 10, 13, 12, 17, 16, 15, 14, 18, 19, 20, 21, 22, 23, 24,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 13, 12, 10, 11, 16, 14, 17, 15, 19, 18, 20, 22, 21, 23, 24,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 10, 12, 13, 15, 14, 17, 16, 18, 19, 20, 22, 21, 23, 24,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 13, 12, 11, 10, 17, 15, 16, 14, 19, 18, 20, 21, 22, 23, 24,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 12, 16, 17, 14, 15, 18, 19, 20, 22, 21, 23, 24,
	0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 12, 13, 10, 11, 14, 16, 15, 17, 19, 18, 20, 21, 22, 23, 24,
]

static func reorient_marker(m: int, orientation: int) -> int:
	if m == 0xff:
		return m
	var mc := GraphicsProvider.ATLAS_MARKER_COUNT
	var mv := m % mc
	return m - mv + MARKER_ROTATIONS[orientation * mc + mv]


func has_empty_left_edge() -> bool:
	for y in range(size.y):
		var p = cells.get_pixel(0, y)
		if p.r8 != 0xe or p.g8 != 0xff:
			return false
	return true


func has_empty_right_edge() -> bool:
	var x := size.x - 1
	for y in range(size.y):
		var p = cells.get_pixel(x, y)
		if p.r8 != 0xe or p.g8 != 0xff:
			return false
	return true


func has_empty_top_edge() -> bool:
	for x in range(size.x):
		var p = cells.get_pixel(x, 0)
		if p.r8 != 0xe or p.g8 != 0xff:
			return false
	return true


func has_empty_bottom_edge() -> bool:
	var y := size.y - 1
	for x in range(size.x):
		var p = cells.get_pixel(x, y)
		if p.r8 != 0xe or p.g8 != 0xff:
			return false
	return true


func checksum(properties: Dictionary = {}) -> String:
	return Utils.checksum_image(cells, properties)


func get_memory_size() -> int:
	if cells == null:
		return 256
	var sz = size
	return 256 + sz.x * sz.y * 4
