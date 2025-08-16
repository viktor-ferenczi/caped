extends Node
class_name GridGraphicsProvider


# Keep these in sync with what draw_grid_cells.py prints out
const MARKER_COUNT = 250
const ATLAS_COLUMNS = 25
const FIRST_MARKER_INDEX = ATLAS_COLUMNS * 2
const ATLAS_TILE_SIZE = Vector2i(64, 64)
const ATLAS_TILE_RECT = Rect2i(0, 0, ATLAS_TILE_SIZE.x, ATLAS_TILE_SIZE.y)

const cache_max_len: int = 2000

class CellGraphics:
	var image: Image
	var texture: Texture2D

static var tiles: Array[Image] = []
static var cache: Dictionary[int, CellGraphics] = {}


static func get_tiles() -> Array[Image]:
	if tiles.is_empty():
		var atlas := preload("res://Resources/Grid/Atlas.png")
		tiles = Utils.split_atlas(atlas, Vector2i(64, 64))
	return tiles


static func render_cell(size: int, color: int = 0xf, marker: int = 0xff, for_rule: bool = false, gray: bool = false) -> CellGraphics:
	var cache_key := (int(gray) << 25) | (int(for_rule) << 24) | (size << 16) | (marker << 8) | color
	var cached := cache.get(cache_key) as CellGraphics
	if cached != null:
		return cached

	var image := GridGraphicsProvider.render_cell_internal(size, color, marker, for_rule)
	
	if gray:
		image.convert(Image.FORMAT_LA8)

	var graphics = CellGraphics.new()
	graphics.image = image
	graphics.texture = ImageTexture.create_from_image(image)

	if len(cache) >= cache_max_len:
		cache.clear()
		
	cache[cache_key] = graphics
	
	if Application.TRACE:
		print("Grid graphics cache length: %d" % len(cache))
	
	return graphics


static func render_cell_internal(size: int, color: int, marker: int, for_rule: bool) -> Image:
	var loaded_tiles := get_tiles()
	
	var button_image := loaded_tiles[color].duplicate()
	button_image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	
	if marker < 0 or marker >= MARKER_COUNT:
		return button_image
		
	var marker_index := FIRST_MARKER_INDEX + marker - 1
	if marker == 0:
		if for_rule:
			marker_index = 17
		else:
			return button_image
	
	var marker_image := tiles[marker_index].duplicate()
	marker_image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	
	button_image.blend_rect(marker_image, ATLAS_TILE_RECT, Vector2i(0, 0))
	return button_image
