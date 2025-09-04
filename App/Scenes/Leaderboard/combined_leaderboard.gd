extends MarginContainer
class_name CombinedLeaderboard

@onready var tree := $HBox/VBox1/Tree as Tree
@onready var faq_label := $HBox/VBox2/FAQ as MarkdownLabel

@onready var http_request := $HTTPRequest as HTTPRequest

const COLUMNS = [
	# Title, MinSize, Expand, Align
	["Rank", 50, false, HORIZONTAL_ALIGNMENT_RIGHT],
	["Player", 100, true, HORIZONTAL_ALIGNMENT_LEFT],
	["Score", 80, false, HORIZONTAL_ALIGNMENT_RIGHT],
	["Tasks", 80, false, HORIZONTAL_ALIGNMENT_RIGHT],
]


func download_combined_leaderboard():
	http_request.cancel_request()
	http_request.request("%s/combined-leaderboard" % Application.api_base_url)


func load_loaderboard(data: Variant):
	tree.clear()
	var root := tree.create_item(null)
	var rank := 1
	for player in data["players"]:
		var item := tree.create_item(root)
		item.set_metadata(0, player["hash"])
		item.set_text(0, "%d." % rank)
		item.set_text(1, player["name"])
		item.set_text(2, "%d" % player["score"])
		item.set_text(3, "%d" % player["tasks"])
		for i in range(4):
			item.set_text_alignment(i, COLUMNS[i][3])
		rank += 1


func _ready() -> void:
	var faq_text := FileAccess.get_file_as_string("res://Resources/Docs/FAQ.md")
	faq_label.markdown_text = faq_label.markdown_text.replace("<FAQ>", faq_text)
	
	tree.columns = len(COLUMNS)
	for c in range(tree.columns):
		tree.set_column_title(c, COLUMNS[c][0])
		tree.set_column_title_alignment(c, COLUMNS[c][3])
		tree.set_column_custom_minimum_width(c, COLUMNS[c][1])
		tree.set_column_expand(c, COLUMNS[c][2])


func _on_visibility_changed() -> void:
	if self.visible:
		download_combined_leaderboard()


func _on_http_request_request_completed(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		return
		
	var json := body.get_string_from_utf8() as String
	var data: Variant = JSON.parse_string(json)
	if data == null:
		if Application.DEBUG:
			print("Failed to parse best program complexity JSON:\n\n" + json)
		return

	load_loaderboard(data)
