extends Node
class_name GridImageProvider


# Keep these in sync with what draw_grid_cells.py prints out
const MARKER_COUNT = 250
const ATLAS_COLUMNS = 25
const FIRST_MARKER_INDEX = ATLAS_COLUMNS * 2
const ATLAS_TILE_SIZE = Vector2i(64, 64)
const ATLAS_TILE_RECT = Rect2i(0, 0, ATLAS_TILE_SIZE.x, ATLAS_TILE_SIZE.y)


static var tiles: Array[Image] = []
static var cell_cache: Dictionary[int, Image] = {}
static var cell_cache_len: int
const cell_cache_max_size: int = 0x2000000  # 32MB


static func get_tiles() -> Array[Image]:
	if tiles.is_empty():
		var atlas := preload("res://Resources/Grid/Atlas.png")
		tiles = Utils.split_atlas(atlas, Vector2i(64, 64))
	return tiles


static func render_cell(size: int, color: int, marker: int, for_rule: bool) -> Image:
	var cache_key := color + 0x100 * marker + 0x10000 * size
	var cached_image := cell_cache.get(cache_key) as Image
	if cached_image != null:
		return cached_image
	
	var image := GridImageProvider.render_cell_internal(size, color, marker, for_rule)

	var size_estimate := 256 + size * size * 4
	cell_cache_len += size_estimate
	if cell_cache_len > cell_cache_max_size:
		cell_cache.clear()
		cell_cache_len = size_estimate
	
	cell_cache[cache_key] = image
	return image


static func render_cell_internal(size: int, color: int, marker: int, for_rule: bool) -> Image:
	var tiles := get_tiles()
	
	var button_image := tiles[color]
	button_image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	
	if marker < 0 or marker >= MARKER_COUNT:
		return button_image
		
	var marker_index := FIRST_MARKER_INDEX + marker - 1
	if marker == 0:
		if for_rule:
			marker_index = 17
		else:
			return button_image
	
	var marker_image := tiles[marker_index]
	marker_image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	
	button_image.blend_rect(marker_image, ATLAS_TILE_RECT, Vector2i(0, 0))
	return button_image
