extends MarginContainer
class_name Leaderboard

@onready var tree = $Tree


var COLUMNS = [
	["Player", 100, true, HORIZONTAL_ALIGNMENT_LEFT],
	["Complexity", 50, false, HORIZONTAL_ALIGNMENT_RIGHT],
	["LEADERBOARD", 50, false, HORIZONTAL_ALIGNMENT_RIGHT],
]


func _ready() -> void:
	tree.columns = len(COLUMNS)
	for c in range(tree.columns):
		tree.set_column_title(c, COLUMNS[c][0])
		tree.set_column_custom_minimum_width(c, COLUMNS[c][1])
		tree.set_column_custom_minimum_width(c, COLUMNS[c][2])
		tree.set_column_title_alignment(c, COLUMNS[c][3])
