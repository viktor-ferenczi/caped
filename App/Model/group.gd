extends ProgNode
class_name Group


# Child groups or rules
var children: Array[ProgNode] = []

# Rule permutations
var permutations: Array[Permutation] = []

# Whether this node should be shown collapsed (not presisted)
var collapsed: bool

# Set at runtime to indicate that this is the root node (not persisted)
var is_root: bool


static func create() -> Group:
	var group := Group.new()
	group.init_pnid()
	return group


func clone() -> Group:
	var group := Group.new()
	group.pnid = pnid
	group.clone_prog_node_fields_from(self)
	for child in children:
		group.children.append(child.clone())
	for permutation in permutations:
		group.permutations.append(permutation.clone())
	group.collapsed = collapsed
	group.is_root = is_root
	return group


func duplicate() -> Group:
	var group := Group.new()
	group.init_pnid()
	group.clone_prog_node_fields_from(self)
	for child in children:
		group.children.append(child.duplicate())
	for permutation in permutations:
		group.permutations.append(permutation.duplicate())
	return group


func to_json() -> Variant:
	var data: Variant = dump_json()
	data["type"] = "Group"
	data["children"] = children_to_json()
	data["permutations"] = permutations_to_json()
	return data


static func from_json(data: Variant) -> Group:
	assert(data["type"] == "Group", data["type"])
	var group := Group.new()
	group.init_pnid()
	group.load_json(data)
	group.children_from_json(data["children"])
	group.permutations_from_json(data["permutations"])
	group.collapsed = true
	return group


func children_to_json() -> Variant:
	var data: Array[Variant] = []
	for child in children:
		data.append(child.to_json())
	return data


func children_from_json(children_data: Variant):
	for data in children_data:
		var type: String = data["type"]
		match type:
			"Group":
				children.append(Group.from_json(data))
			"Rule":
				children.append(Rule.from_json(data))
			_:
				assert(false, 'Unknown node type: %s' % type)


func permutations_to_json() -> Variant:
	var data: Array[Variant] = []
	for permutation in permutations:
		data.append(permutation.to_json())
	return data


func permutations_from_json(children_data: Variant):
	for data in children_data:
		permutations.append(Permutation.from_json(data))


### Informational


func child_count() -> int:
	return len(children)


func has_children() -> bool:
	return not children.is_empty()


func find_child(node: ProgNode) -> int:
	return children.find(node)


func get_group(pnid_: int) -> Group:
	var node := get_node(pnid_)
	assert(node is Group)
	return node as Group


func get_rule(pnid_: int) -> Rule:
	var node := get_node(pnid_)
	assert(node is Rule)
	return node as Rule


func get_node(pnid_: int) -> ProgNode:
	var stack: Array[ProgNode] = [self]
	while not stack.is_empty():
		var node: ProgNode = stack.pop_back() as ProgNode
		if node.pnid == pnid_:
			return node
		if node is Group:
			stack.append_array(node.children)
	return null


func find_parent(node: ProgNode) -> Group:
	if is_same(self, node):
		return null

	var stack: Array[ProgNode] = [self]
	while not stack.is_empty():
		var parent: Group = stack.pop_back() as Group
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
		var n: ProgNode = stack.pop_back() as ProgNode
		if is_same(n, node):
			return true
		if n is Group:
			stack.append_array(n.children)
	return false


func has_all_group_in_collapsed_state(collapsed_: bool, ignore_this_group: bool = true) -> bool:
	var stack: Array[ProgNode] = []
	
	if ignore_this_group:
		stack.append_array(children)
	else:
		stack.append(self)
		
	while not stack.is_empty():
		var group: ProgNode = stack.pop_back() as ProgNode
		if group is Group:
			if group.collapsed != collapsed_:
				return false
			stack.append_array(group.children)
			
	return true


### Evaluation


func evaluate(evaluator: SampleEvaluator, grid: Grid) -> Grid:
	if not enabled:
		return grid

	for iteration in range(Application.max_iteration_count + 1):
		var previous := grid
		grid = evaluate_with_permutations(evaluator, grid)
		if not repeat or is_same(grid, previous):
			break
		assert(iteration < Application.max_iteration_count, "Reached maximum iteration limit in group evaluation [2]: %d" % Application.max_iteration_count)

	return grid


func evaluate_with_permutations(evaluator: SampleEvaluator, grid: Grid) -> Grid:
	if permutations.is_empty():
		return evaluate_children(evaluator, grid)
		
	for permutation in permutations:
		evaluator.permutation_stack.push_back(permutation)
		grid = evaluate_children(evaluator, grid)
		evaluator.permutation_stack.pop_back()
		if evaluator.reached_maximum_iteration:
			break

	# Record at least one iteration for each group, even if there are no changes at all.
	# This is to have something to show on the UI for this node.
	if evaluator.get_evaluation_count(pnid) == 0:
			evaluator.record_evaluation(pnid, grid, grid)

	return grid


func evaluate_children(evaluator: SampleEvaluator, grid: Grid) -> Grid:
	var previous = grid

	for child in children:
		grid = child.evaluate(evaluator, grid)
		
	if not is_same(grid, previous):
		evaluator.record_evaluation(pnid, previous, grid)
		
	return grid


func count_colors_and_markers(cc: ComplexityCalculation):
	# NOTE: color2 and marker 2 are intentionally not counted
	for permutation in permutations:
		cc.used_colors[permutation.color1] = true
		cc.used_markers[permutation.marker1] = true
	
	for child in children:
		child.count_colors_and_markers(cc)
	
	
func sum_complexity(cc: ComplexityCalculation) -> float:
	if not enabled:
		return 0.0
		
	var complexity := 1.0 if repeat else 0.0
	
	for permutation in permutations:
		complexity += 3.0
		
		if permutation.color1 != 0xf and permutation.color2 != 0xf:
			complexity += cc.color_complexity
		
		if permutation.marker1 != 0xff and permutation.marker2 != 0xff:
			complexity += cc.marker_complexity
		
		if permutation.orientation != 0:
			complexity += 3.0
	
	for child in children:
		complexity += child.sum_complexity(cc)
		
	return complexity
	
