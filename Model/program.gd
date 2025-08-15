extends Object
class_name Program

var root: Group

# Node selected in the program tree (not presisted)
var selected_pnid: int = -1


static func create() -> Program:
	var program := Program.new()
	program.root = Group.create()
	program.root.title = "Program"
	program.root.children.append(Rule.create_default())
	program.selected_pnid = program.root.pnid
	return program


func clone():
	var program := Program.new()
	program.root = root.clone()
	program.selected_pnid = selected_pnid
	return program


func duplicate():
	var program := Program.new()
	program.root = root.duplicate()
	program.selected_pnid = program.root.pnid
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
	
	var program := Program.new()
	program.root = Group.from_json(data["root"])
	program.selected_pnid = program.root.pnid
	return program


### Informational


func get_selected_node() -> ProgNode:
	return root.get_node(selected_pnid)
