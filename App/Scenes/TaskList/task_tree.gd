extends Tree
class_name TaskTree

signal row_count_changed(row_count: int)
signal task_activated(task: Task)

var first_load = true
var root_item: TreeItem
var current_source: int = -1
var taskset_filename: String
var tasks: Dictionary[String, Task] = {}
var items: Dictionary[String, TreeItem] = {}
var best_program_complexities: Dictionary[String, int] = {}
var best_complexity_refresh_cooldown := CooldownTimer.create(900 * 1000)

@onready var http_request := $HTTPRequest as HTTPRequest

const SOURCE_FILENAMES: Array[String] = [
	"kaggle_training.caped.json",
	"kaggle_evaluation.caped.json",
	#"github_training.caped.json",
	#"github_evaluation.caped.json",
]

const COLUMNS = [
	# Title, MinSize, Expand, Align
	["Task ID", 100, false, HORIZONTAL_ALIGNMENT_LEFT],
	["Train", 20, false, HORIZONTAL_ALIGNMENT_CENTER],
	["Test", 20, false, HORIZONTAL_ALIGNMENT_CENTER],
	["Size", 60, false, HORIZONTAL_ALIGNMENT_LEFT],
	["Colors", 60, false, HORIZONTAL_ALIGNMENT_LEFT],
	["Program", 60, false, HORIZONTAL_ALIGNMENT_LEFT],
	["Cplx", 60, false, HORIZONTAL_ALIGNMENT_RIGHT],
	["Best", 60, false, HORIZONTAL_ALIGNMENT_RIGHT],
]


func _ready() -> void:
	columns = len(COLUMNS)
	for c in range(columns):
		set_column_title(c, COLUMNS[c][0])
		set_column_custom_minimum_width(c, COLUMNS[c][1])
		set_column_expand(c, COLUMNS[c][2])
		set_column_title_alignment(c, COLUMNS[c][3])

	http_request.request_completed.connect(_on_request_completed)
	download_best_complexities()


func _process(_delta: float) -> void:
	if best_complexity_refresh_cooldown.check():
		best_complexity_refresh_cooldown.reset()
		download_best_complexities()
		

func clear_tree():
	clear()
	root_item = create_item()
	assert(root_item != null)
	

func add_task_to_tree(task: Task):
	var row := create_item(root_item)
	assert(row != null)
	row.set_metadata(0, task.tid)
	update_task_fields(row, task)
	items[task.tid] = row
	

func update_task_fields(row: TreeItem, task: Task) -> void:
	row.set_text(0, task.tid)
	row.set_text(1, str(task.get_train_count()))
	row.set_text(2, str(task.get_test_count()))
	row.set_text(3, Task.SizeKind.keys()[task.size_kind])
	row.set_text(4, Task.ColorKind.keys()[task.color_kind])
	row.set_text(5, Task.ProgramKind.keys()[task.program_kind])
	row.set_text(6, str(task.program.complexity) if task.program != null and task.program.complexity >= 0 else "")
	
	for c in range(columns):
		row.set_text_alignment(c, get_column_title_alignment(c))


func update_task(task: Task) -> void:
	for item in root_item.get_children():
		if item.get_metadata(0) as String == task.tid:
			update_task_fields(item, task)
			break

func select_task(tid: String) -> void:
	for item in root_item.get_children():
		if item.get_metadata(0) as String == tid:
			set_selected(item, 0)
			break


func load_taskset(filename: String):
	tasks.clear()
	
	taskset_filename = filename
	var text := FileAccess.get_file_as_string("res://Resources/Data/TaskSets/" + filename)
	var data: Dictionary = JSON.parse_string(text)
	
	for task_data in data["tasks"]:
		
		# FIXME: Finalize once the regular ARC AGI 2 JSON file is supported
		#var error := Application.verify_data_version(task_data, "TaskSet")
		#if error != "":
		#	print('WARNING: Attempted to load unsupported data as a task. %s' % error)
		#	continue
		
		var task := Task.from_json(task_data)
		tasks[task.tid] = task


func download_best_complexities():
	http_request.cancel_request()
	http_request.request("%s/best-program-complexities" % Application.api_base_url)


func _on_request_completed(result, response_code, _headers, body):
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		return
		
	var json := body.get_string_from_utf8() as String
	var data: Variant = JSON.parse_string(json)
	if data == null:
		if Application.DEBUG:
			print("Failed to parse best program complexity JSON:\n\n" + json)
		return

	best_program_complexities.clear()
	
	for k in data:
		best_program_complexities[k as String] = data[k] as int
		
	show_best_complexities()


func show_best_complexities():
	for task_id in best_program_complexities:
		var best_complexity = best_program_complexities[task_id]
		
		var task := tasks.get(task_id) as Task
		if task != null:
			task.best_complexity = best_complexity
		
		var item := items.get(task_id) as TreeItem
		if item != null:
			item.set_text(7, str(best_complexity))
	

func refresh_tree(filter: TaskFilter):
	if filter.source_index != current_source:
		current_source = filter.source_index
		load_taskset(SOURCE_FILENAMES[current_source])
	
	clear_tree()
	items.clear()
	
	if tasks.is_empty():
		return
	
	var sorted_tasks: Array[Variant] = []
	for task in tasks.values():
		var sort_key: Variant = task.get_sort_tuple()[filter.sort_column]
		sorted_tasks.append([sort_key, task.tid, task])
		
	sorted_tasks.sort()
	
	if filter.sort_reverse:
		sorted_tasks.reverse()
	
	var count := 0
	for t in sorted_tasks:
		var task: Task = t[2]
		
		task.program = null
		
		if task.try_load_program():
			if Application.TRACE:
				print("Task list: Loaded program for task %s" % task.tid)
		
		if task.program == null:
			if task.try_load_example():
				if Application.TRACE:
					print("Task list: Loaded example for task %s" % task.tid)
		
		if filter.is_task_visible(task):
			add_task_to_tree(task)
			count += 1
		
	row_count_changed.emit(count)
	
	if first_load:
		select_task(sorted_tasks[0][2].tid)
		first_load = false
		
	show_best_complexities()
	best_complexity_refresh_cooldown.reset()


func _on_item_activated() -> void:
	var tree_item := get_selected()
	var tid := tree_item.get_metadata(0) as String
	task_activated.emit(tasks[tid])


func run_tests() -> void:
	print('Testing on the example programs in %s mode:' % ("DEBUG" if Application.DEBUG else "RELEASE"))
	
	var tids: Array[String] = []
	for task: Task in tasks.values():
		if task.program != null and task.has_example():
			tids.push_back(task.tid)
		
	tids.sort()
	var count = len(tids)
	
	var failed_task = null
	var complexities_good := true
	var total_duration := 0
	for tid in tids:
		var task := tasks[tid]
		if not task.try_load_example():
			assert(false, "Impossible")
			
		var program := task.program
		var stored_complexity = program.complexity
		program.calculate_complexity()
		if program.complexity != stored_complexity:
			print("- %s: ERROR: Failed to recalculate complexity" % task.tid)
			complexities_good = false
			
		Rule.cache.clear()
		
		var started := Time.get_ticks_msec()
		var task_evaluator := TaskEvaluator.new()
		task_evaluator.evaluate(task)
		var finished := Time.get_ticks_msec()
		var duration := finished - started
		total_duration += duration
	
		if task_evaluator.solved:
			var ic := task_evaluator.get_total_iteration_count()
			print("- %s: PASSED in %5dms, %4.3fms/iteration, %6d iterations" % [task.tid, duration, float(duration) / ic, ic])
		else:
			print("- %s: FAILED" % task.tid)
			failed_task = task
			
	print("%d tasks in %dms" % [count, total_duration])
	print("%d ms/task" % (total_duration / max(1, count)))
		
	if failed_task == null:
		if complexities_good:
			print('PASSED')
		else:
			print('FAILED: Complexity calculation is wrong')

	load_taskset(taskset_filename)
