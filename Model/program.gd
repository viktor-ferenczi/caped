extends Object
class_name Program

var root: Group = null

# Tree node selection state persisted only in-memory for 
# intuitive UI behavior on undo/redo
var ui_selection: int = -1


static func create() -> Program:
	var program = Program.new()
	program.root = Group.create()
	program.root.title = "Program"
	program.root.children.append(Rule.create_default())
	program.ui_selection = program.root.pnid
	return program


func clone():
	var program = Program.new()
	program.root = root.clone()
	program.ui_selection = ui_selection
	return program


func duplicate():
	var program = Program.new()
	program.root = root.duplicate()
	program.ui_selection = program.root.pnid
	return program


func to_json() -> Variant:
	return {
		"application": "CAPED",
		"format_version": Application.FORMAT_VERSION,
		"type": "Program",
		"root": root.to_json(),
	}


static func from_json(data: Variant) -> Program:
	assert(data["application"] == "CAPED", "Not CAPED JSON data")
	assert(data[	"format_version"] == Application.FORMAT_VERSION, "Unsupported format version %s, current format version is %d" % [data[	"format_version"], Application.FORMAT_VERSION])
	assert(data["type"] == "Program", "Not a program")
	
	var program = Program.new()
	program.root = Group.from_json(data["root"])
	program.ui_selection = program.root.pnid
	return program


func run(sample: Sample) -> void:
	sample.states.clear()
	
	var state = State.new()
	sample.states[root.pnid] = state
	
	state.input = sample.input
	root.run(sample, state)
