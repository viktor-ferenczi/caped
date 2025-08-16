shader_type canvas_item;

// Keep in sync with Grid.Flags in GDScript code
const int flag_pressed = 1;
const int flag_highlight = 2;
const int flag_target = 4;
const int flag_match = 8;

// Keep in sync draw_grid_cells.py: COLUMNS and the marker count it prints
const int atlas_column_count = 25;
const int first_marker_index = atlas_column_count * 2;
const int marker_count = 250;

uniform float time; // Time in seconds, wraps around every hour
uniform ivec2 size; // Grid size
uniform sampler2D grid; // RGB8 texture with grid cell values: R=color, G=marker, B=flags (1=pushed, 2=highlight)
uniform sampler2DArray atlas: source_color; // 1024x1024 RGBA8 atlas of all the button and cell textures
uniform bool showing_rule; // True for rule visualization, false for input/output grids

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
	// Cell coordinates and UV inside the cell for texturing (bevel, marker)
	vec2 uv = UV * vec2(size);
	vec2 cell_coord = floor(uv);
	uv -= cell_coord;

	// Grid cell
	ivec3 cmf = ivec3(texture(grid, cell_coord * size_reciprocal + offset).rgb * 255.); // x: color, y: marker, z: flags

	// Inset flag
	bool inset = (cmf.z & flag_pressed) != 0;

	// Texture
	vec4 color = texture(atlas, vec3(uv, float((cmf.x & 15) + (inset ? atlas_column_count : 0))));

	// Highlighting
	if (color.a != 0.) {
		if ((cmf.z & flag_highlight) != 0) {
			color = mix(color, vec4(1.), 0.5);
		}
		if ((cmf.z & flag_target) != 0) {
			vec4 target = texture(atlas, vec3(uv - vec2(inset ? 1./32. : 0.), float(0x10)));
			color = mix(color, target, target.a);
		}
		if ((cmf.z & flag_match) != 0) {
			color = mix(color, pulsing_white, 0.25);
		}
	}

	// Marker
	int layer = cmf.y == 0 ? (showing_rule ? 0x11 : -1) : first_marker_index + cmf.y - 1;
	if (layer >= 0 && layer < first_marker_index + marker_count) {
		vec4 marker = texture(atlas, vec3(uv - vec2(inset ? 1./32. : 0.), float(layer)));
		color = mix(color, marker, marker.a);
	}

	COLOR = color;
}
