shader_type canvas_item;

// Keep in sync draw_grid_cells.py: COLUMNS and the marker count it prints
const int ATLAS_COLUMNS = 27;
const ivec2 ATLAS_TILE_SIZE = ivec2(64, 64);
const int ATLAS_MARKER_COUNT = 25;
const int ATLAS_FREE_RULE = 270;
const int ATLAS_EMPTY_CELL = 272;
const int ATLAS_TARGET_MARKER = 274;
const int ATLAS_DELETE_MARKER = 275;
const int ATLAS_MISSING_MARKER = 276;
const int ATLAS_PADDING = 277;
const int ATLAS_ORIENTATIONS = 278;

// Keep in sync with Grid.Flags in GDScript code
const int FLAG_PRESSED = 1;
const int FLAG_HIGHLIGHT = 2;
const int FLAG_TARGET = 4;
const int FLAG_MATCH = 8;

// Parameters received from GDScript code, see in GridControl
uniform float time; // Time in seconds, wraps around every hour
uniform ivec2 size; // Grid size
uniform sampler2D grid; // RGB8 texture with grid cell values: R=color, G=marker, B=flags (1=pushed, 2=highlight)
uniform sampler2DArray atlas: source_color; // 1024x1024 RGBA8 atlas of all the button and cell textures
uniform bool showing_rule; // True for rule visualization, false for input/output grids

// Optimization: Precalculated variables constant for all pixels rendered
varying flat vec2 size_reciprocal;
varying flat vec2 offset;
varying flat vec4 pulsing_white;

void vertex() {
	size_reciprocal = vec2(1., 1.) / vec2(size);
	offset = size_reciprocal * 0.5;

	float sin_time = sin(3.1415 * time);
	float v = sin_time * sin_time;
	pulsing_white = vec4(v, v, v, 1.);
}

void fragment() {
	// Cell coordinate for cell value lookup
	vec2 uv = UV * vec2(size);
	vec2 cell_coord = floor(uv);

	// UV coordinates inside the cell for texturing
	uv -= cell_coord;

	// Grid cell value
	ivec3 cmf = ivec3(texture(grid, cell_coord * size_reciprocal + offset).rgb * 255.); // x: color, y: marker, z: flags

	// Flags
	bool pressed = (cmf.z & FLAG_PRESSED) != 0;
	bool highlight = (cmf.z & FLAG_HIGHLIGHT) != 0;
	bool target = (cmf.z & FLAG_TARGET) != 0;
	bool match = (cmf.z & FLAG_MATCH) != 0;

	// Button
	int button_index = int(pressed);
	if (cmf.x < 10)
		button_index += cmf.x * ATLAS_COLUMNS;
	else if (cmf.x == 0xb)
		button_index += ATLAS_FREE_RULE;
	else if (cmf.x == 0xe)
		button_index += ATLAS_EMPTY_CELL;
	else if (cmf.x == 0xf)
		button_index += ATLAS_FREE_RULE;
	else
		button_index = ATLAS_PADDING;

	// Marker
	int marker_index;
	switch(cmf.y) {
		case 0xfd:
			marker_index = ATLAS_DELETE_MARKER;
			break;
		case 0xfe:
			marker_index = ATLAS_MISSING_MARKER;
			break;
		case 0xff:
			marker_index = ATLAS_PADDING;
			break;
		default:
			if (cmf.y < 10 * ATLAS_MARKER_COUNT) {
				int marker_shape = cmf.y % ATLAS_MARKER_COUNT;
				int marker_color = cmf.y / ATLAS_MARKER_COUNT;
				marker_index = ATLAS_COLUMNS * marker_color + 2 + marker_shape;
			} else {
				marker_index = ATLAS_PADDING;
			}
	};

	// Texture composition
	vec4 color = button_index != ATLAS_PADDING ? texture(atlas, vec3(uv, float(button_index))) : vec4(0.);
	if (target) {
		vec4 target_color = texture(atlas, vec3(uv, float(ATLAS_TARGET_MARKER)));
		color = mix(color, target_color, target_color.a);
	}
	if (marker_index != ATLAS_PADDING) {
		vec2 marker_uv = pressed ? uv - vec2(1./32.) : uv;
		vec4 marker_color = texture(atlas, vec3(marker_uv, float(marker_index)));
		color = mix(color, marker_color, marker_color.a);
	}

	// Highlighting
	if (color.a != 0.) {
		if (highlight)
			color = mix(color, vec4(1.), 0.5);
		else if (match)
			color = mix(color, pulsing_white, 0.25);
	}

	COLOR = color;
}
