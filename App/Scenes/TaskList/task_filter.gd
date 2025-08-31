extends HBoxContainer
class_name TaskFilter

signal modified()

var source_index: int = 0

var size_kind: Task.SizeKind = Task.SizeKind.Any
var color_kind: Task.ColorKind = Task.ColorKind.Any
var program_kind: Task.ProgramKind = Task.ProgramKind.Any

var sort_column: int
var sort_reverse: bool

@onready var row_count_label := $RowCount
@onready var test_button := $Test

func _ready() -> void:
	test_button.visible = Application.DEBUG

func is_task_visible(task: Task) -> bool:
	if size_kind != 0 and size_kind != task.size_kind:
		return false
	if color_kind != 0 and color_kind != task.color_kind:
		return false
	if program_kind != 0 and program_kind != task.program_kind:
		return false
	return true
	
func update_count(row_count: int):
	row_count_label.text = str(row_count)

func _on_source_selector_item_selected(index: int) -> void:
	source_index = index
	modified.emit()

func _on_size_kind_selector_item_selected(index: int) -> void:
	size_kind = index as Task.SizeKind
	modified.emit()

func _on_color_kind_selector_item_selected(index: int) -> void:
	color_kind = index as Task.ColorKind
	modified.emit()
	
func _on_program_kind_selector_item_selected(index: int) -> void:
	program_kind = index as Task.ProgramKind
	modified.emit()

func set_sort_mode(column: int, reverse: bool):
	sort_column = column
	sort_reverse = reverse
	modified.emit()
