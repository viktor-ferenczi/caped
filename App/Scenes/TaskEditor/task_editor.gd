extends MarginContainer
class_name TaskEditor

signal task_changed(task: Task)
signal solution_submitted(task: Task)

@onready var program_tree := $HSplit/ProgramEditor/ProgramTree as ProgramTree
@onready var group_editor := $HSplit/ProgramEditor/GroupEditor as GroupEditor
@onready var rule_editor := $HSplit/ProgramEditor/RuleEditor as RuleEditor
@onready var duplicate_button := $HSplit/ProgramEditor/Buttons/Duplicate
@onready var copy_button := $HSplit/ProgramEditor/Buttons/Copy
@onready var cut_button := $HSplit/ProgramEditor/Buttons/Cut
@onready var paste_button := $HSplit/ProgramEditor/Buttons/Paste
@onready var undo_button := $HSplit/ProgramEditor/Buttons/Undo
@onready var redo_button := $HSplit/ProgramEditor/Buttons/Redo
@onready var collapse_button := $HSplit/ProgramEditor/Buttons/Collapse
@onready var expand_button := $HSplit/ProgramEditor/Buttons/Expand
@onready var save_button := $HSplit/ProgramEditor/Buttons/Save
@onready var load_button := $HSplit/ProgramEditor/Buttons/Load
@onready var node_disabled_indication := $HSplit/Evaluation/VBox2/Scroll/SamplesVBox/NoMatchIndication
@onready var no_match_indication := $HSplit/Evaluation/VBox2/Scroll/SamplesVBox/NoMatchIndication
@onready var evaluation_box := $HSplit/Evaluation as Control
@onready var actual_permutation_stack := $HSplit/Evaluation/VBox/Actual/PermutationStack
@onready var actual_rule_box := $HSplit/Evaluation/VBox/Actual/Rule
@onready var actual_rule_neighborhood := $HSplit/Evaluation/VBox/Actual/Rule/Neighborhood as GridControl
@onready var actual_rule_output := $HSplit/Evaluation/VBox/Actual/Rule/Output as GridControl
@onready var evaluation_iteration_slider := $HSplit/Evaluation/VBox/Iteration/Slider as HSlider
@onready var evaluation_program_complexity := $HSplit/Evaluation/VBox/Iteration/Complexity as Label
@onready var evaluation_scroll := $HSplit/Evaluation/VBox2/Scroll as ScrollContainer
@onready var evaluation_train := $HSplit/Evaluation/VBox2/Scroll/SamplesVBox/TrainSamples as SampleGrid
@onready var evaluation_test := $HSplit/Evaluation/VBox2/Scroll/SamplesVBox/TestSamples as SampleGrid
@onready var submit_button := $HSplit/Evaluation/VBox/Actual/Center/Submit as Button
@onready var sample_selector := $HSplit/Evaluation/VBox2/SampleSelector as SampleSelector

@onready var error_dialog := get_tree().root.get_node("/root/Application/ErrorDialog") as AcceptDialog
@onready var config_dialog := get_tree().root.get_node("/root/Application/ConfigDialog") as CapedConfigDialog
@onready var info_dialog := get_tree().root.get_node("/root/Application/InfoDialog") as Window
@onready var file_dialog := get_tree().root.get_node("/root/Application/FileDialog") as FileDialog

@onready var http_request := $HTTPRequest as HTTPRequest

var task: Task
var task_evaluator: TaskEvaluator
var last_saved_program: Program
var autosave_cooldown_timer := CooldownTimer.create(Application.autosave_period * 1000)
var clipboard_check_timer := CooldownTimer.create(Application.clipboard_check_period)
var file_operation := FileDialogOperation.None

enum FileDialogOperation {
	None,
	Load,
	Save,
}

const scrollbar_width := 32


#region Initialization


func _ready() -> void:
	file_dialog.connect("file_selected", Callable(self, "_on_file_dialog_file_selected"))
	file_dialog.connect("canceled", Callable(self, "_on_file_dialog_canceled"))
	http_request.request_completed.connect(_on_request_completed)


func load_task(_task: Task, downloaded_program: Program) -> void:
	self.task = _task
	
	if task.try_load_program():
		last_saved_program = task.program
		if Application.DEBUG:
			print("Program loaded for task %s" % task.tid)
	
	if task.program == null:
		if task.try_load_example():
			last_saved_program = task.program
			if Application.DEBUG:
				print("Example loaded for task %s" % task.tid)
		
	if task.program == null:
		task.program = Program.create(task.tid)
		
	if downloaded_program != null:
		downloaded_program.root.is_root = false
		downloaded_program.root.collapsed = true
		downloaded_program.root.enabled = false
		task.program.root.children.insert(0, downloaded_program.root)
		
	sample_selector.append_samples(task.train_samples)
	sample_selector.append_samples(task.test_samples)
	sample_selector.set_selected_sample_no_signal(task.train_samples[0])
		
	run_and_reload()
	program_tree.select_node(task.program.root)
	task.save_version()
	
	check_existing_submission()


func run() -> void:
	run_and_reload()
	task.save_version()
	

func run_and_reload() -> void:
	var eval_stopper := Stopper.new("Evaluation")
	task_evaluator = TaskEvaluator.new()
	task_evaluator.evaluate(task)
	if Application.DEBUG:
		eval_stopper.finish()
		
	if task_evaluator.reached_maximum_iteration:
		var message := "Reached the maximum iteration limit of %d" % Application.max_iteration_count
		if Application.DEBUG:
			print("WARNING: %s" % message)
		error_dialog.dialog_text = message + "\n\nThe evaluation results shown are incomplete. But they are useful to find the long loop you need to get rid of.\n\nIf you have a valid case for longer iteration, then please increase the maximum iteration limit in the configuration.\n\nIt may make working with the application very sluggish if your change affects the section of your program which has the long iteration, or anything beforehand."
		error_dialog.popup_centered()
		
	if task.program.solved != task_evaluator.solved:
		task.set_solved(task_evaluator.solved)
		if Application.DEBUG and task.program.solved:
			print("Solved %s" % task.tid)
		task_changed.emit(task)

	submit_button.text = "Submit"
	submit_button.disabled = false
	submit_button.visible = task.program.solved

	program_tree.load_root_group(task.program.root)
	restore_node_selection()
	reload_group_or_rule()


func reload_group_or_rule():
	var node := task.program.get_selected_node()
	
	if node is Group:
		rule_editor.unload()	
		if node.is_root or not node.enabled:
			group_editor.unload()
		else:
			group_editor.load_group(node)
	else:
		group_editor.unload()
		if node.enabled:
			rule_editor.load_rule(node)
		else:
			rule_editor.unload()
	
	update_iteration_slider()
	update_button_availability()
	update_complexity()


func update_complexity():
	if task.program != null and task.program.complexity != 0:
		evaluation_program_complexity.text = "Complexity: %d" % task.program.complexity


func update_iteration_slider():
	var selected_node = task.program.get_selected_node()
	var evaluation_count := task_evaluator.get_max_evaluation_count(selected_node.pnid)
	evaluation_box.set_iteration(evaluation_count, 0)	
	show_iteration()
	

func show_iteration():
	reload_generation()
	update_sizes()
	update_button_availability()


func update_sizes() -> void:
	var width := evaluation_box.size.x - scrollbar_width
	evaluation_train.update_sizes(width)
	evaluation_test.update_sizes(width)


func reload_generation():
	evaluation_train.clear()
	evaluation_test.clear()
	actual_permutation_stack.unload()
	
	var selected_pnid := task.program.selected_pnid
	var max_evaluation_count = task_evaluator.get_max_evaluation_count(selected_pnid)
	
	node_disabled_indication.visible = max_evaluation_count < 0
	no_match_indication.visible = max_evaluation_count == 0
	if max_evaluation_count < 1:
		return
	
	# Find the sample which has the maximum number of iterations
	# FIXME: Eliminate this by letting the player explicitly select the sample to work on.
	var iteration = max(0, int(round(evaluation_iteration_slider.value)))
	var evaluator: SampleEvaluator
	var eval_count: int
	for e in task_evaluator.train_evaluators:
		eval_count = e.get_evaluation_count(selected_pnid)
		if eval_count == max_evaluation_count:
			evaluator = e
			break
	if eval_count == 0:
		for e in task_evaluator.test_evaluators:
			eval_count = e.get_evaluation_count(selected_pnid)
			if eval_count == max_evaluation_count:
				evaluator = e
				break
	if eval_count == 0:
		if Application.DEBUG:
			print('WARNING: This should not happen')
		return
		
	var eval := evaluator.get_evaluation(selected_pnid, iteration)
	actual_permutation_stack.load_permutation_stack(eval.actual_permutation_stack)
	
	var actual_rule := eval.actual_rule
	if actual_rule == null:
		actual_rule_box.modulate.a = 0.0
	else:
		var output_grid := Grid.new(Vector2i.ONE)
		output_grid.fill(actual_rule.output_color, actual_rule.output_marker)
		actual_rule_output.load_grid(output_grid)
		
		var nb = actual_rule.neighborhood
		actual_rule_neighborhood.zoom = max(6, int(round(24 - max(0, nb.size.x - 5) / 2.4)))
		actual_rule_neighborhood.load_grid(nb)
		actual_rule_box.modulate.a = 1.0
	
	evaluation_train.load_evaluations(task_evaluator.train_evaluators, selected_pnid, iteration)
	evaluation_test.load_evaluations(task_evaluator.test_evaluators, selected_pnid, iteration)


func _on_scroll_resized() -> void:
	if is_node_ready():
		update_sizes()


func update_button_availability():
	var root := task.program.root
	var selected_node := task.program.get_selected_node()
	var is_root_selected := selected_node.pnid == task.program.root.pnid
	var is_group_selected := selected_node is Group
	
	cut_button.disabled = is_root_selected
	duplicate_button.disabled = is_root_selected
	# NOTE: The paste button is disabled by periodic monitoring of the clipboard
	
	undo_button.disabled = task.next_version < 2
	redo_button.disabled = task.next_version >= len(task.versions)
	
	collapse_button.disabled = root.has_all_group_in_collapsed_state(true)
	expand_button.disabled = root.has_all_group_in_collapsed_state(false)

	save_button.disabled = not is_group_selected

func restore_node_selection():
	var node := task.program.root.get_node(task.program.selected_pnid)
	program_tree.select_node(node)

#endregion


#region Node operations


func add_new_group(parent: Group) -> void:
	var group := Group.create()
	parent.children.append(group)
	task.program.selected_pnid = group.pnid
	run()


func add_new_group_at(parent: Group, index: int) -> void:
	var group := Group.create()
	parent.children.insert(index, group)
	task.program.selected_pnid = group.pnid
	run()


func add_new_rule(parent: Group) -> void:
	var rule := Rule.create_default()
	parent.children.append(rule)
	task.program.selected_pnid = rule.pnid
	run()


func add_new_rule_at(parent: Group, index: int) -> void:
	var rule := Rule.create_default()
	parent.children.insert(index, rule)
	task.program.selected_pnid = rule.pnid
	run()


func delete_prognode(node: ProgNode) -> void:
	if node == null:
		return
		
	var root := task.program.root
	if is_same(node, root):
		return
	
	var parent := root.find_parent(node)
	if parent == null:
		return
		
	var child_index := parent.children.find(node)
	parent.children.remove_at(child_index)
	
	if root.children.is_empty():
		task.program.selected_pnid = root.pnid
	else:
		if parent.children.is_empty():
			task.program.selected_pnid = parent.pnid
		elif child_index < len(parent.children):
			task.program.selected_pnid = parent.children[child_index].pnid
		else:
			task.program.selected_pnid = parent.children[child_index - 1].pnid
		
	run()


func duplicate_prognode(node: ProgNode) -> void:
	if node == null:
		return
		
	var root := task.program.root
	if is_same(node, root):
		return
	
	var parent := root.find_parent(node)
	if parent == null:
		return
		
	var index := parent.find_child(node)
	var dupe = node.duplicate()
	task.program.selected_pnid = dupe.pnid
	parent.children.insert(index + 1, dupe)
	run()


#endregion

#region Storage


func save_program(cooldown_timer: CooldownTimer = null):
	if task == null or task.program == null:
		return
	
	if cooldown_timer != null:
		if not cooldown_timer.check():
			return
		cooldown_timer.reset()

	if task.save_program():
		if Application.DEBUG:
			print("Program saved for task %s" % task.tid)
		last_saved_program = task.program
		task_changed.emit(task)


#endregion

#region Overrides


@warning_ignore("unused_parameter")
func _process(delta: float) -> void:
	save_program(autosave_cooldown_timer)
	detect_clipboard_content()
	
	
#endregion


#region Signal handlers


func _on_info_pressed() -> void:
	info_dialog.popup_centered()


func _on_program_tree_rule_selected(node: ProgNode) -> void:
	task.program.selected_pnid = node.pnid
	reload_group_or_rule()


@warning_ignore("unused_parameter")
func _on_group_editor_changed(group: Group) -> void:
	run()


@warning_ignore("unused_parameter")
func _on_rule_editor_changed(rule: Rule) -> void:
	run()


func _on_generation_resized() -> void:
	if task == null:
		return
	update_sizes()


func _on_new_group_pressed() -> void:
	var root := task.program.root
	var selected := task.program.get_selected_node()
	if selected is Group:
		add_new_group(selected)
	else:
		var parent := root.find_parent(selected)
		if parent != null:
			assert(parent is Group)
			add_new_group_at(parent, parent.find_child(selected) + 1)


func _on_new_rule_pressed() -> void:
	var root := task.program.root
	var selected := task.program.get_selected_node()
	if selected is Group:
		add_new_rule(selected)
	else:
		var parent := root.find_parent(selected)
		if parent != null:
			assert(parent is Group)
			add_new_rule_at(parent, parent.find_child(selected) + 1)


func _on_duplicate_pressed() -> void:
	var selected_node := task.program.get_selected_node()
	if is_same(selected_node, task.program.root):
		return
	duplicate_prognode(selected_node)


func _on_group_editor_delete(group: Group) -> void:
	delete_prognode(group)


func _on_rule_editor_delete(rule: Rule) -> void:
	delete_prognode(rule)


func _on_undo_pressed() -> void:
	task.undo()
	run_and_reload()


func _on_redo_pressed() -> void:
	task.redo()
	run_and_reload()


func _on_collapse_pressed() -> void:
	program_tree.collapse_all(true)


func _on_expand_pressed() -> void:
	program_tree.collapse_all(false)


func _on_program_tree_program_changed() -> void:
	run()


func _on_program_tree_node_visibility_changed() -> void:
	update_button_availability()


func _on_program_tree_unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed():
		on_program_tree_keypress(event)


func on_program_tree_keypress(event: InputEventKey) -> void:
	var selected_node := task.program.get_selected_node()

	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_Z:
				_on_undo_pressed()
			KEY_Y:
				_on_redo_pressed()

	if not program_tree.has_focus():
		return

	match event.keycode:
		KEY_DELETE:
			delete_prognode(selected_node)
			
	if event.is_command_or_control_pressed():
		match event.keycode:
			KEY_D:
				duplicate_prognode(selected_node)
			KEY_C:
				_on_copy_pressed()
			KEY_X:
				_on_cut_pressed()
			KEY_V:
				_on_paste_pressed()


func _on_iteration_slider_value_changed(_value: float) -> void:
	show_iteration()


func _on_tree_exiting() -> void:
	save_program()


func _on_focus_exited() -> void:
	save_program()


#endregion


#region Clipboard


func _on_copy_pressed() -> void:
	var selected_node := task.program.get_selected_node()
	copy(selected_node)


func _on_cut_pressed() -> void:
	var selected_node := task.program.get_selected_node()
	if is_same(selected_node, task.program.root):
		return
	copy(selected_node)
	delete_prognode(selected_node)
	run()
	

func _on_paste_pressed() -> void:
	var selected_node := task.program.get_selected_node()
	paste(selected_node if selected_node is Group else task.program.root)
	run()


func detect_clipboard_content():
	if OS.get_name() == "Web":
		# It causes issues on Firefox
		return
		
	if not clipboard_check_timer.check():
		return
	clipboard_check_timer.reset()
	
	if DisplayServer.clipboard_has():
		paste_button.disabled = not DisplayServer.clipboard_get().contains("\"CAPED\"")
	else:
		paste_button.disabled = true


func copy(node: ProgNode):
	var data = node.to_json()
	var type = "Group" if node is Group else "Rule"
	Application.add_data_version(data, type)
	var json := JSON.stringify(data, "  ")
	DisplayServer.clipboard_set(json)


func paste(parent: Group, index: int = -1):
	if not DisplayServer.clipboard_has():
		return
	
	var json := DisplayServer.clipboard_get()
	var data = JSON.parse_string(json)
	if data == null:
		return
	
	var type = data.get("type", "")
	if type != "Group" and type != "Rule":
		return
		
	var error := Application.verify_data_version(data, type)
	if error != "":
		print("WARNING: Attempted to paste unsupported data. %s", error)
		return
	
	var node: ProgNode
	match type:
		"Group":
			node = Group.from_json(data)
		"Rule":
			node = Rule.from_json(data)
		
	if index < 0:
		parent.children.append(node)
	else:
		parent.children.insert(index, node)

	task.program.selected_pnid = node.pnid
	run()


#endregion


#region File operations


func _on_load_pressed() -> void:
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = ["*.json"]
	file_operation = FileDialogOperation.Load
	file_dialog.show()


func _on_save_pressed() -> void:
	file_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.filters = ["*.json"]
	file_operation = FileDialogOperation.Save
	file_dialog.show()


func _on_file_dialog_file_selected(path: String) -> void:
	match file_operation:
		FileDialogOperation.Load:
			var json := FileAccess.get_file_as_string(path)
			var data: Variant = JSON.parse_string(json)
			var group := Group.from_json(data)
			task.program.root.children.insert(0, group)
			run()
		FileDialogOperation.Save:
			var group := task.program.get_selected_node() as Group
			var data: Variant = group.to_json()
			var json := JSON.stringify(data, "  ")
			var file := FileAccess.open(path, FileAccess.WRITE)
			file.store_string(json)
			file.close()
	file_operation = FileDialogOperation.None


func _on_file_dialog_canceled() -> void:
	file_operation = FileDialogOperation.None


#endregion


func _on_sample_cell_clicked(grid: Grid, cell_position: Vector2i, mouse_button: int) -> void:
	if mouse_button == 1:
		rule_editor.copied_color = grid.get_color(cell_position)
		rule_editor.copied_marker = grid.get_marker(cell_position)


func _on_submit_pressed() -> void:
	if Application.is_new_player():
		config_dialog.open_for_consent(submit_program)
		return
	submit_program()
	
	
func submit_program():
	var query := {
		"task_id": task.tid,
		"player_hash": Application.player_hash,
		"player_name": Application.player_name,
	}
	
	var qs := HTTPClient.new().query_string_from_dict(query)
	var url := "%s/submit-program?%s" % [Application.api_base_url, qs]
	
	var data: Variant = task.program.to_json()
	Application.add_data_version(data, "Program")
	var json := JSON.stringify(data, "  ")
	
	http_request.cancel_request()
	http_request.request(url, PackedStringArray(), HTTPClient.METHOD_POST, json)


func _on_request_completed(result, response_code, _headers, body):
	var already_submitted := response_code as int == 409
	if already_submitted:
		submit_button.text = "Already\nsubmitted"
		submit_button.disabled = true
		return
	
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		if Application.DEBUG:
			print("WARNING: Submission HTTP request failed [%d]: %s" % [response_code, body.get_string_from_utf8()])
		return
		
	if body.get_string_from_utf8() == "Submitted":
		submit_button.disabled = true
		submit_button.text = "Submitted"
	
	solution_submitted.emit(task)


func check_existing_submission():
	if task.program == null or not task.program.solved:
		return
		
	var query := {
		"task_id": task.tid,
		"program_hash": task.program.checksum(),
	}
	
	var qs := HTTPClient.new().query_string_from_dict(query)
	var url := "%s/check-program?%s" % [Application.api_base_url, qs]
	
	http_request.cancel_request()
	http_request.request(url)
	
