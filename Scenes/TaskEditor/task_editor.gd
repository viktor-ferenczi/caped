extends MarginContainer
class_name TaskEditor

@onready var program_tree := $HBox/ProgramEditor/ProgramTree
@onready var group_editor := $HBox/ProgramEditor/GroupEditor
@onready var rule_editor := $HBox/ProgramEditor/RuleEditor
@onready var preview_scroll := $HBox/Scroll
@onready var train_preview := $HBox/Scroll/Preview/TrainSamples
@onready var test_preview := $HBox/Scroll/Preview/TestSamples
@onready var undo_button := $HBox/ProgramEditor/Buttons/Undo
@onready var redo_button := $HBox/ProgramEditor/Buttons/Redo

var task: Task


func load_task(_task: Task) -> void:
	self.task = _task
	if task.program == null:
		task.program = Program.create()
	program_tree.load_root_group(task.program.root)
	run()


func run() -> void:
	task.run()
	task.save_version()
	program_tree.reload()
	reload_preview()
	update_button_availability()
	
	
func reload_preview():	
	var node = program_tree.get_selected_node()
	if node == null:
		train_preview.clear()
		test_preview.clear()
	else:
		train_preview.load_samples(task.train_samples, node.pnid)
		test_preview.load_samples(task.test_samples, node.pnid)
		
	if not program_tree.has_selected_node():
		program_tree.select_node(task.program.root.children[0])
		

func update_button_availability():
	undo_button.disabled = task.next_version < 2
	redo_button.disabled = task.next_version >= len(task.versions)


func add_new_group(parent: Group) -> void:
	var group = Group.create()
	parent.children.append(group)
	run()
	program_tree.open_node(parent)
	program_tree.select_node(group)


func add_new_group_at(parent: Group, index: int) -> void:
	var group = Group.create()
	parent.children.insert(index, group)
	run()
	program_tree.open_node(parent)
	program_tree.select_node(group)


func add_new_rule(parent: Group) -> void:
	var rule = Rule.create_default()
	parent.children.append(rule)
	run()
	program_tree.open_node(parent)
	program_tree.select_node(rule)


func add_new_rule_at(parent: Group, index: int) -> void:
	var rule = Rule.create_default()
	parent.children.insert(index, rule)
	run()
	program_tree.open_node(parent)
	program_tree.select_node(rule)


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
		program_tree.select_node(parent)
	elif child_index < len(parent.children):
		program_tree.select_node(parent.children[child_index])
	else:
		program_tree.select_node(parent.children[child_index - 1])
		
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
	parent.children.insert(index + 1, node.clone())
	run()


func _on_program_tree_rule_selected(node: ProgNode) -> void:
	if node is Group:
		rule_editor.unload()
		group_editor.load_group(node)
	else:
		group_editor.unload()
		rule_editor.load_rule(node)
	
	train_preview.load_samples(task.train_samples, node.pnid)
	test_preview.load_samples(task.test_samples, node.pnid)
	
	_on_scroll_item_rect_changed()


@warning_ignore("unused_parameter")
func _on_group_editor_changed(group: Group) -> void:
	run()


@warning_ignore("unused_parameter")
func _on_rule_editor_changed(rule: Rule) -> void:
	run()


func _on_scroll_item_rect_changed() -> void:
	var width = preview_scroll.get_rect().size.x
	train_preview.update_sizes(width)
	test_preview.update_sizes(width)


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
	task.run()
	program_tree.load_after_undo_redo(task.program.root)
	reload_preview()
	update_button_availability()


func _on_redo_pressed() -> void:
	task.redo()
	task.run()
	program_tree.load_after_undo_redo(task.program.root)
	reload_preview()
	update_button_availability()


func _on_program_tree_program_changed() -> void:
	run()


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
