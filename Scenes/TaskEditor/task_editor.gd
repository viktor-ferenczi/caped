extends MarginContainer
class_name TaskEditor

@onready var program_tree := $HSplit/ProgramEditor/ProgramTree
@onready var group_editor := $HSplit/ProgramEditor/GroupEditor
@onready var rule_editor := $HSplit/ProgramEditor/RuleEditor
@onready var duplicate_button := $HSplit/ProgramEditor/Buttons/Duplicate
@onready var undo_button := $HSplit/ProgramEditor/Buttons/Undo
@onready var redo_button := $HSplit/ProgramEditor/Buttons/Redo
@onready var collapse_button := $HSplit/ProgramEditor/Buttons/Collapse
@onready var expand_button := $HSplit/ProgramEditor/Buttons/Expand
@onready var evaluation_disabled := $HSplit/EvaluationDisabled
@onready var evaluation_box := $HSplit/Evaluation as Control
@onready var evaluation_iteration_slider := $HSplit/Evaluation/Iteration/Slider as HSlider
@onready var evaluation_train := $HSplit/Evaluation/Scroll/VBox/TrainSamples as SampleGrid
@onready var evaluation_test := $HSplit/Evaluation/Scroll/VBox/TestSamples as SampleGrid

var task: Task
var task_evaluator: TaskEvaluator
var last_autosave: int
var last_saved_program: Program


### Initialization


func load_task(_task: Task) -> void:
	self.task = _task
	
	if task.try_load_program():
		if Application.DEBUG:
			print("Program loaded for task %s" % task.tid)
		last_saved_program = task.program
		
	if task.program == null:
		task.program = Program.create()
	
	run_and_reload()
	program_tree.select_node(task.program.root)
	task.save_version()


func run() -> void:
	task.save_version()
	run_and_reload()
	

func run_and_reload() -> void:
	task_evaluator = TaskEvaluator.new()
	task_evaluator.evaluate(task)
	program_tree.load_root_group(task.program.root)
	restore_node_selection()
	reload_group_or_rule()


func reload_group_or_rule():
	var node := task.program.get_selected_node()
	if node is Group:
		rule_editor.unload()	
		if not is_same(node, task.program.root):
			group_editor.load_group(node)
		else:
			group_editor.unload()
	else:
		group_editor.unload()
		rule_editor.load_rule(node)
	
	update_iteration_slider()


func update_iteration_slider():
	var selected_node = task.program.get_selected_node()
	var evaluation_count := task_evaluator.get_max_evaluation_count(selected_node.pnid)
	var iteration = max(0, evaluation_count - 1) if selected_node.repeat else 0
	evaluation_box.set_iteration(evaluation_count, iteration)	
	show_iteration()
	

func show_iteration():
	reload_generation()
	update_sizes()
	update_button_availability()


func reload_generation():
	var selected_pnid := task.program.selected_pnid
	var iteration = int(evaluation_iteration_slider.value)
	var evaluation_count = task_evaluator.get_max_evaluation_count(selected_pnid)
	var evaluated = evaluation_count > 0
	
	evaluation_box.visible = evaluated
	evaluation_disabled.visible = not evaluated
	
	if evaluated:
		evaluation_train.load_evaluations(task_evaluator.train_evaluators, selected_pnid, iteration)
		evaluation_test.load_evaluations(task_evaluator.test_evaluators, selected_pnid, iteration)
	else:
		evaluation_train.clear()
		evaluation_test.clear()


func update_sizes() -> void:
	var width := int(evaluation_box.size.x)
	evaluation_train.update_sizes(width)
	evaluation_test.update_sizes(width)


func update_button_availability():
	var root := task.program.root
	var is_root_selected := task.program.selected_pnid == root.pnid
	
	duplicate_button.disabled = is_root_selected
	
	undo_button.disabled = task.next_version < 2
	redo_button.disabled = task.next_version >= len(task.versions)
	
	collapse_button.disabled = root.has_all_group_in_collapsed_state(true)
	expand_button.disabled = root.has_all_group_in_collapsed_state(false)


func restore_node_selection():
	var node := task.program.root.get_node(task.program.selected_pnid)
	program_tree.select_node(node)


### Node operations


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
		root.children.append(Rule.create_default())
		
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
	parent.children.insert(index + 1, node.duplicate())
	run()


### Storage


func autosave_program():
	if task.program == null:
		return
		
	if is_same(task.program, last_autosave):
		return
		
	@warning_ignore("integer_division")
	var time := Time.get_ticks_msec() / 1000
	if time - last_autosave < Application.autosave_period:
		return
	
	if task.save_program():
		if Application.DEBUG:
			print("Program saved for task %s" % task.tid)
		last_autosave = time
		last_saved_program = task.program


### Overrides


@warning_ignore("unused_parameter")
func _process(delta: float) -> void:
	autosave_program()
	
	
### Signal handlers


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
	match event.keycode:
		KEY_DELETE:
			delete_prognode(selected_node)
		KEY_D:
			if event.is_command_or_control_pressed():
				duplicate_prognode(selected_node)
		KEY_Z:
			if event.is_command_or_control_pressed():
				_on_undo_pressed()
		KEY_Y:
			if event.is_command_or_control_pressed():
				_on_redo_pressed()


func _on_iteration_slider_value_changed(_value: float) -> void:
	show_iteration()


func _on_tree_exiting() -> void:
	task.save_program()


func _on_focus_exited() -> void:
	task.save_program()
