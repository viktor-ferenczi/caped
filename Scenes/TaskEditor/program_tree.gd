extends Tree
class_name ProgramTree

signal program_changed()
signal rule_selected(node: ProgNode)
signal unhandled_key_input(event: InputEvent)

@onready var group_enabled_icon := preload("res://Resources/Icons/GroupEnabled.png")
@onready var group_disabled_icon := preload("res://Resources/Icons/GroupDisabled.png")
@onready var rule_enabled_icon := preload("res://Resources/Icons/RuleEnabled.png")
@onready var rule_disabled_icon := preload("res://Resources/Icons/RuleDisabled.png")


var root: Group
var collapsed: Dictionary[int, bool]


func load_root_group(root_group: Group) -> void:
	clear()
	collapsed.clear()
	self.root = root_group
	load_group(null, root)
	
	
func load_after_undo_redo(root_group: Group):
	self.root = root_group
	reload()
	
	
func reload() -> void:
	var selected_node_rt_id = get_selected_node_rt_id()
	clear()
	load_group(null, root)
	select_node_by_rt_id(selected_node_rt_id)


func get_selected_node_rt_id() -> int:
	var node = get_selected_node()
	if node == null:
		return 0
	return node.rt_id
	
	
func select_node_by_rt_id(rt_id: int) -> void:
	var node = root.find_node_by_rt_id(rt_id)
	if node == null:
		return
	select_node(node)


func load_group(parent: TreeItem, group: Group) -> void:
	var item = create_item(parent)
	item.set_metadata(0, group)
	
	item.collapsed = collapsed.get_or_add(group.rt_id, false)
	# FIXME: Items are never removed from the collapsed dictionary
	
	update_group(item, group)
	
	for child in group.children:
		if child is Group:
			load_group(item, child)
		else:
			load_rule(item, child)


func load_rule(parent: TreeItem, rule: Rule) -> void:
	var item = create_item(parent)
	item.set_metadata(0, rule)	
	update_rule(item, rule)


func update_group(item: TreeItem, group: Group) -> void:
	item.set_text(0, group.title)
	item.set_text(0, str(group.rt_id)) # !!!
	if group.enable:
		item.set_icon(0, group_enabled_icon)
	else:
		item.set_icon(0, group_disabled_icon)
	#item.add_button(1, toggle_enable_icon)
	#item.add_button(1, toggle_repeat_icon)


func update_rule(item: TreeItem, rule: Rule):
	item.set_text(0, rule.title)
	item.set_text(0, str(rule.rt_id)) # !!!
	if rule.enable:
		item.set_icon(0, rule_enabled_icon)
	else:
		item.set_icon(0, rule_disabled_icon)


func update_node(node: ProgNode) -> void:
	var item = find_item_by_node(node)
	if item == null:
		return
		
	if node is Group:
		update_group(item, node)
	else:
		update_rule(item, node)


func get_selected_node() -> ProgNode:
	var item = get_selected()
	if item == null:
		return null
	return item.get_metadata(0) as ProgNode


func has_selected_node() -> bool:
	var item = get_selected()
	if item == null:
		return false
	return item.get_metadata(0) is ProgNode


func select_node(node: ProgNode) -> void:
	var item = find_item_by_node(node)
	if item != null:
		set_selected(item, 0)


func find_item_by_node(node_to_find: ProgNode) -> TreeItem:
	var stack: Array[TreeItem] = [get_root()]
	while not stack.is_empty():
		var parent = stack.pop_back()
		for item in parent.get_children():
			var child_node = item.get_metadata(0) as ProgNode
			if is_same(child_node, node_to_find):
				return item
		stack.append_array(parent.get_children())
	return null
	
	
func notify_rule_selected():
	var node = get_selected_node()
	rule_selected.emit(node)


func open_node(node: ProgNode) -> void:
	var item = find_item_by_node(node)
	if item != null:
		collapsed[node.rt_id] = false
		item.collapsed = false


func _get_drag_data(at_position: Vector2) -> Variant:
	var item = get_item_at_position(at_position)
	if item == null:
		return null
	var preview = Button.new()
	preview.icon = item.get_icon(0)
	set_drag_preview(preview)
	return item


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if data is not TreeItem:
		return false
	var dragged_node = data.get_metadata(0) as ProgNode
		
	var over_item = get_item_at_position(at_position)
	if over_item == null:
		over_item = get_root()
	
	var over_node = over_item.get_metadata(0) as ProgNode
	if over_node == null:
		return false
		
	if dragged_node is Group:
		if dragged_node.contains_node_at_any_depth(over_node):
			return false
		
	return true


func _drop_data(at_position: Vector2, data: Variant) -> void:
	if data is not TreeItem:
		return
	var dragged_node = data.get_metadata(0) as ProgNode
		
	var over_item = get_item_at_position(at_position)
	if over_item == null:
		over_item = get_root()
		
	var over_node = over_item.get_metadata(0) as ProgNode
	if over_node == null:
		return
		
	var from_parent = root.find_parent(dragged_node)
	if from_parent == null:
		return

	var from_index = from_parent.find_child(dragged_node)

	if over_node is Group:
		from_parent.children.remove_at(from_index)
		over_node.children.append(dragged_node)
		program_changed.emit()
		return
		
	var to_parent = root.find_parent(over_node)
	if to_parent == null:
		return

	var to_index = to_parent.find_child(over_node)
	from_parent.children.remove_at(from_index)
	to_parent.children.insert(to_index, dragged_node)
	program_changed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	unhandled_key_input.emit(event)


func _on_item_selected() -> void:
	notify_rule_selected()


func _on_item_activated() -> void:
	var node = get_selected_node()
	if node == null:
		return
	node.enable = not node.enable
	update_node(node)
	notify_rule_selected()


func _on_item_collapsed(item: TreeItem) -> void:
	var node = item.get_metadata(0)
	if node is Group:
		collapsed[node.rt_id] = item.collapsed
