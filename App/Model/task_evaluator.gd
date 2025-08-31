extends Node
class_name TaskEvaluator

var task: Task
var program: Program
var train_evaluators: Array[SampleEvaluator] = []
var test_evaluators: Array[SampleEvaluator] = []
var reached_maximum_iteration: bool
var solved: bool


func evaluate(task_: Task):
	task = task_
	program = task.program
	program.calculate_complexity()
	solved = true
	train_evaluators = evaluate_samples(task.train_samples)
	test_evaluators = evaluate_samples(task.test_samples)


func evaluate_samples(samples: Array[Sample]) -> Array[SampleEvaluator]:
	var evaluators: Array[SampleEvaluator] = []
	for sample in samples:
		var sa := SampleEvaluator.new()
		sa.evaluate(program, sample)
		evaluators.append(sa)
		if sa.reached_maximum_iteration:
			reached_maximum_iteration = true
		if not sa.solved:
			solved = false
	return evaluators


func get_max_evaluation_count(pnid: int) -> int:
	var max_count := -1
	for sample_evaluator in train_evaluators:
		max_count = max(max_count, sample_evaluator.get_evaluation_count(pnid)) as int
	return max_count


func find_sample_evaluator_by_sample(sample: Sample) -> SampleEvaluator:
	for evaluator in train_evaluators:
		if is_same(evaluator.sample, sample):
			return evaluator
			
	for evaluator in test_evaluators:
		if is_same(evaluator.sample, sample):
			return evaluator
			
	return null


func get_total_iteration_count() -> int:
	var ic := 0
	for se in train_evaluators:
		ic += se.iteration_count
	for se in test_evaluators:
		ic += se.iteration_count
	return ic
