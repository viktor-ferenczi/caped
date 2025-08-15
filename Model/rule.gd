extends ProgNode
class_name Rule

# Immutable

# Flags
var pad: bool = false
var crop: bool = false
var wrap_: bool = false
var single: bool = false
var invert: bool = false

# Output
var output_color: int = 0xf
var output_marker: int = 0xff

# Neighborhood
var neighborhood: Grid


static func create_default() -> Rule:
	return Rule.create(Vector2i(3, 3))


static func create(size: Vector2i) -> Rule:
	var rule = Rule.new()
	rule.init_pnid()
	rule.neighborhood = Grid.create(size)
	rule.neighborhood.fill(0xf, 0xff, 0)
	rule.neighborhood.set_flag(size / 2, Grid.Flags.Target)
	return rule


func clone() -> Rule:
	var rule = Rule.new()
	rule.pnid = pnid
	rule.clone_prog_node_fields_from(self)
	rule.pad = pad
	rule.crop = crop
	rule.wrap_ = wrap_
	rule.single = single
	rule.invert = invert
	rule.output_color = output_color
	rule.output_marker = output_marker
	rule.neighborhood = neighborhood.clone()
	return rule


func duplicate() -> Rule:
	var rule = clone()
	rule.init_pnid()
	return rule


func to_json() -> Variant:
	var data = dump_json()
	data["type"] = "Rule"
	data["pad"] = pad
	data["crop"] = crop
	data["wrap"] = wrap_
	data["single"] = single
	data["invert"] = invert
	data["output_color"] = output_color
	data["output_marker"] = output_marker
	data["neighborhood"] = neighborhood.to_json()
	return data


static func from_json(data: Variant) -> Rule:
	assert(data["type"] == "Rule", data["type"])
	var rule = Rule.new()
	rule.init_pnid()
	rule.load_json(data)
	rule.pad = data["pad"]
	rule.crop = data["crop"]
	rule.wrap_ = data["wrap"]
	rule.single = data["single"]
	rule.invert = data["invert"]
	rule.output_color = data["output_color"]
	rule.output_marker = data["output_marker"]
	rule.neighborhood = Grid.from_json(data["neighborhood"])
	return rule


func run(state: State):
	if not enable or can_have_no_effect():
		state.output = state.input
		return

	# Match markers will be written into the input grid,
	# therefore it needs to be clone to prevent showing
	# the match highlighting on the previous output
	var markers = state.input.clone()
	var grid = state.input

	for i in range(1024):
		var previous = grid
		
		grid = apply(grid, markers)
		
		if not repeat:
			state.input = markers
			state.output = grid
			return
		
		if grid.has_same_content(previous):
			state.input = markers
			state.output = previous
			return


func apply(input: Grid, markers: Grid) -> Grid:
	var output = input.clone()
	
	var modified = false
	var matched = false
	for ty in range(input.size.y):
		if single and matched:
			break
		for tx in range(input.size.x):
			var tp = Vector2i(tx, ty)
			if is_matching(input, tp) != invert:
				matched = true
				if output_color != 0xf:
					if output.set_color(tp, output_color):
						modified = true
				if output_marker != 0xff:
					if output.set_marker(tp, output_marker):
						modified = true
				markers.set_flag(tp, Grid.Flags.Match)
				if single:
					break
	
	if not modified:
		return input
		
	return output


func is_matching(grid: Grid, tp: Vector2i) -> bool:
	var h = neighborhood.size / 2
	var gc: int
	var gm: int
	for ny in range(neighborhood.size.y):
		for nx in range(neighborhood.size.x):
			var np = Vector2i(nx, ny)
			var nc = neighborhood.get_color(np)
			var nm = neighborhood.get_marker(np)
			if nc == 0xf and nm == 0xf:
				continue
				
			var gp = tp + np - h;
			if wrap_:
				gp = grid.wrap_position(gp)
			
			if wrap_ or grid.is_valid_position(gp):
				gc = grid.get_color(gp)
				gm = grid.get_marker(gp)
			else:
				gc = 0xe
				gm = 0
				
			if nc != 0xf and nc != gc:
				return false
			if nm != 0xff and nm != gm:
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
		pad == other.pad and
		crop == other.crop and
		wrap_ == other.wrap_ and 
		single == other.singe and 
		invert == other.invert)
		
		
func can_have_no_effect() -> bool:
	return (
		neighborhood.is_filled_with(0xf, 0xff, 0, 0xff) and 
		output_color == 0xf and 
		output_marker == 0xff and
		not pad and not crop)
