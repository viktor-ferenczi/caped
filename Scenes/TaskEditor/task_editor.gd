extends MarginContainer
class_name TaskEditor

@onready var program_tree := $HBox/ProgramEditor/ProgramTree
@onready var group_editor := $HBox/ProgramEditor/GroupEditor
@onready var rule_editor := $HBox/ProgramEditor/RuleEditor
@onready var generation := $HBox/Generation
@onready var generation_disabled := $HBox/Disabled
@onready var generation_train := $HBox/Generation/VBox/TrainSamples
@onready var generation_test := $HBox/Generation/VBox/TestSamples
@onready var undo_button := $HBox/ProgramEditor/Buttons/Undo
@onready var redo_button := $HBox/ProgramEditor/Buttons/Redo
@onready var collapse_button := $HBox/ProgramEditor/Buttons/Collapse
@onready var expand_button := $HBox/ProgramEditor/Buttons/Expand

var task: Task
var last_autosave: int = 0
var last_saved_program: Program = null


### Initialization


func load_task(_task: Task) -> void:
	self.task = _task
	if task.try_load_program():
		print('Program loaded')
		last_saved_program = task.program
	if task.program == null:
		task.program = Program.create()
	run_and_reload()
	select_first_node()
	task.save_version()


func run() -> void:
	task.save_version()
	run_and_reload()
	

func run_and_reload() -> void:
	task.run()
	program_tree.load_root_group(task.program.root)
	restore_node_selection()
	reload_group_or_rule()
	reload_generation()
	update_button_availability()


func reload_group_or_rule():
	var node = program_tree.get_selected_node()
	if node is Group:
		rule_editor.unload()		
		if not is_same(node, task.program.root):
			group_editor.load_group(node)
		else:
			group_editor.unload()
	else:
		group_editor.unload()
		rule_editor.load_rule(node)
	reload_generation()

	
func reload_generation():	
	var node = program_tree.get_selected_node()
	var evaluated = task.has_evaluated(node)
	generation.visible = evaluated
	generation_disabled.visible = not evaluated
	if evaluated:
		generation_train.load_samples(task.train_samples, node.pnid)
		generation_test.load_samples(task.test_samples, node.pnid)
	else:
		generation_train.clear()
		generation_test.clear()
	update_sizes()


func update_sizes() -> void:
	var width = generation.get_rect().size.x
	generation_train.update_sizes(width)
	generation_test.update_sizes(width)


func update_button_availability():
	undo_button.disabled = task.next_version < 2
	redo_button.disabled = task.next_version >= len(task.versions)
	collapse_button.disabled = task.program.root.has_all_group_in_collapsed_state(true)
	expand_button.disabled = task.program.root.has_all_group_in_collapsed_state(false)


func select_first_node():
	var node = program_tree.get_selected_node()
	var root = task.program.root
	if is_same(node, root) and root.has_children():
		program_tree.select_node(root.children[0])


func restore_node_selection():
	var node = task.program.root.get_node(task.program.ui_selection)
	program_tree.select_node(node)


### Node operations


func add_new_group(parent: Group) -> void:
	var group = Group.create()
	parent.children.append(group)
	task.program.ui_selection = group.pnid
	run()


func add_new_group_at(parent: Group, index: int) -> void:
	var group = Group.create()
	parent.children.insert(index, group)
	task.program.ui_selection = group.pnid
	run()


func add_new_rule(parent: Group) -> void:
	var rule = Rule.create_default()
	parent.children.append(rule)
	task.program.ui_selection = rule.pnid
	run()


func add_new_rule_at(parent: Group, index: int) -> void:
	var rule = Rule.create_default()
	parent.children.insert(index, rule)
	task.program.ui_selection = rule.pnid
	run()


func delete_prognode(node: ProgNode) -> void:
	if node == null:
		return
		
	var root = task.program.root
	if is_same(node, root):
		return
	
	var parent = root.find_parent(node)
	if parent == null:
		return
		
	var child_index = parent.children.find(node)
	parent.children.remove_at(child_index)
	
	if root.children.is_empty():
		root.children.append(Rule.create_default())
		
	if parent.children.is_empty():
		task.program.ui_selection = parent.pnid
	elif child_index < len(parent.children):
		task.program.ui_selection = parent.children[child_index].pnid
	else:
		task.program.ui_selection = parent.children[child_index - 1].pnid
		
	run()


func duplicate_prognode(node: ProgNode) -> void:
	if node == null:
		return
		
	var root = task.program.root
	if is_same(node, root):
		return
	
	var parent = root.find_parent(node)
	if parent == null:
		return
		
	var index = parent.find_child(node)
	parent.children.insert(index + 1, node.duplicate())
	run()


### Storage


func autosave_program():
	if task.program == null:
		return
		
	if is_same(task.program, last_autosave):
		return
		
	var time = Time.get_ticks_msec() / 1000
	if time - last_autosave < Application.autosave_period:
		return
	
	if task.save_program():
		print('Saved program')
		last_autosave = time
		last_saved_program = task.program


### Overrides


func _process(delta: float) -> void:
	autosave_program()
	
	
### Signal handlers


func _on_program_tree_rule_selected(node: ProgNode) -> void:
	task.program.ui_selection = node.pnid
	reload_group_or_rule()


@warning_ignore("unused_parameter")
func _on_group_editor_changed(group: Group) -> void:
	run()


@warning_ignore("unused_parameter")
func _on_rule_editor_changed(rule: Rule) -> void:
	run()


func _on_generation_item_rect_changed() -> void:
	update_sizes()


func _on_new_group_pressed() -> void:
	var root = task.program.root
	var selected = program_tree.get_selected_node()
	if selected == null:
		add_new_group(root)
		return
		
	if selected is Group:
		add_new_group(selected)
	else:
		var parent = root.find_parent(selected)
		if parent != null:
			assert(parent is Group)
			add_new_group_at(parent, parent.find_child(selected) + 1)


func _on_new_rule_pressed() -> void:
	var root = task.program.root
	var selected = program_tree.get_selected_node()
	if selected == null:
		add_new_rule(root)
		return
		
	if selected is Group:
		add_new_rule(selected)
	else:
		var parent = root.find_parent(selected)
		if parent != null:
			assert(parent is Group)
			add_new_rule_at(parent, parent.find_child(selected) + 1)


func _on_duplicate_pressed() -> void:
	var selected_node = program_tree.get_selected_node()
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
	var selected_node = program_tree.get_selected_node()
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


func _on_tree_exiting() -> void:
	task.save_program()
