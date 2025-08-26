extends Node
class_name Utils


static func v2i_to_json(v: Vector2i) -> Variant:
	return {x=v.x, y=v.y}
	

static func v2i_from_json(data :Variant) -> Vector2i:
	return Vector2i(data["x"], data["y"])


static func split_atlas_to_images(atlas: Texture2D, tile_size: Vector2i) -> Array[Image]:
	var img := atlas.get_image()
	var count := img.get_size() / tile_size
	
	var tiles: Array[Image] = []
	for y in range(count.y):
		for x in range(count.x):
			var rc := Rect2i(x * tile_size.x, y * tile_size.y, tile_size.x, tile_size.y)
			var tile := img.get_region(rc)
			tiles.append(tile)
			
	return tiles


static func split_atlas_to_textures(atlas: Texture2D, tile_size: Vector2i) -> Array[Texture2D]:
	var textures: Array[Texture2D] = []
	for image in split_atlas_to_images(atlas, tile_size):
		textures.append(ImageTexture.create_from_image(image))
	return textures


static func checksum_image(img: Image, properties: Dictionary = {}) -> String:
	var data: PackedByteArray = img.get_data()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(data)
	if not properties.is_empty():
		ctx.update(JSON.stringify(properties).to_ascii_buffer())
	return ctx.finish().hex_encode()


static func checksum_text(text: String) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(text.to_utf8_buffer())
	return ctx.finish().hex_encode()
