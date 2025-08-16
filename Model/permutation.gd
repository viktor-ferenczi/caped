extends Node
class_name Permutation

var color1: int = 0xf
var color2: int = 0xf
var recolor_markers: bool

var marker1: int = 0xff
var marker2: int = 0xff

var orientation: int
var transform_markers: bool


func to_json() -> Variant:
	return {
		"color1": color1,
		"color2": color2,
		"recolor_markers": recolor_markers,
		"marker1": marker1,
		"marker2": marker2,
		"orientation": orientation,
		"transform_markers": transform_markers,
	}


static func from_json(data: Variant) -> Permutation:
	var permutation := Permutation.new()
	permutation.color1 = data["color1"]
	permutation.color2 = data["color2"]
	permutation.recolor_markers = data["recolor_markers"]
	permutation.marker1 = data["marker1"]
	permutation.marker2 = data["marker2"]
	permutation.orientation = data["orientation"]
	permutation.transform_markers = data["transform_markers"]
	return permutation



func apply(rule: Rule) -> Rule:
	assert(color1 >= 0 and color2 >= 0)
	assert(marker1 >= 0 and marker2 >= 0)
	assert(orientation >= 0 and orientation < 8)

	var swaps_colors = color1 != 0xf and color2 != 0xf
	var swaps_markers = marker1 != 0xff and marker2 != 0xff
	var reorients = orientation != 0
	
	# Optimization: Shortcut
	if not (swaps_colors or swaps_markers or reorients):
		return rule
	
	rule = rule.clone()
	var cells := rule.neighborhood.cells
	
	if swaps_colors:
		rule.output_color = Permutation.swap_value(rule.output_color, color1, color2)
		Permutation.swap_values(cells, 0, color1, color2)
		if recolor_markers:
			rule.output_marker = swap_marker_color(rule.output_marker, color1, color2)
			Permutation.swap_marker_colors(cells, color1, color2)

	if swaps_markers:
		rule.output_marker = Permutation.swap_value(rule.output_marker, marker1, marker2)
		Permutation.swap_values(cells, 1, marker1, marker2)
		
	# TODO: Transform (will be faster with Image instead of PackedByteArray
	
	return rule


static func swap_values(cells: PackedByteArray, offset: int, v1: int, v2: int):
	for i in range(offset, cells.size(), 3):
		cells[i] = Permutation.swap_value(cells[i], v1, v2)
		
		
static func swap_value(v: int, v1: int, v2: int) -> int:
	if v == v1:
		return v2
	if v == v2:
		return v1
	return v


static func swap_marker_colors(cells: PackedByteArray, c1: int, c2: int):
	for i in range(1, cells.size(), 3):
		cells[i] = Permutation.swap_marker_color(cells[i], c1, c2)


static func swap_marker_color(marker: int, c1: int, c2: int) -> int:
	var count := GraphicsProvider.ATLAS_MARKER_COUNT
	if marker >= 10 * count:
		return marker
		
	@warning_ignore("unused_variable")
	var shape = marker % count
	
	@warning_ignore("integer_division")
	var color = marker / count
	
	if color == c1:
		return c2 * count + shape
	if color == c2:
		return c1 * count + shape
	return marker
