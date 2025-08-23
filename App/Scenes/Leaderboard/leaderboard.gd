extends MarginContainer
class_name Leaderboard

@onready var tree = $Tree as Tree
var root: TreeItem

@onready var solution_icon := preload("res://Resources/Icons/Generated/RuleEnabled.png")
@onready var download_icon := preload("res://Resources/Icons/Generated/Download.png")

const COLUMNS = [
	# Title, MinSize, Expand, Align
	["#", 65, false, HORIZONTAL_ALIGNMENT_RIGHT],
	["LEADERBOARD", 150, true, HORIZONTAL_ALIGNMENT_LEFT],
	["Complexity", 50, false, HORIZONTAL_ALIGNMENT_RIGHT],
	["", 80, false, HORIZONTAL_ALIGNMENT_RIGHT],
]


func _ready() -> void:
	tree.columns = len(COLUMNS)
	for c in range(tree.columns):
		tree.set_column_title(c, COLUMNS[c][0])
		tree.set_column_custom_minimum_width(c, COLUMNS[c][1])
		tree.set_column_expand(c, COLUMNS[c][2])
		tree.set_column_title_alignment(c, COLUMNS[c][3])


func load_task(tid: String):
	tree.clear()
	root = tree.create_item() as TreeItem
	
	var data := {
		"tid": tid,
		"players": [
			{
				"guid": "3803jh410xf13jt039j34",
				"name": "Viktor",
				"rank": 1,
				"best_complexity": 10.23,
				"solutions": [
					{
						"sha256": "35tg4g456g45g",
						"complexity": 1234.44,
						"groups": 15,
						"nodes": 30,
					},
					{
						"sha256": "2456910y3f134",
						"complexity": 1935.66,
						"groups": 20,
						"nodes": 35,
					}
				]
			}
		]
	}
	
	for i in range(9):
		var p = data["players"][0].duplicate()
		p["rank"] = 2 + i
		data["players"].append(p)

	if data["players"].is_empty():
		var row := tree.create_item() as TreeItem
		root.add_child(row)
		row.set_text(0, "Become the first one!")
	else:
		for player in data["players"]:
			load_player(player)
		
		
func load_player(player: Variant):
	var row := tree.create_item()
	row.collapsed = true

	for c in range(tree.columns):
		row.set_text_alignment(c, tree.get_column_title_alignment(c))
	
	row.set_text(0, "%d." % player["rank"])
	row.set_text(1, player["name"])
	row.set_text(2, str(int(round(player["best_complexity"]))))

	for solution in player["solutions"]:
		load_solution(row, solution)


func load_solution(row: TreeItem, solution: Variant):
	var item := row.create_child()
	
	for c in range(tree.columns):
		item.set_text_alignment(c, tree.get_column_title_alignment(c))
	
	item.set_icon(1, solution_icon)
	item.set_text(2, str(int(round(solution["complexity"]))))
	item.add_button(3, download_icon, 1, false, "Download solution into a new group")


func _on_tree_item_activated() -> void:
	var item := tree.get_selected()
	item.collapsed = not item.collapsed
