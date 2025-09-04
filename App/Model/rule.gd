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


func to_json(with_neighborhood: bool = true) -> Variant:
	var data: Variant = dump_json()
	data["type"] = "Rule"
	data["invert"] = invert
	data["wrap"] = wrap_
	data["single"] = single
	data["resize"] = resize
	data["output_color"] = output_color
	data["output_marker"] = output_marker
	if with_neighborhood:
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


func evaluation_checksum() -> String:
	var data: Variant = to_json(false)
	data.erase("title")
	return neighborhood.checksum(data)


func resize_neighborhood(size: Vector2i):
	neighborhood = neighborhood.create_resized_copy(size)


func evaluate(evaluator: SampleEvaluator, grid: Grid) -> Grid:
	if not enabled:
		return grid

	evaluator.register_node_evaluation(pnid)

	# Permutations are applied in-place, hence the cloning
	var rule := self.clone()
	for permutation in evaluator.permutation_stack:
		permutation.apply(rule)

	return rule.evaluate_with_repeat(evaluator, grid)
	
	
func evaluate_with_repeat(evaluator: SampleEvaluator, grid: Grid) -> Grid:
	# Optimization: Collecting the constrained rule cells only once
	var constraints := get_constraints()
	
	for iteration in range(Application.max_iteration_count + 1):
		evaluator.iteration_count += 1
		
		var previous := grid
		var result = apply_with_cache(grid, constraints)
		
		if result.modified:
			grid = result.output

		# Record the first evaluation of a rule when the player has already
		# filled in some of the neighborhood, but the output is still empty.
		# It displays the first match of the rule, even if it has no effect yet.
		# This change makes for a much less confusing UI for new players.
		var first_eval = result.matched and not constraints.is_empty() and evaluator.node_evals[pnid].is_empty()
		
		if first_eval or result.modified:
			var input_with_match_flags = result.match_flags if result.matched else previous
			evaluator.record_evaluation_details(pnid, input_with_match_flags, grid, self)
			if evaluator.reached_maximum_iteration:
				break

		if not repeat or grid.has_same_content(previous):
			break
			
		assert(iteration < Application.max_iteration_count, "Reached maximum iteration limit in rule evaluation [2]: %d" % Application.max_iteration_count)

	return grid


# Optimization: Caching rule applications
func apply_with_cache(input: Grid, constraints: Array[Vector4i]) -> ApplyResult:
	var result: ApplyResult
	
	# The constraints depend only on the rule, therefore not considered in the cache key
	var cache_key := cache.format_key(self, input)
	var cached := cache.lookup(cache_key)
	if cached != null:
		result = ApplyResult.new()
		result.modified = cached.modified
		result.output = cached.output if cached.modified else input
		result.matched = cached.matched
		result.match_flags = cached.match_flags if cached.matched else input
		return result
		
	result = apply(input, constraints)
	# NOTE: Results are not supposed to be mutated after this point
	
	cache.store(cache_key, result)
	return result


func apply(input: Grid, constraints: Array[Vector4i]) -> ApplyResult:
	var may_match = broad_input_check(input, constraints)
	if not may_match and resize == 0:
		return ApplyResult.new()
	
	var output = input.clone()
	var match_flags = input.clone()
	
	var matched := false
	var modified := false
	if may_match:
		for ty in range(input.size.y):
			if single and matched:
				break
			for tx in range(input.size.x):
				var tp := Vector2i(tx, ty)
				if is_matching(constraints, input, tp) != invert:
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
	
	match resize:
		1:
			var pad_output := pad(output)
			if not is_same(pad_output, output):
				output = pad_output
				modified = true
		2:
			var crop_output := crop(output)
			if not is_same(crop_output, output):
				output = crop_output
				modified = true
	
	var result := ApplyResult.new()
	result.modified = modified
	if modified:
		result.output = output
	result.matched = matched
	if matched:
		result.match_flags = match_flags
	return result


func get_constraints() -> Array[Vector4i]:
	var constraints: Array[Vector4i] = []
	var cells := neighborhood.cells
	var w := neighborhood.size.x
	for y in range(neighborhood.size.y):
		for x in range(w):
			var p:= cells.get_pixel(x, y)
			if p.r8 == 0xf and p.g8 == 0xff:
				continue
			constraints.append(Vector4i(x, y, p.r8, p.g8))
	return constraints
	

func broad_input_check(input: Grid, constraints: Array[Vector4i]) -> bool:
	if invert or constraints.is_empty():
		return true
	
	var input_colors: Array[bool] = []
	input_colors.resize(16)
	
	var input_markers: Array[bool] = []
	input_markers.resize(256)

	# The rule can always match outside the grid
	input_colors[0xe] = true
	input_markers[0xfe] = true

	var sz := input.size
	var cells := input.cells
	for y in range(sz.y):
		for x in range(sz.x):
			var p := cells.get_pixel(x, y)
			input_colors[p.r8 & 15] = true
			input_markers[p.g8] = true
	
	for c in constraints:
		if c.z != 15 and not input_colors[c.z & 15]:
			return false
		if c.w != 255 and not input_markers[c.w]:
			return false
		
	return true


func is_matching(constraints: Array[Vector4i], grid: Grid, tp: Vector2i) -> bool:
	var h := neighborhood.size / 2
	var gc: int
	var gm: int
	for co in constraints:
		var np := Vector2i(co.x, co.y)
		var nc := co.z
		var nm := co.w
			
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
		enabled == other.enabled and
		repeat == other.repeat and 
		invert == other.invert and
		wrap_ == other.wrap_ and 
		single == other.single and 
		resize == other.resize)


func pad(grid: Grid) -> Grid:
	var sz := Vector2i(grid.size)
	var offset : =Vector2i.ZERO
	
	if sz.x < 32 and not grid.has_empty_left_edge():
		sz.x += 1
		offset.x += 1
		
	if sz.x < 32 and not grid.has_empty_right_edge():
		sz.x += 1

	if sz.y < 32 and not grid.has_empty_top_edge():
		sz.y += 1
		offset.y += 1
		
	if sz.y < 32 and not grid.has_empty_bottom_edge():
		sz.y += 1

	if sz == grid.size:
		return grid

	return grid.create_resized_copy(sz, offset, 0xe)
	
	
func crop(grid: Grid) -> Grid:
	var sz := Vector2i(grid.size)
	var offset : =Vector2i.ZERO
	
	if sz.x > 1 and grid.has_empty_left_edge():
		sz.x -= 1
		offset.x -= 1
		
	if sz.x > 1 and grid.has_empty_right_edge():
		sz.x -= 1

	if sz.y > 1 and grid.has_empty_top_edge():
		sz.y -= 1
		offset.y -= 1
		
	if sz.y > 1 and grid.has_empty_bottom_edge():
		sz.y -= 1

	if sz == grid.size:
		return grid

	return grid.create_resized_copy(sz, offset, 0xe)


#region Optimization: Caching rule applications


# The in-memory size of a typical instance is at most 7.4kB
class ApplyResult:
	var modified: bool
	var output: Grid  # Set only if modified
	var matched: bool
	var match_flags: Grid  # Set only if matched
	var size: int  # In-memory size in bytes, set on storing into the cache


class ApplicationCache:
	var cache: Dictionary[String, ApplyResult] = {}
	var cache_size: int
	var rng = RandomNumberGenerator.new()
	
	func format_key(rule: Rule, input: Grid) -> String:
		return rule.evaluation_checksum() + input.checksum()
	
	func lookup(key: String) -> ApplyResult:
		return cache.get(key)
		
	func clear() -> void:
		cache.clear()
		cache_size = 0
		
	func store(key: String, result: ApplyResult):
		if cache_size > Application.max_rule_application_cache_size:
			cleanup()
		
		var size := 256
		if result.matched:
			size += result.match_flags.get_memory_size()
		if result.modified:
			size += result.output.get_memory_size()
		result.size = size
		
		cache[key] = result
		cache_size += size
		
		if Application.TRACE:
			@warning_ignore("integer_division")
			print("Evaluation cache: %d items, %d MB, avg %d B/item" % [len(cache), cache_size >> 20, cache_size / max(1, len(cache))])

	func cleanup():
		if Application.DEBUG:
			print("Evaluation cache before cleanup:")
			@warning_ignore("integer_division")
			print("- Before: %d items, %d MB, avg %d B/item" % [len(cache), cache_size >> 20, cache_size / max(1, len(cache))])
		
		cache_size = 0
		for k in cache.keys().duplicate():
			if (rng.randi() & 1) != 0:
				cache.erase(k)
			else:
				cache_size += cache[k].size
				
		if Application.DEBUG:
			@warning_ignore("integer_division")
			print("- After: %d items, %d MB, avg %d B/item" % [len(cache), cache_size >> 20, cache_size / max(1, len(cache))])
	
static var cache: ApplicationCache = ApplicationCache.new()

#endregion


func count_colors_and_markers(cc: ComplexityCalculation):
	if not enabled:
		return
		
	if output_color != 0xf:
		cc.used_colors[output_color] = true
	
	if output_marker != 0xff:
		cc.used_markers[output_marker if output_marker != 0xfd else 0xfe] = true
	
	var sz := neighborhood.size
	for y in range(sz.y):
		for x in range(sz.x):
			var p := Vector2i(x, y)
			cc.used_colors[neighborhood.get_color(p)] = true
			cc.used_markers[neighborhood.get_marker(p)] = true
	
	
func sum_complexity(cc: ComplexityCalculation) -> float:
	if not enabled:
		return 0.0
	
	# Rule options and neighborhood size
	var complexity := cc.rule_base_complexity
	
	# Output cell (we expect it to be used all the time)
	complexity += cc.cell_complexity
	
	# Cell complexity
	var sz := neighborhood.size
	complexity += sz.x * sz.y * cc.cell_complexity
	
	return complexity


func find_previous_node(search_pnid: int, previous_pnid: int = -1) -> int:
	return previous_pnid if pnid == search_pnid else -1
