extends Node
class_name TaskEvaluator

var task: Task
var program: Program
var train_evaluators: Array[SampleEvaluator] = []
var test_evaluators: Array[SampleEvaluator] = []
var solved: bool


func evaluate(task_: Task):
	task = task_
	program = task.program
	solved = true
	train_evaluators = evaluate_samples(task.train_samples)
	test_evaluators = evaluate_samples(task.test_samples)


func evaluate_samples(samples: Array[Sample]) -> Array[SampleEvaluator]:
	var evaluators: Array[SampleEvaluator] = []
	for sample in samples:
		var sa := SampleEvaluator.new()
		sa.evaluate(program, sample)
		evaluators.append(sa)
		solved = solved and sa.solved
	return evaluators


func get_max_evaluation_count(pnid: int) -> int:
	var max_count := 0
	for sample_evaluator in train_evaluators:
		max_count = max(max_count, sample_evaluator.get_evaluation_count(pnid)) as int
	return max_count
