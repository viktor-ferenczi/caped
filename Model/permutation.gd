extends Node
class_name Permutation

var color1: int = 0xf
var color2: int = 0xf
var recolor_markers: bool
var marker1: int = 0xff
var marker2: int = 0xff
var orientation: int


func to_json() -> Variant:
	return {
		"color1": color1,
		"color2": color2,
		"recolor_markers": recolor_markers,
		"marker1": marker1,
		"marker2": marker2,
		"orientation": orientation,
	}


static func from_json(data: Variant) -> Permutation:
	var permutation := Permutation.new()
	permutation.color1 = data["color1"]
	permutation.color2 = data["color2"]
	permutation.recolor_markers = data["recolor_markers"]
	permutation.marker1 = data["marker1"]
	permutation.marker2 = data["marker2"]
	permutation.orientation = data["orientation"]
	return permutation



func apply(rule: Rule) -> Rule:
	assert(color1 >= 0 and color2 >= 0)
	assert(marker1 >= 0 and marker2 >= 0)
	assert(orientation >= 0 and orientation < 8)

	var swaps_colors = color1 != 0xf and color2 != 0xf
	var swaps_markers = marker1 != 0xff and marker2 != 0xff
	var reorients = orientation != 0
	
	if swaps_colors or swaps_markers or reorients:
		rule = rule.clone()

	var nb := rule.neighborhood

	if swaps_colors:
		rule.output_color = Grid.swap_value(rule.output_color, color1, color2)
		nb.swap_colors(color1, color2)
		if recolor_markers:
			rule.output_marker = Grid.swap_marker_color(rule.output_marker, color1, color2)
			nb.swap_marker_colors(color1, color2)

	if swaps_markers:
		rule.output_marker = Grid.swap_value(rule.output_marker, marker1, marker2)
		nb.swap_markers(marker1, marker2)
		
	if reorients:
		nb.reorient(orientation)
	
	return rule
