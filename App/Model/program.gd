extends Object
class_name Program

var root: Group

# Persisted only for easy loading of the task list UI and later reference
var complexity: int = -1
var solved: bool

# Node selected in the program tree (not presisted)
var selected_pnid: int = -1


static func create(title: String = "") -> Program:
	var program := Program.new()
	program.root = Group.create()
	program.root.title = title
	program.root.is_root = true
	var first_node := Rule.create_default()
	program.root.children.append(first_node)
	program.selected_pnid = first_node.pnid
	return program


func clone():
	var program := Program.new()
	program.root = root.clone()
	program.solved = solved
	program.selected_pnid = selected_pnid
	program.complexity = complexity
	program.solved = solved
	return program


func duplicate():
	var program := Program.new()
	program.root = root.duplicate()
	program.solved = solved
	program.selected_pnid = program.root.pnid
	return program


func to_json() -> Variant:
	return {
		"root": root.to_json(),
		"complexity": complexity,
		"solved": solved,
	}
	

static func from_json(data: Variant) -> Program:
	var error := Application.verify_data_version(data, "Program")
	if error != "":
		print("WARNING: Attempted to load unsupported data as a program. %s", error)
		return
	var program := Program.new()
	program.root = Group.from_json(data["root"])
	program.root.is_root = true
	program.root.collapsed = false
	program.complexity = data.get("complexity", -1)
	program.solved = data.get("solved", false)
	program.selected_pnid = program.root.pnid
	return program


func get_selected_node() -> ProgNode:
	return root.get_node(selected_pnid)


func calculate_complexity() -> void:
	var cc = ComplexityCalculation.new()
	cc.count_colors_and_markers(root)
	complexity = int(ceil(root.sum_complexity(cc)))
	if Application.TRACE:
		print("Complexity: %d" % complexity)


func checksum() -> String:
	var data: Variant = to_json()
	Application.add_data_version(data, "Program")
	var json := JSON.stringify(data, "  ")
	return Utils.checksum_text(json)
