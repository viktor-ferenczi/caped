extends Tree
class_name ProgramTree

signal rule_selected(node: ProgNode)
signal delete_pressed(node: ProgNode)

@onready var group_enabled_icon = preload("res://Textures/Icons/GroupEnabled.png")
@onready var group_disabled_icon = preload("res://Textures/Icons/GroupDisabled.png")
@onready var rule_enabled_icon = preload("res://Textures/Icons/RuleEnabled.png")
@onready var rule_disabled_icon = preload("res://Textures/Icons/RuleDisabled.png")


func load_root_group(root: Group) -> void:
	clear()
	load_group(null, root)
	select_first()
	
	
func load_group(parent: TreeItem, group: Group) -> void:
	var item = create_item(parent)
	update_group(item, group)
	for child in group.children:
		if child is Group:
			load_group(item, child)
		else:
			load_rule(item, child)


func load_rule(parent: TreeItem, rule: Rule) -> void:
	var item = create_item(parent)
	update_rule(item, rule)


func update_node(item: TreeItem, node: ProgNode) -> void:
	if node is Group:
		update_group(item, node)
	else:
		update_rule(item, node)


func update_group(item: TreeItem, group: Group) -> void:
	item.set_metadata(0, group)
	item.set_text(0, group.title)
	item.set_text(0, str(group.get_instance_id())) # !!!
	if group.enable:
		item.set_icon(0, group_enabled_icon)
	else:
		item.set_icon(0, group_disabled_icon)
	#item.add_button(1, toggle_enable_icon)
	#item.add_button(1, toggle_repeat_icon)
	

func update_rule(item: TreeItem, rule: Rule):
	item.set_metadata(0, rule)
	item.set_text(0, rule.title)
	item.set_text(0, str(rule.get_instance_id())) # !!!
	if rule.enable:
		item.set_icon(0, rule_enabled_icon)
	else:
		item.set_icon(0, rule_disabled_icon)


func update_selected() -> void:
	var item = get_selected()
	if item == null:
		return
		
	var node = item.get_metadata(0)
	if node is Group:
		update_group(item, node)
	else:
		update_rule(item, node)


func select_first() -> void:
	var parent = get_root()
	if parent.get_child_count() == 0:
		return
	var item = parent.get_child(0)
	set_selected(item, 0)


func select_node(node: ProgNode) -> void:
	var item = find_item_by_node(node)
	if item != null:
		set_selected(item, 0)
		
		
func find_item_by_node(node: ProgNode) -> TreeItem:
	var node_id = node.get_instance_id()
	var stack: Array[TreeItem] = [get_root()]
	while not stack.is_empty():
		var parent = stack.pop_back()
		for item in parent.get_children():
			var child_node = item.get_metadata(0) as ProgNode
			if child_node.get_instance_id() == node_id:
				return item
		stack.append_array(parent.get_children())
	return null
	
	
func get_selected_node() -> ProgNode:
	var item = get_selected()
	if item == null:
		return null
	var node = item.get_metadata(0)
	if node is not ProgNode:
		return null
	return node


func notify_rule_selected():
	var item = get_selected()
	var node = item.get_metadata(0)
	rule_selected.emit(node)


func _on_item_selected() -> void:
	notify_rule_selected()


func _on_item_activated() -> void:
	var item = get_selected()
	var node = item.get_metadata(0)
	node.enable = not node.enable
	update_node(item, node)
	notify_rule_selected()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.is_pressed():
		if event.keycode == KEY_DELETE:
			delete_pressed.emit()
