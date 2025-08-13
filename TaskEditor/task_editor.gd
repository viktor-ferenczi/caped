extends MarginContainer
class_name TaskEditor

@onready var program_tree = $HBox/ProgramEditor/ProgramTree
@onready var group_editor = $HBox/ProgramEditor/GroupEditor
@onready var rule_editor = $HBox/ProgramEditor/RuleEditor
@onready var preview_scroll = $HBox/Scroll
@onready var train_preview = $HBox/Scroll/Preview/TrainSamples
@onready var test_preview = $HBox/Scroll/Preview/TestSamples

var task: Task


func reload():
	if run():
		program_tree.load_root_group(task.program.root)
	
	
func run() -> bool:
	if not task.run():
		print("Maximum iteration count exceeded!")
		return false
	return true


func add_new_group(parent: Group) -> void:
	var group = Group.new()
	parent.children.append(group)
	if run():
		program_tree.load_root_group(task.program.root)
		program_tree.select_node(group)


func add_new_group_at(parent: Group, index: int) -> void:
	var group = Group.new()
	parent.children.insert(index, group)
	if run():
		program_tree.load_root_group(task.program.root)
		program_tree.select_node(group)


func add_new_rule(parent: Group) -> void:
	var rule = Rule.create(Vector2i(3, 3))
	parent.children.append(rule)
	if run():
		program_tree.load_root_group(task.program.root)
		program_tree.select_node(rule)


func add_new_rule_at(parent: Group, index: int) -> void:
	var rule = Rule.create(Vector2i(3, 3))
	parent.children.insert(index, rule)
	if run():
		program_tree.load_root_group(task.program.root)
		program_tree.select_node(rule)


func delete_prognode(node: ProgNode) -> void:
	var root = task.program.root
	if node.get_instance_id() == root.get_instance_id():
		return
	
	var parent = root.find_parent(node)
	if parent == null:
		return
		
	parent.children.remove_at(parent.children.find(node))
	reload()


func _on_program_tree_rule_selected(node: ProgNode) -> void:
	if node is Group:
		rule_editor.unload()
		group_editor.load_group(node)
	else:
		group_editor.unload()
		rule_editor.load_rule(node)
	
	var id = node.get_instance_id()
	train_preview.load_samples(task.train_samples, id)
	test_preview.load_samples(task.test_samples, id)
	
	_on_scroll_item_rect_changed()


func _on_group_editor_changed(group: Group) -> void:
	run()
	program_tree.update_selected()
	train_preview.reload_samples()
	test_preview.reload_samples()


func _on_rule_editor_changed(rule: Rule) -> void:
	run()
	program_tree.update_selected()
	train_preview.reload_samples()
	test_preview.reload_samples()


func _on_scroll_item_rect_changed() -> void:
	if not is_node_ready():
		return
	var width = preview_scroll.get_rect().size.x
	train_preview.update_sizes(width)
	test_preview.update_sizes(width)


func _on_new_group_pressed() -> void:
	var selected = program_tree.get_selected_node()
	if selected == null:
		return
		
	if selected is Group:
		add_new_group(selected)
	else:
		var parent = task.program.root.find_parent(selected)
		if parent != null:
			assert(parent is Group)
			add_new_group_at(parent, parent.find_child(selected) + 1)


func _on_new_rule_pressed() -> void:
	var selected = program_tree.get_selected_node()
	if selected == null:
		return
		
	if selected is Group:
		add_new_rule(selected)
	else:
		var parent = task.program.root.find_parent(selected)
		if parent != null:
			assert(parent is Group)
			add_new_rule_at(parent, parent.find_child(selected) + 1)


func _on_program_tree_delete_pressed(node: ProgNode) -> void:
	var parent: Group = task.program.root.find_parent(node)
	if parent == null:
		return
	
	var node_id = node.get_instance_id()
	for i in range(len(parent.children)):
		if parent.children[i].get_instance_id() == node_id:
			parent.children.remove_at(i)
			reload()
			break


func _on_group_editor_delete(group: Group) -> void:
	delete_prognode(group)


func _on_rule_editor_delete(rule: Rule) -> void:
	delete_prognode(rule)
