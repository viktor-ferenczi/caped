extends Node
class_name SampleEvaluator

var sample: Sample
var permutation_stack: Array[Permutation] = []
var node_evals: Dictionary[int, Array] = {}  # Dictionary[int, Array[Evaluation]]
var reached_maximum_iteration: bool
var solved: bool


func evaluate(program: Program, sample_: Sample):
	sample = sample_
	var output := program.root.evaluate(self, sample.input)
	solved = output.has_same_colors(sample.output)


func new_evaluation(pnid: int, input: Grid, actual_rule: Rule = null) -> Evaluation:
	var evals: Variant = node_evals.get(pnid)
	if evals == null:
		evals = [] as Array[Evaluation]
		node_evals[pnid] = evals
	
	if len(evals) >= Application.max_iteration_count:
		reached_maximum_iteration = true
		return null
	
	var eval := Evaluation.new()
	evals.append(eval)

	eval.input = input
	eval.actual_permutation_stack.append_array(permutation_stack)
	eval.actual_rule = actual_rule
	
	return eval


func get_evaluation_count(pnid: int) -> int:
	if pnid not in node_evals:
		return 0
	return len(node_evals[pnid])


func get_evaluation(pnid: int, iteration: int) -> Evaluation:
	return node_evals[pnid][iteration]


func get_the_most_intuitive_iteration_to_show(pnid: int) -> int:
	if pnid not in node_evals:
		# FIXME: It should not happen
		return 0
	
	var evals := node_evals[pnid]
	if len(evals) < 2:
		return 0
		
	var iteration := 0
	var first_permutation_stack := ""	
	for i in range(len(evals)):
		var eval := evals[i] as Evaluation
		var psdj := JSON.stringify(eval.get_actual_permutation_stack_data())
		if i == 0:
			first_permutation_stack = psdj
		elif psdj != first_permutation_stack:
			break
		iteration = i
	
	return iteration
