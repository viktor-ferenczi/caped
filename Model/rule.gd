extends ProgNode
class_name Rule

# Neighborhood
var nb: Grid

# Output
var output_color: int = 0xf
var output_marker: int = 0xff

# Additional flags
var pad: bool = false
var crop: bool = false
@warning_ignore("shadowed_global_identifier")
var wrap: bool = false
var single: bool = false
var invert: bool = false


static func create(size: Vector2i) -> Rule:
	var rule = Rule.new()
	rule.nb = Grid.create(size)
	rule.nb.fill(0xf, 0xff, 0)
	rule.nb.set_flag(size / 2, Grid.Flags.Target)
	return rule


func clone(keep_rt_id: bool = false) -> Rule:
	var rule = Rule.new()
	if keep_rt_id:
		rule.rt_id = rt_id
	rule.nb = nb.clone()
	rule.output_color = output_color
	rule.output_marker = output_marker
	rule.enable = enable
	rule.repeat = repeat
	rule.pad = pad
	rule.crop = crop
	rule.wrap = wrap
	rule.single = single
	rule.invert = invert
	return rule


func to_json() -> Variant:
	return {
		"kind": "rule",
		"title": title,
		"nb": nb.to_json(),
		"output_color": output_color, 
		"output_marker": output_marker,
		"enable": enable,
		"repeat": repeat,
		"pad": pad,
		"crop": crop,
		"wrap": wrap,
		"single": single,
		"invert": invert,
	}

static func from_json(data: Variant) -> Rule:
	assert(data["kind"] == "rule", data["kind"])
	var rule = Rule.new()
	rule.title = data["title"]
	rule.nb = Grid.from_json(data["nb"])
	rule.output_color = data["output_color"]
	rule.output_marker = data["output_marker"]
	rule.enable = data["enable"]
	rule.repeat = data["repeat"]
	rule.pad = data["pad"]
	rule.crop = data["crop"]
	rule.wrap = data["wrap"]
	rule.single = data["single"]
	rule.invert = data["invert"]
	return rule


func run(state: State):
	if not enable or can_have_no_effect():
		state.output = state.input
		return

	state.output = null

	# Match markers will be written into the input grid,
	# therefore it needs to be clone to prevent showing
	# the match highlighting on the previous output
	var markers = state.input.clone()
	var current = state.input

	for i in range(1024):
		var previous = current
		
		current = apply(current, markers)
		
		if not repeat:
			state.input = markers
			state.output = current
			return
		
		if current.has_same_content(previous):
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
	var h = nb.size / 2
	var gc: int
	var gm: int
	for ny in range(nb.size.y):
		for nx in range(nb.size.x):
			var np = Vector2i(nx, ny)
			var nc = nb.get_color(np)
			var nm = nb.get_marker(np)
			if nc == 0xf and nm == 0xf:
				continue
				
			var gp = tp + np - h;
			if wrap:
				gp = grid.wrap_position(gp)
			
			if wrap or grid.is_valid_position(gp):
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
		nb.has_same_content(other.nb) and
		output_color == other.output_color and
		output_marker == other.output_marker and
		enable == other.enable and
		repeat == other.repeat and 
		pad == other.pad and
		crop == other.crop and
		wrap == other.wrap and 
		single == other.singe and 
		invert == other.invert)
		
		
func can_have_no_effect() -> bool:
	return (
		nb.is_filled_with(0xf, 0xff, 0, 0xff) and 
		output_color == 0xf and 
		output_marker == 0xff and
		not pad and not crop)
