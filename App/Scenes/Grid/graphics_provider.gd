extends Node
class_name GraphicsProvider


# Keep these in sync with what draw_grid_cells.py prints out
const ATLAS_COLUMNS := 27
const ATLAS_TILE_SIZE := Vector2i(64, 64)
const ATLAS_MARKER_COUNT := 25
const ATLAS_FREE_RULE := 270
const ATLAS_EMPTY_CELL := 272
const ATLAS_TARGET_MARKER := 274
const ATLAS_DELETE_MARKER := 275
const ATLAS_MISSING_MARKER := 276
const ATLAS_PADDING := 277
const ATLAS_ORIENTATIONS := 278

# Additional tile indices
const ATLAS_GRAY_X := 160

# Calculated values
const ATLAS_TILE_RECT := Rect2i(0, 0, ATLAS_TILE_SIZE.x, ATLAS_TILE_SIZE.y)

# Cache
const CACHE_MAX_LEN := 4000
static var tiles: Array[Image] = []
static var cache: Dictionary[int, CachedGraphics] = {}
static var atlas_texture: Texture2DArray


class CachedGraphics:
	var image: Image
	var texture: Texture2D


static func get_tiles() -> Array[Image]:
	if tiles.is_empty():
		var atlas := preload("res://Resources/Grid/Atlas.png")
		tiles = Utils.split_atlas_to_images(atlas, Vector2i(64, 64))
	return tiles


static func render_cell(size: int, color: int, marker: int, pressed: bool = false, gray: bool = false) -> CachedGraphics:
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
				@warning_ignore("integer_division")
				var marker_color := marker / ATLAS_MARKER_COUNT
				marker_index = ATLAS_COLUMNS * marker_color + 2 + marker_shape
			else:
				marker_index = ATLAS_PADDING

	# NOTE: Target marker is not required here
	
	return render_button(size, button_index, marker_index, gray)


static func render_button(size: int, button: int, icon: int, gray: bool = false) -> CachedGraphics:
	var cache_key := size | (button << 16) | (icon << 32) | (int(gray) << 48)
	var cached := cache.get(cache_key) as CachedGraphics
	if cached != null:
		return cached

	var image := GraphicsProvider.render_button_internal(size, button, icon)
	
	if gray:
		image.convert(Image.FORMAT_LA8)

	var graphics = CachedGraphics.new()
	graphics.image = image
	graphics.texture = ImageTexture.create_from_image(image)

	if len(cache) >= CACHE_MAX_LEN:
		cache.clear()
		
	cache[cache_key] = graphics
	
	if Application.TRACE:
		print("Graphics cache: %d items" % len(cache))
	
	return graphics


static func render_button_internal(size: int, button: int, icon: int) -> Image:
	var loaded_tiles := get_tiles()
	
	var button_image := loaded_tiles[button].duplicate()
	button_image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	
	var marker_image := tiles[icon].duplicate()
	marker_image.resize(size, size, Image.INTERPOLATE_LANCZOS)
	
	button_image.blend_rect(marker_image, ATLAS_TILE_RECT, Vector2i.ZERO)
	return button_image


static func get_atlas_texture() -> Texture2DArray:
	if atlas_texture != null:
		return atlas_texture
		
	atlas_texture = Texture2DArray.new()
	var atlas_tiles := GraphicsProvider.get_tiles()
	atlas_texture.create_from_images(atlas_tiles)
	return atlas_texture
