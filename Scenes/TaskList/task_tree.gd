extends Tree
class_name TaskTree

signal row_count_changed(row_count: int)
signal task_activated(task: Task)

var root_item: TreeItem
var current_source: int = -1
var tasks: Dictionary[String, Task] = {}

const source_filenames: Array[String] = [
	"kaggle_training.caped.json",
	"kaggle_evaluation.caped.json",
	"github_training.caped.json",
	"github_evaluation.caped.json",
]


func _ready():
	set_columns(6)
	set_column_title(0, "Task ID")
	set_column_title(1, "#Train")
	set_column_title(2, "#Test")
	set_column_title(3, "Size")
	set_column_title(4, "Colors")
	set_column_title(5, "Program")
	
	for i in range(columns):
		set_column_title_alignment(i, HORIZONTAL_ALIGNMENT_LEFT)
		
	set_column_custom_minimum_width(0, 100)
	set_column_custom_minimum_width(1, 40)
	set_column_custom_minimum_width(2, 40)
	set_column_custom_minimum_width(3, 60)
	set_column_custom_minimum_width(4, 60)
	set_column_custom_minimum_width(5, 60)
	
	
func clear_tree():
	clear()
	root_item = create_item()
	assert(root_item != null)
	

func add_task_to_tree(task: Task):
	var row := create_item(root_item)
	assert(row != null)
	row.set_metadata(0, task.tid)
	update_task_fields(row, task)
	

func update_task_fields(row: TreeItem, task: Task) -> void:
	row.set_text(0, task.tid)
	row.set_text(1, str(task.get_train_count()))
	row.set_text(2, str(task.get_test_count()))
	row.set_text(3, Task.SizeKind.keys()[task.size_kind])
	row.set_text(4, Task.ColorKind.keys()[task.color_kind])
	row.set_text(5, Task.ProgramKind.keys()[task.program_kind])


func update_task(task: Task) -> void:
	for item in root_item.get_children():
		if item.get_metadata(0) as String == task.tid:
			update_task_fields(item, task)
			break


func load_taskset(filename: String):
	tasks.clear()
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


func refresh_tree(filter: TaskFilter):
	if filter.source_index != current_source:
		current_source = filter.source_index
		load_taskset(source_filenames[current_source])
	
	clear_tree()
	
	var sorted_tasks: Array[Variant] = []
	for task in tasks.values():
		var sort_key: Variant = task.get_sort_tuple()[filter.sort_column - 1]
		sorted_tasks.append([sort_key, task.tid, task])
		
	sorted_tasks.sort()
	
	if filter.sort_reverse:
		sorted_tasks.reverse()
	
	var count := 0
	for t in sorted_tasks:
		var task: Task = t[2]
		
		if task.program == null:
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


func _on_item_activated() -> void:
	var tree_item := get_selected()
	var tid := tree_item.get_metadata(0) as String
	task_activated.emit(tasks[tid])
