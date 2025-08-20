extends MarginContainer
class_name TaskList

signal task_activated(task: Task)

@onready var filter := $VBox/TaskFilter
@onready var task_tree := $VBox/HBox/TaskTree
@onready var preview_scroll := $VBox/HBox/Scroll
@onready var train_preview := $VBox/HBox/Scroll/Preview/Train/Samples
@onready var test_preview := $VBox/HBox/Scroll/Preview/Test/Samples


func load_task(task: Task) -> void:
	preview_scroll.show()
	train_preview.load_samples(task.train_samples)
	test_preview.load_samples(task.test_samples)
	update_preview_sizes()


func update_task(task: Task) -> void:
	task_tree.update_task(task)


func update_preview_sizes() -> void:
	var width: int = int(preview_scroll.size.x / 2) - 16
	train_preview.update_sizes(width)
	test_preview.update_sizes(width)


func refresh_tree():
	task_tree.refresh_tree(filter)


func _ready():
	preview_scroll.hide()
	refresh_tree()


func _on_task_filter_modified() -> void:
	refresh_tree()


func _on_task_tree_row_count_changed(row_count: int) -> void:
	filter.update_count(row_count)


@warning_ignore("unused_parameter")
func _on_task_tree_column_title_clicked(column: int, mouse_button_index: int) -> void:
	filter.set_sort_mode(column, column == filter.sort_column && !filter.sort_reverse)


func _on_task_tree_task_activated(task: Task) -> void:
	task_activated.emit(task)


func _on_task_tree_item_selected() -> void:
	var item: TreeItem = task_tree.get_selected()
	var tid := item.get_metadata(0) as String
	var task: Task = task_tree.tasks[tid]
	load_task(task)


func _on_scroll_resized() -> void:
	update_preview_sizes()
