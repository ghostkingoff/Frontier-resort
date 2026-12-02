extends SceneTree
## Bake a bankless copy of the existing tutorial atlas.
## Brown bank pixels are replaced with the nearest grass/stone colour,
## preserving the original silhouette and texture detail.

const SOURCE := \
	"res://art/generated/water_tutorial/river_bed_atlas.png"
const OUT_DIR := \
	"res://art/generated/water_tutorial_no_bank"
const CELL := 32


func _initialize() -> void:
	var texture := load(SOURCE) as Texture2D
	if texture == null:
		push_error("[bankless-atlas] missing source")
		quit(1)
		return
	var source := texture.get_image()
	if source.is_compressed():
		source.decompress()
	var output := Image.create(
		source.get_width(),
		source.get_height(),
		false,
		Image.FORMAT_RGBA8)
	output.fill(Color.TRANSPARENT)
	var brown_pixels := 0
	for y in range(source.get_height()):
		for x in range(source.get_width()):
			var color := source.get_pixel(x, y)
			if _is_brown_bank(color):
				brown_pixels += 1
				color = _nearest_clean_color(source, x, y)
			output.set_pixel(x, y, color)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var atlas_error := output.save_png(
		OUT_DIR + "/river_bed_atlas_no_bank.png")
	var tile := output.get_region(Rect2i(
		3 * CELL,
		3 * CELL,
		CELL,
		CELL))
	var tile_error := tile.save_png(
		OUT_DIR + "/water_bed_no_bank.png")
	var remaining_brown := 0
	for y in range(output.get_height()):
		for x in range(output.get_width()):
			if _is_brown_bank(output.get_pixel(x, y)):
				remaining_brown += 1
	var audit := {
		"source": SOURCE,
		"replaced_brown_pixels": brown_pixels,
		"remaining_brown_pixels": remaining_brown,
		"atlas_size": [
			output.get_width(),
			output.get_height(),
		],
		"bed_tile_size": [CELL, CELL],
	}
	var file := FileAccess.open(
		OUT_DIR + "/bankless_atlas_audit.json",
		FileAccess.WRITE)
	var audit_error := ERR_CANT_OPEN
	if file != null:
		file.store_string(JSON.stringify(audit, "\t"))
		file.close()
		audit_error = OK
	print("[bankless-atlas] replaced=%d remaining=%d" % [
		brown_pixels,
		remaining_brown,
	])
	print("[bankless-atlas] atlas=%s tile=%s audit=%s" % [
		error_string(atlas_error),
		error_string(tile_error),
		error_string(audit_error),
	])
	quit(0 if atlas_error == OK and tile_error == OK \
		and audit_error == OK and remaining_brown == 0 else 1)


func _is_brown_bank(color: Color) -> bool:
	if color.a <= 0.01:
		return false
	# Brown bank is warmer than grass and stone:
	# red remains above green, and green remains above blue.
	return color.r > color.g * 1.06 \
		and color.g > color.b * 1.08 \
		and color.r > 0.13


func _nearest_clean_color(
		source: Image,
		x: int,
		y: int) -> Color:
	var best_color := Color.TRANSPARENT
	var best_distance := INF
	for radius in range(1, 7):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var sx := x + dx
				var sy := y + dy
				if sx < 0 or sy < 0 \
						or sx >= source.get_width() \
						or sy >= source.get_height():
					continue
				var color := source.get_pixel(sx, sy)
				if color.a <= 0.01 or _is_brown_bank(color):
					continue
				var distance := float(dx * dx + dy * dy)
				if distance < best_distance:
					best_distance = distance
					best_color = color
		if best_color.a > 0.01:
			break
	return best_color
