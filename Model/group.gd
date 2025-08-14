extends ProgNode
class_name Group


# Child groups or rules
var children: Array[ProgNode] = []

# Collapsed UI tree node state is persisted for undo/redo and intuitive behavior
var ui_collapsed: bool = false


static func create() -> Group:
	var group = Group.new()
	group.init_pnid()
	return group


func clone() -> Group:
	var group := Group.new()
	group.pnid = pnid
	group.clone_prog_node_fields_from(self)
	for child in children:
		group.children.append(child.clone())
	group.ui_collapsed = ui_collapsed
	return group


func duplicate() -> Group:
	var group := Group.new()
	group.init_pnid()
	group.clone_prog_node_fields_from(self)
	for child in children:
		group.children.append(child.duplicate())
	group.ui_collapsed = ui_collapsed
	return group


func to_json() -> Variant:
	var data = dump_json()
	data["type"] = "group"
	data["children"] = children_to_json()
	data["ui_collapsed"] = ui_collapsed
	return data


static func from_json(data: Variant) -> Group:
	assert(data["type"] == "group", data["type"])
	var group = Group.new()
	group.init_pnid()
	group.load_json(data)
	group.read_children_from_json(data["children"])
	group.ui_collapsed = data["ui_collapsed"]
	return group


func children_to_json() -> Variant:
	var data: Array[Variant] = []
	for child in children:
		data.append(child.to_json())
	return data


func read_children_from_json(data: Variant):
	for child_data in data["children"]:
		var kind = child_data["kind"]
		match kind:
			"group":
				children.append(Group.from_json(child_data))
			"rule":
				children.append(Rule.from_json(child_data))
			_:
				print('WARNING: Fixing invalid kind of group child: %s' % kind)


### Accessors


func child_count() -> int:
	return len(children)


func has_children() -> bool:
	return not children.is_empty()


func find_child(node: ProgNode) -> int:
	return children.find(node)


func get_group(pnid: int) -> Group:
	var node = get_node(pnid)
	assert(node is Group)
	return node as Group


func get_rule(pnid: int) -> Rule:
	var node = get_node(pnid)
	assert(node is Rule)
	return node as Rule


func get_node(pnid: int) -> ProgNode:
	var stack: Array[ProgNode] = [self]
	while not stack.is_empty():
		var parent = stack.pop_back()
		if parent.pnid == pnid:
			return parent
		if parent is Group:
			stack.append_array(parent.children)
	return null


func find_parent(node: ProgNode) -> Group:
	if is_same(self, node):
		return null

	var stack: Array[ProgNode] = [self]
	while not stack.is_empty():
		var parent = stack.pop_back()
		if parent is not Group:
			continue
		for child in parent.children:
			if is_same(child, node):
				return parent
		stack.append_array(parent.children)

	return null


func contains_node_at_any_depth(node: ProgNode) -> bool:
	var stack: Array[ProgNode] = [self]
	while not stack.is_empty():
		var parent = stack.pop_back()
		if is_same(parent, node):
			return true
		if parent is Group:
			stack.append_array(parent.children)
	return false


### Evaluation


func run(sample: Sample, state: State):
	if not enable:
		state.output = state.input
		return

	var grid = state.input
	for i in range(1024):
		var previous = grid

		grid = run_children(sample, grid)
		if grid == null:
			break

		if not repeat:
			state.output = grid
			return

		if grid.has_same_content(previous):
			state.output = previous
			return


func run_children(sample: Sample, grid: Grid) -> Grid:
	for child in children:
		if not child.enable:
			return grid
		
		var child_state = State.new()
		sample.states[child.pnid] = child_state

		child_state.input = grid
		if child is Group:
			child.run(sample, child_state)
		else:
			child.run(child_state)

		grid = child_state.output
		if grid == null:
			break

	return grid
