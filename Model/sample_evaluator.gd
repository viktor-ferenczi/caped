extends Node
class_name SampleEvaluator

var sample: Sample
var node_evals: Dictionary[int, Array] = {}  # Dictionary[int, Array[Evaluation]]
var solved: bool


func evaluate(program: Program, sample_: Sample):
	sample = sample_
	var output := program.root.evaluate(self, sample.input)
	solved = output.has_same_colors(sample.output)


func new_evaluation(pnid: int, input: Grid) -> Evaluation:
	var evals: Variant = node_evals.get(pnid)
	if evals == null:
		evals = [] as Array[Evaluation]
		node_evals[pnid] = evals
	
	var eval := Evaluation.new()
	evals.append(eval)

	eval.input = input
	return eval


func get_evaluation_count(pnid: int) -> int:
	if pnid not in node_evals:
		return 0
	return len(node_evals[pnid])


func get_evaluation(pnid: int, iteration: int) -> Evaluation:
	return node_evals[pnid][iteration]
