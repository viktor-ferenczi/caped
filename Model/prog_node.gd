extends Object
class_name ProgNode

# Immutable

# Program node ID, indexes the nodes and states,
# unique only inside the application, used to connect to UI elements,
# must be kept the same along the program version history in the undo buffer
var pnid: int = -1

# For human identification
var title: String

# Flags
var enable: bool = true
var repeat: bool = false

# Enables sequential pnid numbering for easier debugging
const SEQUENTIAL_PNID: bool = true
static var next_pnid: int = 1000


func init_pnid():
	if SEQUENTIAL_PNID:
		pnid = next_pnid
		next_pnid += 1
	else:
		pnid = get_instance_id()


func clone_prog_node_fields_from(node: ProgNode):
	pnid = node.pnid  # Required for consistent UI behavior over undo/redo
	title = node.title
	enable = node.enable
	repeat = node.repeat


func dump_json() -> Variant:
	return {
		"title": title,
		"enable": enable,
		"repeat": repeat,
	}


func load_json(data: Variant):
	title = data["title"]
	enable = data["enable"]
	repeat = data["repeat"]
