extends Node
class_name Utils


static func v2i_to_json(v: Vector2i) -> Variant:
	return {x=v.x, y=v.y}
	

static func v2i_from_json(data :Variant) -> Vector2i:
	return Vector2i(data["x"], data["y"])


static func texture_array_from_atlas(atlas: Texture2D, tile_size: Vector2i) -> Texture2DArray:
	var img := atlas.get_image()
	var tiles := img.get_size() / tile_size
	
	var regions: Array[Image] = []
	for y in range(tiles.y):
		for x in range(tiles.x):
			var rc := Rect2i(x * tile_size.x, y * tile_size.y, tile_size.x, tile_size.y)
			var region := img.get_region(rc)
			regions.append(region)
			
	var tex_array := Texture2DArray.new()
	tex_array.create_from_images(regions)
	return tex_array
