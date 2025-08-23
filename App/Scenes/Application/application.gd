extends MarginContainer
class_name Application

const DEBUG = true
const TRACE = false

const FORMAT_VERSION = "caped-0.1"

@onready var tab_container := $TabContainer as TabContainer
@onready var task_list := $TabContainer/Tasks as TaskList

@onready var task_editor_scene := preload("res://Scenes/TaskEditor/TaskEditor.tscn")
@onready var close_tab_icon := preload("res://Resources/Icons/CloseTabSmall.png")

static var ui_scale: float = 1.0
static var program_dir: String = "user://Programs"
static var autosave_period: int = 10 # s
static var clipboard_check_period: int = 1000 # ms
static var max_iteration_count: int = 65536
static var api_base_url: String = "http://127.0.0.1:5010/api" if DEBUG else "https://caped.ferenczi.eu/api"

static var player_hash: String = "488afbcc1825b177b0a880bac703e40a379edb772e02fc284685d79c80c94ae5" # !!!
static var player_name: String = "Viktor"


static func add_data_version(data: Variant, type: String) -> void:
	data["application"] = "CAPED"
	data["format_version"] = Application.FORMAT_VERSION
	data["type"] = type


static func verify_data_version(data: Variant, type: String) -> String:
	if data.get("application", "") != "CAPED":
		return "Not CAPED JSON data."
	if data.get(	"format_version", "") != Application.FORMAT_VERSION:
		return "Wrong format version. Expected: %s" % Application.FORMAT_VERSION
	if data.get("type", "") != type:
		return "Wrong type. Expected: %s" % type
	return ""


func _ready():
	# FIXME: Make the UI scale configurable
	var screen := DisplayServer.window_get_current_screen()
	var screen_size := get_viewport().get_visible_rect().size if OS.get_name() == "Web" else Vector2(DisplayServer.screen_get_size(screen))
	ui_scale = round(min(screen_size.x / 1920.0, screen_size.y / 1080.0) * 8.0) / 8.0
	if Application.DEBUG:
		print("UI scale: %.3f" % ui_scale)
		
	var root := get_tree().root
	root.content_scale_factor = ui_scale
	
	$InfoDialog.hide()
	$FileDialog.hide()
	$Picker.hide()


func _on_tab_selected(tab: int) -> void:
	if tab == 0 and task_list != null:
		task_list.refresh_tree()


func _on_tab_button_pressed(tab: int) -> void:
	var child = tab_container.get_child(tab)
	if child is TaskEditor:
		child.save_program()
		tab_container.remove_child(child)
		child.queue_free()


func _on_task_list_task_activated(task: Task, downloaded_program: Program) -> void:
	var tab_count := tab_container.get_tab_count()
	for tab_index in range(tab_count):
		var tid: Variant = tab_container.get_tab_metadata(tab_index)
		if tid == task.tid:
			tab_container.current_tab = tab_index
			return
	
	var new_tab := task_editor_scene.instantiate()
	tab_container.add_child(new_tab)
	
	new_tab.connect("task_changed", _on_task_changed)
	new_tab.connect("solution_submitted", _on_solution_submitted)
	
	tab_container.set_tab_button_icon(tab_count, close_tab_icon)
	tab_container.set_tab_title(tab_count, task.tid)
	tab_container.set_tab_metadata(tab_count, task.tid)
	
	if Application.DEBUG:
		print("Loading task: " + task.tid)

	new_tab.load_task(task, downloaded_program)
	tab_container.current_tab = tab_count


func _on_task_changed(task: Task):
	task_list.update_task(task)
	

func _on_solution_submitted(task: Task):
	task_list.update_task(task)
