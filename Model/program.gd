extends Object
class_name Program

var root: Group = null
var worked: bool = false


func clone(keep_rt_id: bool = false):
	var program = Program.new()
	program.root = root.clone(keep_rt_id)
	program.worked = worked
	return program


func to_json() -> Variant:
	return {
		"root": root.to_json(),
		"worked": worked,
	}


static func from_json(data: Variant) -> Program:
	var program = Program.new()
	
	if data != null:
		program.rules.clear()
		program.root = Group.from_json(data["root"])
		program.worked = data["worked"]
	else:
		program.root = Group.new()
		program.root.title = "Root"
		
	program.ensure_initial_rule()
	return program


func ensure_initial_rule():
	if root.children.is_empty():
		root.children.append(Rule.create(Vector2i(3, 3)))


func run(sample: Sample) -> void:
	worked = false
	sample.states.clear()
	
	var state = State.new()
	sample.states[root.rt_id] = state
	
	state.input = sample.input
	root.run(sample, state)
	
	worked = state.output.has_same_colors(sample.output)
