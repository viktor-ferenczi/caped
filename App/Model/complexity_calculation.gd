extends Node
class_name ComplexityCalculation

# See the doc on complexity!

const rule_options_complexity := log(48) / log(2)  # log2(48) = 5.584962500721156
const group_repetition_complexity := 1.0  # log2(2)
const orientation_complexity := 3.0  # log2(8)

var cell_complexity: float
var permutation_complexity: float

var used_colors: Dictionary[int, bool]
var used_markers: Dictionary[int, bool]


func count_colors_and_markers(root: Group) -> void:
	root.count_colors_and_markers(self)
	var different_color_count := max(1, len(used_colors)) as int
	var different_marker_count := max(1, len(used_markers)) as int
	cell_complexity = (log(different_color_count) + log(different_marker_count)) / log(2)
	permutation_complexity = cell_complexity + orientation_complexity
