extends Object
class_name Permutation

var marker1: int = 0xff
var marker2: int = 0xff
var color1: int = 0xf
var color2: int = 0xf
var orientation: int

# Whether this permutation is selected on the UI (not persisted)
var selected: bool


func clone() -> Permutation:
	var p = Permutation.new()
	p.marker1 = marker1
	p.marker2 = marker2
	p.color1 = color1
	p.color2 = color2
	p.orientation = orientation
	p.selected = selected
	return p
	
	
func duplicate() -> Permutation:
	var p = clone()
	p.selected = false
	return p


func to_json() -> Variant:
	return {
		"marker1": marker1,
		"marker2": marker2,
		"color1": color1,
		"color2": color2,
		"orientation": orientation,
	}


static func from_json(data: Variant) -> Permutation:
	var permutation := Permutation.new()
	permutation.marker1 = data["marker1"]
	permutation.marker2 = data["marker2"]
	permutation.color1 = data["color1"]
	permutation.color2 = data["color2"]
	permutation.orientation = data["orientation"]
	
	# FIXME: Remove this later
	var mc := GraphicsProvider.ATLAS_MARKER_COUNT
	if permutation.marker1 != 0xff:
		permutation.marker1 = permutation.marker1 % mc
	if permutation.marker2 != 0xff:
		permutation.marker2 = permutation.marker2 % mc
	
	return permutation


func debug() -> String:
	return "[%d=>%d %d=>%d @%d]" % [marker1, marker2, color1, color2, orientation]


func is_identity() -> bool:
	return (
		(marker1 == 0xff or marker2 == 0xff) and
		(color1 == 0xf or color2 == 0xf) and
		orientation == 0
	)


func checksum() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var data: Variant = to_json()
	ctx.update(JSON.stringify(data).to_ascii_buffer())
	return ctx.finish().hex_encode()


func rotate_colors():
	if color1 != 0xf:
		color1 = (color1 + 1) % 10
	if color2 != 0xf:
		color2 = (color2 + 1) % 10


func rotate_digits():
	var mc = int(GraphicsProvider.ATLAS_MARKER_COUNT)	
	
	if marker1 != 0xff:
		@warning_ignore("integer_division")
		var c: int = marker1 / mc
		var m: int = marker1 % mc
		if m < 10:
			marker1 = mc * c + (m + 1) % 10
			
	if marker2 != 0xff:
		@warning_ignore("integer_division")
		var c: int = marker2 / mc
		var m: int = marker2 % mc
		if m < 10:
			marker2 = mc * c + (m + 1) % 10


func apply(rule: Rule):
	assert(marker1 >= 0 and marker2 >= 0)
	assert(color1 >= 0 and color2 >= 0)
	assert(orientation >= 0 and orientation < 8)

	var nb := rule.neighborhood
	var mc := GraphicsProvider.ATLAS_MARKER_COUNT
	
	if marker1 < mc and marker2 < mc and marker1 != marker2:
		rule.output_marker = Grid.swap_marker_shape(rule.output_marker, marker1, marker2)
		nb.swap_marker_shapes(marker1, marker2)
		
	if color1 < 10 and color2 < 10 and color1 != color2:
		rule.output_color = Grid.swap_color(rule.output_color, color1, color2)
		rule.output_marker = Grid.swap_marker_color(rule.output_marker, color1, color2)
		nb.swap_colors(color1, color2)
		nb.swap_marker_colors(color1, color2)

	if orientation != 0:
		nb.reorient(orientation)
		nb.reorient_markers(orientation)
		rule.output_marker = Grid.reorient_marker(rule.output_marker, orientation)
