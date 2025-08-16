extends Node
class_name GridGraphicsProvider


# Keep these in sync with what draw_grid_cells.py prints out
const ATLAS_COLUMNS = 27
const ATLAS_TILE_SIZE = Vector2i(64, 64)
const ATLAS_MARKER_COUNT = 25
const ATLAS_FREE_RULE = 270
const ATLAS_EMPTY_CELL = 272
const ATLAS_TARGET_MARKER = 274
const ATLAS_DELETE_MARKER = 275
const ATLAS_MISSING_MARKER = 276
const ATLAS_PADDING = 277

# Calculated values
const ATLAS_TILE_RECT = Rect2i(0, 0, ATLAS_TILE_SIZE.x, ATLAS_TILE_SIZE.y)

# Cache
const CACHE_MAX_LEN: int = 2000
static var tiles: Array[Image] = []
static var cache: Dictionary[int, CellGraphics] = {}


class CellGraphics:
	var image: Image
	var texture: Texture2D


static func get_tiles() -> Array[Image]:
	if tiles.is_empty():
		var atlas := preload("res://Resources/Grid/Atlas.png")
		tiles = Utils.split_atlas(atlas, Vector2i(64, 64))
	return tiles


static func render_cell(size: int, color: int = 0xf, marker: int = 0xff, pressed: bool = false, gray: bool = false) -> CellGraphics:
	var cache_key := size | (color << 8) | (marker << 16) | (int(pressed) << 24) | (int(gray) << 25)
	var cached := cache.get(cache_key) as CellGraphics
	if cached != null:
		return cached

	var image := GridGraphicsProvider.render_cell_internal(size, color, marker, pressed)
	
	if gray:
		image.convert(Image.FORMAT_LA8)

	var graphics = CellGraphics.new()
	graphics.image = image
	graphics.texture = ImageTexture.create_from_image(image)

	if len(cache) >= CACHE_MAX_LEN:
		cache.clear()
		
	cache[cache_key] = graphics
	
	if Application.TRACE:
		print("Grid graphics cache length: %d" % len(cache))
	
	return graphics


static func render_cell_internal(size: int, color: int, marker: int, pressed: bool = false) -> Image:
	var loaded_tiles := get_tiles()
	
	# Button
	var button_index: int = int(pressed)
	if color >= 0 and color < 10:
		button_index += color * ATLAS_COLUMNS
	elif color == 0xb:
		button_index += ATLAS_FREE_RULE
	elif color == 0xe:
		button_index += ATLAS_EMPTY_CELL
	elif color == 0xf:
		button_index += ATLAS_FREE_RULE
	else:
		button_index = ATLAS_PADDING
	
	# Marker
	var marker_index: int
	match marker:
		0xfd:
			marker_index = ATLAS_DELETE_MARKER
		0xfe:
			marker_index = ATLAS_MISSING_MARKER
		0xff:
			marker_index = ATLAS_PADDING
		_:
			if marker >= 0 and marker < 10 * ATLAS_MARKER_COUNT:
				var marker_shape := marker % ATLAS_MARKER_COUNT
				var marker_color := marker / ATLAS_MARKER_COUNT
				marker_index = ATLAS_COLUMNS * marker_color + 2 + marker_shape
			else:
				marker_index = ATLAS_PADDING

	# NOTE: Target marker is not required here
	
	# Composition
	var button_image := loaded_tiles[button_index].duplicate()
	button_image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	
	var marker_image := tiles[marker_index].duplicate()
	marker_image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	
	button_image.blend_rect(marker_image, ATLAS_TILE_RECT, Vector2i(0, 0))
	return button_image
