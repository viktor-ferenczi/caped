extends ProgNode
class_name Group


# Child groups or rules
var children: Array[ProgNode] = []


func clone(keep_rt_id: bool = false) -> Group:
	var group = Group.new()
	if keep_rt_id:
		group.rt_id = rt_id
	for child in children:
		group.children.append(child.clone(keep_rt_id))
	group.enable = enable
	group.repeat = repeat
	return group
	

func to_json() -> Variant:
	var children_data: Array[Variant] = []
	for child in children:
		children_data.append(child.to_json())
		
	return {
		"kind": "group",
		"title": title,
		"children": children_data,
		"enable": enable,
		"repeat": repeat,
	}


static func from_json(data: Variant) -> Group:
	assert(data["kind"] == "group", data["kind"])
	
	var group = Group.new()
	group.title = data["title"]
	
	for child_data in data["children"]:
		var kind = child_data["kind"]
		match kind:
			"group":
				group.children.append(Group.from_json(child_data))
			"rule":
				group.children.append(Rule.from_json(child_data))
			_:
				print('WARNING: Fixing invalid kind of group child: %s' % kind)
		
	return group


func run(sample: Sample, state: State):
	if not enable:
		state.output = state.input
		return
	
	state.output = null
	
	var current = state.input
	for i in range(1024):
		var previous = current
		
		current = run_children(sample, current)
		if current == null:
			break
			
		if not repeat:
			state.output = current
			return
			
		if current.has_same_content(previous):
			state.output = previous
			return


func run_children(sample: Sample, current: Grid) -> Grid:
	for child in children:
		var child_state = State.new()
		sample.states[child.rt_id] = child_state
		
		child_state.input = current
		if child is Group:
			child.run(sample, child_state)
		else:
			child.run(child_state)
		
		current = child_state.output
		if current == null:
			break
			
	return current


func find_child(node: ProgNode) -> int:
	for i in range(len(children)):
		if is_same(children[i], node):
			return i
	return -1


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


func find_node_by_rt_id(rt_id: int) -> ProgNode:
	var stack: Array[ProgNode] = [self]
	while not stack.is_empty():
		var parent = stack.pop_back()
		if parent.rt_id == rt_id:
			return parent
		if parent is Group:
			stack.append_array(parent.children)
	return null
