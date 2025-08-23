extends MarginContainer
class_name TaskList

signal task_activated(task: Task)

@onready var filter := $VBox/TaskFilter
@onready var task_tree := $VBox/HBox/TaskTree as TaskTree
@onready var preview_scroll := $VBox/HBox/Scroll as ScrollContainer
@onready var train_box := $VBox/HBox/Scroll/Preview/Train
@onready var train_preview := $VBox/HBox/Scroll/Preview/Train/Samples as SampleGrid
@onready var test_vsplit := $VBox/HBox/Scroll/Preview/Test
@onready var leaderboard := $VBox/HBox/Scroll/Preview/Test/Leaderboard as Leaderboard
@onready var test_preview := $VBox/HBox/Scroll/Preview/Test/VBox/Samples as SampleGrid

@onready var info_dialog := get_tree().root.get_node("/root/Application/InfoDialog") as Window

const separator_plus_scrollbar_width := 24 + 24


func load_task(task: Task) -> void:
	preview_scroll.show()
	train_preview.load_samples(task.train_samples)
	test_preview.load_samples(task.test_samples)
	call_deferred("update_preview_sizes")
	call_deferred("load_leaderboard", task.tid)
	
	
func load_leaderboard(tid: String):
	test_vsplit.split_offset = -test_vsplit.size.y
	leaderboard.load_task(tid)


func update_preview_sizes() -> void:
	if not is_node_ready():
		return
	train_preview.update_sizes(train_box.size.x - separator_plus_scrollbar_width)
	test_preview.update_sizes(test_vsplit.size.x - separator_plus_scrollbar_width)


func update_task(task: Task) -> void:
	task_tree.update_task(task)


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


func _on_train_resized() -> void:
	if is_node_ready():
		train_preview.update_sizes(train_box.size.x - separator_plus_scrollbar_width)


func _on_test_resized() -> void:
	if is_node_ready():
		test_preview.update_sizes(test_vsplit.size.x - separator_plus_scrollbar_width)


func _on_info_pressed() -> void:
	info_dialog.popup_centered()


func _on_open_task_pressed() -> void:
	task_tree._on_item_activated()
