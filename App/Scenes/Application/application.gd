extends MarginContainer
class_name Application

const FORMAT_VERSION = "caped-0.1"
const config_path := "user://caped.cfg"
const player_hash_salt := "$CAPED$"
const desktop_app_download_url: String = "https://caped.ferenczi.eu/download/"

static var DEBUG = OS.is_debug_build()
static var TRACE = DEBUG and false
static var CONNECT_TO_ONLINE_SERVER_IN_DEBUG = false #true

static var config := ConfigFile.new()
static var ui_scale_override: float
static var autosave_period: int
static var max_iteration_count: int
static var max_undo_buffer_size: int
static var player_name: String
static var player_id: String

static var show_welcome_dialog: bool = true
static var ui_scale: float = -1.0
static var player_hash: String = "INVALID"
static var clipboard_check_period: int = 2 # s
static var program_dir: String = "user://Programs"
static var api_base_url: String = "https://caped.ferenczi.eu/api" if CONNECT_TO_ONLINE_SERVER_IN_DEBUG or not DEBUG else "http://127.0.0.1:5010"
static var max_rule_application_cache_size: int = (32 if OS.get_name() == "Web" else 256) * 0x100000

@onready var tab_container := $TabContainer as TabContainer
@onready var task_list := $TabContainer/Tasks as TaskList

@onready var task_editor_scene := preload("res://Scenes/TaskEditor/TaskEditor.tscn")
@onready var close_tab_icon := preload("res://Resources/Icons/CloseTabSmall.png")


func _init() -> void:
	var cfg := Application.config
	var first_run := not FileAccess.file_exists(config_path)
	
	if not first_run:
		cfg.load(config_path)
		
	Application.load_config_and_ensure_defaults(cfg)

	if first_run:
		Application.save_config()


static func is_new_player() -> bool:
	return player_id == ""


static func load_config_and_ensure_defaults(cfg: ConfigFile):
	show_welcome_dialog = cfg.get_value("general", "show_welcome_dialog", true)
	ui_scale_override = cfg.get_value("display", "ui_scale_override", 0.0)
	autosave_period = cfg.get_value("storage", "autosave_period", 10)
	max_iteration_count = cfg.get_value("evaluation", "max_iteration_count", 1024)
	max_undo_buffer_size = cfg.get_value("editing", "max_undo_buffer_size", 100)
	player_name = cfg.get_value("submission", "player_name", "")
	set_player_id(cfg.get_value("submission", "player_id", ""))
	
	
static func set_player_id(player_id_: String) -> void:
	player_id = player_id_
	player_hash = Utils.checksum_text(player_hash_salt + player_id)


static func save_config():
	var cfg := Application.config
	cfg.set_value("general", "show_welcome_dialog", Application.show_welcome_dialog)
	cfg.set_value("display", "ui_scale_override", Application.ui_scale_override)
	cfg.set_value("storage", "autosave_period", Application.autosave_period)
	cfg.set_value("evaluation", "max_iteration_count", Application.max_iteration_count)
	cfg.set_value("editing", "max_undo_buffer_size", Application.max_undo_buffer_size)
	cfg.set_value("submission", "player_name", Application.player_name)
	cfg.set_value("submission", "player_id", Application.player_id)
	cfg.save(config_path)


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
	if Application.ui_scale_override > 0.49:
		Application.ui_scale = Application.ui_scale_override
	else:
		var screen := DisplayServer.window_get_current_screen()
		var screen_size := get_viewport().get_visible_rect().size if OS.get_name() == "Web" else Vector2(DisplayServer.screen_get_size(screen))
		Application.ui_scale = round(min(screen_size.x / 1920.0, screen_size.y / 1080.0) * 8.0) / 8.0

	var root := get_tree().root
	root.content_scale_factor = Application.ui_scale
	if Application.DEBUG:
		print("UI scale: %.3f" % ui_scale)
	
	$WelcomeDialog.hide()
	$ConfigDialog.hide()
	$InfoDialog.hide()
	$FileDialog.hide()
	$Picker.hide()
	
	call_deferred("welcome")
	
	
func welcome():
	if Application.show_welcome_dialog:
		$WelcomeDialog.popup_centered()
		

func _on_tab_selected(tab: int) -> void:
	if tab == 0 and task_list != null:
		task_list.refresh_tree()


func _on_tab_button_pressed(tab: int) -> void:
	var child = tab_container.get_child(tab)
	if child is TaskEditor:
		child.save_program()		
		task_list.update_task(child.task)
		child.hide()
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
	task_list.refresh_best_complexities()
