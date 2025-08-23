extends Node
class_name ComplexityCalculation

# See the doc on complexity!
const rule_base_complexity := 4.0 + log(48) / log(2)  # 9.584962500721156

var color_complexity: float
var marker_complexity: float
var cell_complexity: float

var used_colors: Dictionary[int, bool]
var used_markers: Dictionary[int, bool]


func count_colors_and_markers(root: Group) -> void:
	root.count_colors_and_markers(self)
	var different_colors_count := max(1, len(used_colors)) as int
	var different_markers_count := max(1, len(used_markers)) as int
	var color_complexity := log(different_colors_count) / log(2)
	var marker_complexity := log(different_markers_count) / log(2)
	cell_complexity = color_complexity + marker_complexity
