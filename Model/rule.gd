extends ProgNode
class_name Rule

const MARKER_COUNT = 10 * GraphicsProvider.ATLAS_MARKER_COUNT

# Immutable

# Options
var invert: bool
var wrap_: bool
var single: bool
var resize: int

# Output
var output_color: int = 0xf
var output_marker: int = 0xff

# Neighborhood
var neighborhood: Grid


static func create_default() -> Rule:
	return Rule.create(Vector2i(3, 3))


static func create(size: Vector2i) -> Rule:
	var rule := Rule.new()
	rule.init_pnid()
	rule.neighborhood = Grid.new(size)
	rule.neighborhood.set_flag(size / 2, Grid.Flags.Target)
	return rule


func clone() -> Rule:
	var rule := Rule.new()
	rule.pnid = pnid
	rule.clone_prog_node_fields_from(self)
	rule.invert = invert
	rule.wrap_ = wrap_
	rule.single = single
	rule.resize = resize
	rule.output_color = output_color
	rule.output_marker = output_marker
	rule.neighborhood = neighborhood.clone()
	return rule


func duplicate() -> Rule:
	var rule = clone()
	rule.init_pnid()
	return rule


func to_json() -> Variant:
	var data: Variant = dump_json()
	data["type"] = "Rule"
	data["invert"] = invert
	data["wrap"] = wrap_
	data["single"] = single
	data["resize"] = resize
	data["output_color"] = output_color
	data["output_marker"] = output_marker
	data["neighborhood"] = neighborhood.to_json()
	return data


static func from_json(data: Variant) -> Rule:
	assert(data["type"] == "Rule", data["type"])
	var rule := Rule.new()
	rule.init_pnid()
	rule.load_json(data)
	rule.invert = data["invert"]
	rule.wrap_ = data["wrap"]
	rule.single = data["single"]
	rule.resize = data["resize"]
	rule.output_color = data["output_color"]
	rule.output_marker = data["output_marker"]
	rule.neighborhood = Grid.from_json(data["neighborhood"])
	return rule


func resize_neighborhood(size: Vector2i):
	neighborhood = neighborhood.create_resized_copy(size)


func evaluate(evaluator: SampleEvaluator, grid: Grid) -> Grid:
	if not enable:
		return grid

	# Permutation application clones the rule every time
	# FIXME: Optimize this
	var rule := self
	for permutation in evaluator.permutation_stack:
		rule = permutation.apply(rule)

	return rule.evaluate_with_repeat(evaluator, grid)
	
	
func evaluate_with_repeat(evaluator: SampleEvaluator, grid: Grid) -> Grid:
	for iteration in range(1024):
		var previous := grid
		
		# Having to clone due to the Match flags
		# FIXME: The second argument is the match_flags, it may need
		#        to be handled more optimally than cloning all the time
		var eval := evaluator.new_evaluation(pnid, grid.clone(), self)

		grid = apply(grid, eval.input)
		
		match resize:
			1:
				grid = pad(grid)
			2:
				grid = crop(grid)
		
		if grid.has_same_content(previous):
			grid = previous

		eval.output = grid
		if not repeat or is_same(grid, previous):
			break

	return grid


func apply(input: Grid, match_flags: Grid) -> Grid:
	var output = input.clone()
	
	var matched := false
	var modified := false
	for ty in range(input.size.y):
		if single and matched:
			break
		for tx in range(input.size.x):
			var tp := Vector2i(tx, ty)
			if is_matching(input, tp) != invert:
				matched = true
				match_flags.set_flag(tp, Grid.Flags.Match)
				
				if output_color != 0xf:
					if output.set_color(tp, output_color):
						modified = true
				
				if output_marker == 0xfd:
					if output.set_marker(tp, 0xff):
						modified = true
				elif output_marker != 0xff:
					if output.set_marker(tp, output_marker):
						modified = true
						
				if single:
					break
	
	if not modified:
		return input
		
	return output


func is_matching(grid: Grid, tp: Vector2i) -> bool:
	var h := neighborhood.size / 2
	var gc: int
	var gm: int
	for ny in range(neighborhood.size.y):
		for nx in range(neighborhood.size.x):
			var np := Vector2i(nx, ny)
			var nc := neighborhood.get_color(np)
			var nm := neighborhood.get_marker(np)
			if nc == 0xf and nm == 0xff:
				continue
				
			var gp := tp + np - h
			if wrap_:
				gp = grid.wrap_position(gp)
			
			if wrap_ or grid.is_valid_position(gp):
				gc = grid.get_color(gp)
				gm = grid.get_marker(gp)
			else:
				gc = 0xe
				gm = 0xff
				
			if nc != 0xf and gc != nc:
				return false
				
			if nm == 0xfe and gm != 0xff:
				return false
			elif nm < MARKER_COUNT and gm != nm:
				return false
				
	return true


func has_same_content(other: Rule) -> bool:
	return (
		title == other.title and
		neighborhood.has_same_content(other.neighborhood) and
		output_color == other.output_color and
		output_marker == other.output_marker and
		enable == other.enable and
		repeat == other.repeat and 
		invert == other.invert and
		wrap_ == other.wrap_ and 
		single == other.single and 
		resize == other.resize)


func pad(grid: Grid) -> Grid:
	if grid.size.x > 29 or grid.size.y > 29:
		return grid
	return grid.create_resized_copy(grid.size + Vector2i.ONE * 2, 0xe)
	
	
func crop(grid: Grid) -> Grid:
	while grid.has_empty_frame():
		grid = grid.create_resized_copy(grid.size - Vector2i.ONE * 2)
	return grid
