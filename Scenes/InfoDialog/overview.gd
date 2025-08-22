extends MarginContainer

func _ready() -> void:
	var version := ProjectSettings.get_setting("application/config/version") as String
	var md := FileAccess.get_file_as_string("res://Resources/Docs/Overview.md")
	md = md.replace("$VERSION", version)
	$MarkdownLabel.markdown_text = md
