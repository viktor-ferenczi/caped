extends Tree
class_name ProgramTree

signal program_changed()
signal node_visibility_changed()
signal rule_selected(node: ProgNode)
signal unhandled_key_input(event: InputEvent)

@onready var group_enabled_icon := preload("res://Resources/Icons/GroupEnabled.png")
@onready var group_disabled_icon := preload("res://Resources/Icons/GroupDisabled.png")
@onready var rule_enabled_icon := preload("res://Resources/Icons/RuleEnabled.png")
@onready var rule_disabled_icon := preload("res://Resources/Icons/RuleDisabled.png")
@onready var rule_repeat_icon := preload("res://Resources/Icons/Repeat.png")
@onready var rule_single_icon := preload("res://Resources/Icons/Single.png")
@onready var rule_pad_icon := preload("res://Resources/Icons/Pad.png")
@onready var rule_crop_icon := preload("res://Resources/Icons/Crop.png")


var root: Group = null
var items: Dictionary[int, TreeItem] = {}
var can_collapse_group: bool = false
var can_expand_group: bool = false


### Initialization


func _ready() -> void:
	for i in range(columns):
		set_column_expand(i, i == 0)


func load_root_group(root_group: Group) -> void:
	clear()
	items.clear()
	self.root = root_group
	load_group(null, root, true)


func load_group(parent: TreeItem, group: Group, enabled: bool) -> int:
	var item := create_item(parent)
	items[group.pnid] = item
	
	item.collapsed = group.ui_collapsed
	item.set_metadata(0, group)
	item.set_text(0, group.title)
	
	if group.enable:
		item.set_icon(0, group_enabled_icon)
	else:
		item.set_icon(0, group_disabled_icon)

	if group.repeat:
		item.set_icon(4, rule_repeat_icon)

	var rule_count := 0
	for child in group.children:
		if child is Group:
			rule_count += load_group(item, child, enabled and group.enable)
		else:
			load_rule(item, child)
			if child.enable:
				rule_count += 1
	
	if not enabled or not group.enable:
		return 0
	
	if rule_count != 0:
		item.set_text(0, "%s (%d)" % [group.title, rule_count])
		
	return rule_count


func load_rule(parent: TreeItem, rule: Rule) -> void:
	var item := create_item(parent)
	items[rule.pnid] = item
	
	item.set_metadata(0, rule)	
	item.set_text(0, rule.title)
	
	if rule.enable:
		item.set_icon(0, rule_enabled_icon)
	else:
		item.set_icon(0, rule_disabled_icon)

	if rule.crop:
		item.set_icon(1, rule_crop_icon)
	
	if rule.pad:
		item.set_icon(2, rule_pad_icon)
	
	if rule.single:
		item.set_icon(3, rule_single_icon)
		
	if rule.repeat:
		item.set_icon(4, rule_repeat_icon)

	var image = GridControl.get_cell_image(24, rule.output_color, rule.output_marker, true)
	var texture := ImageTexture.create_from_image(image)
	item.set_icon(5, texture)
	

### Selection


func get_selected_node() -> ProgNode:
	var item = get_selected()
	return item.get_metadata(0) as ProgNode


func select_node(node: ProgNode) -> void:
	var item = items[node.pnid]
	set_selected(item, 0)
	
	var parent = item.get_parent()
	if parent != null and parent.collapsed:
		parent.collapsed = false


func notify_rule_selected():
	var node = get_selected_node()
	rule_selected.emit(node)


### Group collapse


func collapse_all(collapsed: bool):
	for item in items.values():
		var node = item.get_metadata(0) as ProgNode
		if node is Group and not is_same(node, root):
			node.ui_collapsed = collapsed
			item.collapsed = collapsed


func collapse(group: Group, collapsed: bool) -> void:
	group.ui_collapsed = collapsed
	items[group.pnid].collapsed = collapsed


### Signal handlers


func _on_item_collapsed(item: TreeItem) -> void:
	var group = item.get_metadata(0) as Group
	if group == null:
		# It caused a crash while randomly clicking on the tree
		return
	group.ui_collapsed = item.collapsed
	node_visibility_changed.emit()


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
		collapse(over_node, false)
		program_changed.emit()
		return
		
	var to_parent = root.find_parent(over_node)
	if to_parent == null:
		return

	var to_index = to_parent.find_child(over_node)
	from_parent.children.remove_at(from_index)
	to_parent.children.insert(to_index, dragged_node)
	collapse(to_parent, false)
	program_changed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	unhandled_key_input.emit(event)


func _on_item_selected() -> void:
	notify_rule_selected()


func _on_item_activated() -> void:
	var item = get_selected()
	item.collapsed = not item.collapsed
