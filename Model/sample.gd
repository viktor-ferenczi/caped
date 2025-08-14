extends Object
class_name Sample

var input: Grid
var output: Grid

# Intermediate grid states by node pnid,
# regenerated on running the program (not saved)
var states: Dictionary[int, State] = {}


func to_json() -> Variant:
	return {
		"input": input.to_json(),
		"output": output.to_json(),
	}


static func from_json(data: Variant) -> Sample:
	var sample := Sample.new()
	sample.input = Grid.from_json(data["input"])
	sample.output = Grid.from_json(data["output"])
	return sample


func is_solved() -> bool:
	return states[0].output.has_same_colors(output)
