extends Object
class_name Grid


# Keep in sync with the flags in shader code
enum Flags {
	Pressed=1,
	Highlight=2,
	Target=4,
	Match=8,
}


# Grid size in cells
var size: Vector2i = Vector2i(0, 0)

# Packed cell information, directly usable for the shader rendering the grid
# index = (y * size.x + x) * 3
# .r is color: 0 if no color, 1..10 are the colors, 255 is inactive in rule cells
# .g is marker: 0 if no marker, 1..72 are the markers, 255 is inactive in rule cells
# .b is bit flags: 1 is pressed, 2 is highlight, 4 is rule target cell, 8 is matching rule
var cells: PackedByteArray = PackedByteArray()


static func create(nb_size: Vector2i) -> Grid:
	var grid := Grid.new()
	grid.size = nb_size
	grid.cells.resize(nb_size.x * nb_size.y * 3)
	return grid


func clone() -> Grid:
	var grid := Grid.new()
	grid.size = size
	grid.cells = cells.duplicate()
	return grid


func resize(new_size: Vector2i):
	var ot := size / 2
	var nt := new_size / 2
	var ng := Grid.create(new_size)
	ng.fill(0xf, 0xff, 0)
	for oy in range(size.y):
		for ox in range(size.x):
			var op := Vector2i(ox, oy)
			var np := op - ot + nt
			if ng.is_valid_position(np):
				ng.set_color(np, get_color(op))
				ng.set_marker(np, get_marker(op))
				ng.set_flags(np, get_flags(op))
	
	size = new_size
	cells = ng.cells


func to_json() -> Variant:
	return {"size": Utils.v2i_to_json(size), "cells": cells.hex_encode()}


static func from_json(data: Variant) -> Grid:
	# FIXME: Hack, remove the need for the grid text format
	if data is String:
		return Grid.from_grid_text(data)
	
	var grid := Grid.new()
	grid.size = Utils.v2i_from_json(data["size"])
	grid.cells = data["cells"].hex_decode()
	assert(grid.cells.size() == grid.size.x * grid.size.y * 3, "Invalid grid data (wrong size)")
	return grid


static func from_grid_text(text: String) -> Grid:
	var rows := text.split('\n')
	var gh := len(rows)
	var gw := len(rows[0])
	var grid := Grid.create(Vector2i(gw, gh))
	var cs := grid.cells
	var i := 0
	for row in rows:
		for c in row:
			if c >= '0' and c <= '9':
				cs[i] = int(c)
			else:
				cs[i] = 0xe
			i += 3
	return grid


func get_color(p: Vector2i) -> int:
	if not is_valid_position(p):
		return 0xe
	return cells[((p.y * size.x) + p.x) * 3]


func set_color(p: Vector2i, c: int) -> bool:
	assert(c >=0 and c <= 0xf and c != 0xa and c != 0xd, "Invalid color: %d" % c)
	if not is_valid_position(p):
		return false
	
	var i := ((p.y * size.x) + p.x) * 3
	if cells[i] == c:
		return false
	
	cells[i] = c
	return true


func get_marker(p: Vector2i) -> int:
	if not is_valid_position(p):
		return 0
	return cells[((p.y * size.x) + p.x) * 3 + 1]


func set_marker(p: Vector2i, m: int) -> bool:
	assert(m >= 0 and m <= GridGraphicsProvider.MARKER_COUNT or m == 0xff, "Invalid marker: %d" % m)
	if not is_valid_position(p):
		return false
		
	var i := ((p.y * size.x) + p.x) * 3 + 1
	if cells[i] == m:
		return false
	
	cells[i] = m
	return true


func get_flags(p: Vector2i) -> int:
	if not is_valid_position(p):
		return 0
	return cells[((p.y * size.x) + p.x) * 3 + 2]


func set_flags(p: Vector2i, f: int):
	if not is_valid_position(p):
		return
	cells[((p.y * size.x) + p.x) * 3 + 2] = f


func set_flag(p: Vector2i, f: int):
	if not is_valid_position(p):
		return
	cells[((p.y * size.x) + p.x) * 3 + 2] |= f
	
	
func clear_flag(p: Vector2i, f: int):
	if not is_valid_position(p):
		return
	cells[((p.y * size.x) + p.x) * 3 + 2] &= ~f
	

func clear_flag_everywhere(f: int):
	var c := ~f
	for i in range(2, cells.size(), 3):
		cells[i] &= c


func is_valid_position(p: Vector2i) -> bool:
	return p.x >= 0 and p.x < size.x and p.y >= 0 and p.y < size.y


func wrap_position(gp: Vector2i) -> Vector2i:
	return Vector2i((gp.x + size.x) % size.x, (gp.y + size.y) % size.y)


func contains_color(c: int) -> bool:
	for i in range(cells.size(), 3):
		if cells[i] == c:
			return true
	return false


func contains_marker(m: int) -> bool:
	for i in range(1, cells.size(), 3):
		if cells[i] == m:
			return true
	return false


func get_highest_marker() -> int:
	var m := 0
	for i in range(1, cells.size(), 3):
		m = max(m, cells[i])
	return m


func fill(c: int, m: int, f: int) -> void:
	assert(c >=0 and c <= 0xf and c != 0xa and c != 0xd, "Invalid color: %d" % c)
	assert(m >= 0 and m <= GridGraphicsProvider.MARKER_COUNT or m == 0xff, "Invalid marker: %d" % m)
	for i in range(0, cells.size(), 3):
		cells[i] = c
		cells[i + 1] = m
		cells[i + 2] = f


func is_filled_with(c: int, m: int, f: int, ignore_flags: int = 0) -> bool:
	for i in range(0, cells.size(), 3):
		if cells[i] != c or cells[i + 1] != m or cells[i + 2] & ~ignore_flags != f:
			return false
	return true


func has_same_colors(other: Grid) -> bool:
	if is_same(self, other):
		return true
	
	if size != other.size:
		return false
		
	for i in range(0, cells.size(), 3):
		if cells[i] != other.cells[i]:
			return false
			
	return true


func has_same_content(other: Grid) -> bool:
	if is_same(self, other):
		return true
	
	if size != other.size:
		return false
		
	return cells == other.cells
