extends Object
class_name ProgNode

# Immutable

# Node ID, unique only during the runtime of the application (not persisted)
# It is cloned to preserve consistency in the undo buffer.
var pnid: int = -1

# For human identification
var title: String

# Flags
var enable: bool = true
var repeat: bool

# Numbering, unique only during the runtime of the application (not persisted)
static var next_pnid: int = 1


func init_pnid():
	pnid = next_pnid
	next_pnid += 1


func clone_prog_node_fields_from(node: ProgNode):
	title = node.title
	enable = node.enable
	repeat = node.repeat


func dump_json() -> Variant:
	return {
		"title": title,
		"enable": enable,
		"repeat": repeat,
	}


func load_json(data: Variant) -> void:
	title = data["title"]
	enable = data["enable"]
	repeat = data["repeat"]
