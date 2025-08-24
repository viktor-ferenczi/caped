extends MarginContainer
class_name Leaderboard

signal program_downloaded(task: Task, program: Program)

@onready var tree = $Tree as Tree
var root: TreeItem
var task: Task
var downloaded_player_name: String = ""

@onready var http_request := $HTTPRequest as HTTPRequest
@onready var error_dialog := get_tree().root.get_node("/root/Application/ErrorDialog") as AcceptDialog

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
	http_request.request_completed.connect(_on_request_completed)
	
	tree.columns = len(COLUMNS)
	for c in range(tree.columns):
		tree.set_column_title(c, COLUMNS[c][0])
		tree.set_column_custom_minimum_width(c, COLUMNS[c][1])
		tree.set_column_expand(c, COLUMNS[c][2])
		tree.set_column_title_alignment(c, COLUMNS[c][3])


func load_task(task_: Task):
	task = task_
	
	tree.clear()
	root = tree.create_item() as TreeItem
	
	var url := "%s/leaderboard?task_id=%s" % [Application.api_base_url, task.tid]
	if Application.DEBUG:
		print("HTTP request: GET %s" % url)
	
	http_request.cancel_request()
	http_request.request(url)


func _on_request_completed(result, response_code, _headers, body):
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if response_code == 404:
			prepare_empty_leaderboard("1" if Application.DEBUG else "")
		if Application.DEBUG:
			print("WARNING: Leaderboard HTTP request failed [%d]: %s" % [response_code, body.get_string_from_utf8()])
		return
		
	var json := body.get_string_from_utf8() as String
	var data: Variant = JSON.parse_string(json)
	if data == null:
		if Application.DEBUG:
			error_dialog.dialog_text = "Failed to parse leaderboard JSON:\n\n" + json
			error_dialog.popup_centered()
		return
		
	if "players" in data:
		var players: Variant = data["players"]
		if players != null:
			if players.is_empty():
				prepare_empty_leaderboard("2" if Application.DEBUG else "")
			else:
				for player in players:
					load_player(player)
	elif data.get("type") == "Program":
		var program := Program.from_json(data)
		program.root.title = "Author: %s" % downloaded_player_name
		program_downloaded.emit(task, program)
		

func prepare_empty_leaderboard(debug_location: String):
	var row := tree.create_item() as TreeItem
	row.set_text(1, "Submit the first")
	row.set_text(2, "solution!")
	row.set_text(3, debug_location)

		
func load_player(player: Variant):
	var row := tree.create_item()
	row.collapsed = true

	for c in range(tree.columns):
		row.set_text_alignment(c, tree.get_column_title_alignment(c))
	
	var player_name := player["name"] as String
	
	row.set_text(0, "%d." % player["rank"])
	row.set_text(1, player_name)
	row.set_text(2, str(int(round(player["best_complexity"]))))

	for solution in player["solutions"]:
		load_solution(row, solution, player_name)


func load_solution(row: TreeItem, solution: Variant, player_name: String):
	var item := row.create_child()
	item.set_metadata(0, solution["program_hash"])
	item.set_metadata(1, player_name)
	
	for c in range(tree.columns):
		item.set_text_alignment(c, tree.get_column_title_alignment(c))
	
	item.set_icon(1, solution_icon)
	item.set_text(2, str(int(round(solution["complexity"]))))
	item.add_button(3, download_icon, 1, false, "Download solution into a new group")


func _on_tree_item_activated() -> void:
	var item := tree.get_selected()
	item.collapsed = not item.collapsed


func _on_tree_button_clicked(item: TreeItem, _column: int, id: int, mouse_button_index: int) -> void:
	if mouse_button_index != 1 or id != 1:
		return
		
	var program_hash := item.get_metadata(0) as String
	downloaded_player_name = item.get_metadata(1) as String
	
	var url := "%s/download-program?task_id=%s&program_hash=%s" % [Application.api_base_url, task.tid, program_hash]
	if Application.DEBUG:
		print("HTTP request: GET %s" % url)
	
	http_request.cancel_request()
	http_request.request(url)
