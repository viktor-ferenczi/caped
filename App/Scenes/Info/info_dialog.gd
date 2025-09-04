extends Window


func _on_close_requested() -> void:
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		if event.keycode == KEY_ESCAPE:
			hide()


func _ready() -> void:
	load_markdown($TabContainer/Overview/MarkdownLabel, "Overview.md")
	load_markdown($TabContainer/Complexity/MarkdownLabel, "Complexity.md")
	load_markdown($TabContainer/FAQ/MarkdownLabel, "FAQ.md")
	
	
func load_markdown(markdown_label: MarkdownLabel, filename: String) -> void:
	var version := ProjectSettings.get_setting("application/config/version") as String
	var overview := FileAccess.get_file_as_string("res://Resources/Docs/" + filename)
	overview = overview.replace("$VERSION", version)
	markdown_label.markdown_text = overview
