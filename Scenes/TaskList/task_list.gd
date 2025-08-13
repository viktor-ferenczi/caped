extends MarginContainer
class_name TaskList

signal task_activated(task: Task)

@onready var filter := $VBox/TaskFilter
@onready var task_tree := $VBox/TreeAndPreview/TaskTree
@onready var preview_scroll := $VBox/TreeAndPreview/Scroll
@onready var train_preview := $VBox/TreeAndPreview/Scroll/Preview/Train/Samples
@onready var test_preview := $VBox/TreeAndPreview/Scroll/Preview/Test/Samples


func load_task(task: Task) -> void:
	train_preview.load_samples(task.train_samples)
	test_preview.load_samples(task.test_samples)
	_on_scroll_item_rect_changed()


func refresh_tree():
	task_tree.refresh_tree(filter)


func _ready():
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
	var item = task_tree.get_selected()
	var tid = item.get_metadata(0)
	var task = task_tree.tasks[tid]
	load_task(task)


func _on_scroll_item_rect_changed() -> void:
	if not is_node_ready():
		return
	var width = preview_scroll.get_rect().size.x / 2 - 16
	train_preview.update_sizes(width)
	test_preview.update_sizes(width)
