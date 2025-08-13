extends MarginContainer
class_name TaskListTab

signal task_activated(task: Task)

@onready var task_list = $TaskList


func refresh_tree():
	task_list.refresh_tree()

func _on_task_list_task_activated(task: Task) -> void:
	task_activated.emit(task)
