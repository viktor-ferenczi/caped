extends Node
class_name ComplexityCalculation

# See the doc on complexity!
const rule_base_complexity := 4.0 + log(48) / log(2)  # 9.584962500721156

var cell_complexity: float
var permutation_complexity: float

var used_colors: Dictionary[int, bool]
var used_markers: Dictionary[int, bool]


func count_colors_and_markers(root: Group) -> void:
	root.count_colors_and_markers(self)
	
	# Deduplicating these, because they cannot be present in the same cell:
	# 0xfd: delete marker, can only happen in output cells
	# 0xfe: empty marker, can only happen in neighborhood cells
	if 0xfd in used_markers and 0xfe in used_markers:
		used_markers.erase(0xfd)
	
	var different_colors_count := max(1, len(used_colors)) as int
	var different_markers_count := max(1, len(used_markers)) as int
	
	var color_complexity := log(different_colors_count) / log(2) if different_colors_count > 1 else 0.0
	var marker_complexity := log(different_markers_count) / log(2) if different_markers_count > 1 else 0.0
	cell_complexity = color_complexity + marker_complexity
	permutation_complexity = cell_complexity + 3.0
