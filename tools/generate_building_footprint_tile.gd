extends SceneTree

const TILE_SIZE := 32
const OUTPUT_PATH := "res://art/generated/building_footprint_tile.png"


func _init() -> void:
	var image := Image.create(
		TILE_SIZE,
		TILE_SIZE,
		false,
		Image.FORMAT_RGBA8)
	var base := Color("#b8894c")
	var base_dark := Color("#a9773d")
	var border := Color("#56351d")
	var highlight := Color("#d9ac66")
	var shadow := Color("#754a28")
	for y in range(TILE_SIZE):
		for x in range(TILE_SIZE):
			var color := base
			if ((x / 4) + (y / 4)) % 2 == 0:
				color = base_dark
			if x < 2 or y < 2 \
					or x >= TILE_SIZE - 2 or y >= TILE_SIZE - 2:
				color = border
			elif x == 2 or y == 2:
				color = highlight
			elif x == TILE_SIZE - 3 or y == TILE_SIZE - 3:
				color = shadow
			image.set_pixel(x, y, color)
	for point in [
		Vector2i(7, 7),
		Vector2i(8, 7),
		Vector2i(20, 12),
		Vector2i(11, 22),
		Vector2i(24, 24),
	]:
		image.set_pixelv(point, shadow)
	var error := image.save_png(OUTPUT_PATH)
	print("[building-footprint-tile] %s -> %s" % [
		OUTPUT_PATH,
		error_string(error),
	])
	quit(0 if error == OK else 1)
