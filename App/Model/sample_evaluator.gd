extends Node
class_name SampleEvaluator

var sample: Sample
var permutation_stack: Array[Permutation] = []
var node_evals: Dictionary[int, Array] = {}  # Dictionary[int, Array[Evaluation]]
var iteration_count: int
var reached_maximum_iteration: bool
var solved: bool


func evaluate(program: Program, sample_: Sample):
	sample = sample_
	var output := program.root.evaluate(self, sample.input)
	solved = output.has_same_colors(sample.output)
	

func register_node_evaluation(pnid: int):
	if pnid not in node_evals:
		node_evals[pnid] = []
	
	
func record_evaluation_details(pnid: int, input: Grid, output: Grid, actual_rule: Rule = null):
	var evals = node_evals[pnid] as Array[Evaluation]
	if len(evals) >= Application.max_iteration_count:
		reached_maximum_iteration = true
		return null
	
	var eval := Evaluation.new()
	evals.append(eval)

	eval.input = input
	eval.output = output
	
	eval.actual_permutation_stack.append_array(permutation_stack)
	eval.actual_rule = actual_rule


func get_evaluation_count(pnid: int) -> int:
	if pnid not in node_evals:
		return -1
	return len(node_evals[pnid])


func get_evaluation(pnid: int, iteration: int) -> Evaluation:
	return node_evals[pnid][iteration] as Evaluation
