extends SceneTree
## Derive runtime waterline and fill-mask atlases from the hand-authored
## 4x4 river-bed sheet.

const SOURCE := \
	"res://art/characters/ground/water_channel/river_bed_atlas.png"
const OUT_DIR := "res://art/generated/water_channel_runtime"
const TILE := 32
const LINE_COLOR := Color.WHITE


func _initialize() -> void:
	var texture := load(SOURCE) as Texture2D
	if texture == null:
		push_error("[water-runtime-mask] missing source")
		quit(1)
		return
	var source := texture.get_image()
	if source.is_compressed():
		source.decompress()
	var runtime := Image.create(
		source.get_width(),
		source.get_height(),
		false,
		Image.FORMAT_RGBA8)
	runtime.copy_from(source)
	var fill_mask := Image.create(
		source.get_width(),
		source.get_height(),
		false,
		Image.FORMAT_RGBA8)
	fill_mask.fill(Color.TRANSPARENT)
	var line_pixels := 0
	var outside_brown_pixels := 0
	var full_tiles := 0
	var material_tiles := 0
	var tiles_with_water_mask := 0
	var opaque_pixels := 0
	var water_masked_pixels := 0
	var dry_brown_pixels := 0
	var unmasked_bed_pixels := 0
	var mask_outside_alpha_pixels := 0
	for tile_y in range(4):
		for tile_x in range(4):
			var tile_result := _build_tile_masks(
				source,
				runtime,
				fill_mask,
				tile_x * TILE,
				tile_y * TILE)
			line_pixels += int(tile_result["line_pixels"])
			outside_brown_pixels += int(
				tile_result["outside_brown_pixels"])
			full_tiles += 1 if bool(tile_result["full_tile"]) else 0
			material_tiles += int(tile_result["material_pixels"] > 0)
			tiles_with_water_mask += int(
				tile_result["water_pixels"] > 0)
			opaque_pixels += int(tile_result["material_pixels"])
			water_masked_pixels += int(tile_result["water_pixels"])
			dry_brown_pixels += int(tile_result["dry_brown_pixels"])
			unmasked_bed_pixels += int(
				tile_result["unmasked_bed_pixels"])
			mask_outside_alpha_pixels += int(
				tile_result["mask_outside_alpha_pixels"])
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var runtime_error := runtime.save_png(
		OUT_DIR + "/river_bed_atlas_runtime.png")
	var mask_error := fill_mask.save_png(
		OUT_DIR + "/water_fill_mask_atlas.png")
	var audit := {
		"source": SOURCE,
		"line_pixels": line_pixels,
		"line_outside_brown_pixels": outside_brown_pixels,
		"full_water_tiles": full_tiles,
		"material_tiles": material_tiles,
		"tiles_with_water_mask": tiles_with_water_mask,
		"opaque_pixels": opaque_pixels,
		"water_masked_pixels": water_masked_pixels,
		"dry_brown_pixels": dry_brown_pixels,
		"unmasked_bed_pixels": unmasked_bed_pixels,
		"mask_outside_alpha_pixels": mask_outside_alpha_pixels,
		"tile_size": TILE,
	}
	var audit_error := _write_json(
		OUT_DIR + "/water_runtime_mask_audit.json",
		audit)
	print("[water-runtime-mask] line_pixels=%d full_tiles=%d" % [
		line_pixels,
		full_tiles,
	])
	print("[water-runtime-mask] line_outside_brown_pixels=%d" % \
		outside_brown_pixels)
	print("[water-runtime-mask] material_tiles=%d mask_tiles=%d opaque=%d water=%d dry_brown=%d unmasked_bed=%d outside_alpha=%d" % [
		material_tiles,
		tiles_with_water_mask,
		opaque_pixels,
		water_masked_pixels,
		dry_brown_pixels,
		unmasked_bed_pixels,
		mask_outside_alpha_pixels,
	])
	print("[water-runtime-mask] runtime=%s mask=%s audit=%s" % [
		error_string(runtime_error),
		error_string(mask_error),
		error_string(audit_error),
	])
	quit(0 if runtime_error == OK and mask_error == OK \
		and audit_error == OK else 1)


func _build_tile_masks(
		source: Image,
		runtime: Image,
		fill_mask: Image,
		origin_x: int,
		origin_y: int) -> Dictionary:
	var brown_min: Array[int] = []
	var brown_max: Array[int] = []
	brown_min.resize(TILE)
	brown_max.resize(TILE)
	for x in range(TILE):
		brown_min[x] = -1
		brown_max[x] = -1
	for y in range(TILE):
		for x in range(TILE):
			if not _is_brown(source.get_pixel(origin_x + x, origin_y + y)):
				continue
			if brown_min[x] < 0:
				brown_min[x] = y
			brown_max[x] = y
	var tile_has_brown := false
	for x in range(TILE):
		if brown_min[x] >= 0:
			tile_has_brown = true
			break
	var line_y: Array[int] = []
	var waterline_y_by_column: Array[int] = []
	line_y.resize(TILE)
	waterline_y_by_column.resize(TILE)
	for x in range(TILE):
		line_y[x] = -1
		waterline_y_by_column[x] = -1
		if brown_min[x] < 0:
			continue
		var height := maxi(brown_max[x] - brown_min[x], 1)
		line_y[x] = brown_min[x] + maxi(
			int(round(float(height) * 0.40)),
			1)
	var line_pixels := 0
	var outside_brown_pixels := 0
	for x in range(TILE):
		if line_y[x] < 0:
			continue
		var waterline_y := _nearest_brown_y(
			source,
			origin_x + x,
			origin_y,
			line_y[x],
			brown_min[x],
			brown_max[x])
		if waterline_y < 0:
			continue
		waterline_y_by_column[x] = waterline_y
		runtime.set_pixel(
			origin_x + x,
			origin_y + waterline_y,
			LINE_COLOR)
		line_pixels += 1
		if not _is_brown(source.get_pixel(
				origin_x + x,
				origin_y + waterline_y)):
			outside_brown_pixels += 1
	var material_pixels := 0
	var water_pixels := 0
	var dry_brown := 0
	for y in range(TILE):
		for x in range(TILE):
			var color := source.get_pixel(origin_x + x, origin_y + y)
			if color.a <= 0.001:
				continue
			material_pixels += 1
			var waterline_y := waterline_y_by_column[x]
			var is_dry_shore := waterline_y >= 0 \
				and y <= waterline_y \
				and _is_brown(color)
			if is_dry_shore:
				dry_brown += 1
				continue
			fill_mask.set_pixel(
				origin_x + x,
				origin_y + y,
				Color.WHITE)
			water_pixels += 1
	var unmasked_bed := 0
	var mask_outside_alpha := 0
	for y in range(TILE):
		for x in range(TILE):
			var source_color := source.get_pixel(
				origin_x + x,
				origin_y + y)
			var mask_alpha := fill_mask.get_pixel(
				origin_x + x,
				origin_y + y).a
			if source_color.a <= 0.001 and mask_alpha > 0.001:
				mask_outside_alpha += 1
			if source_color.a <= 0.001 or mask_alpha > 0.001:
				continue
			var waterline_y := waterline_y_by_column[x]
			var is_dry_shore := waterline_y >= 0 \
				and y <= waterline_y \
				and _is_brown(source_color)
			if not is_dry_shore:
				unmasked_bed += 1
	return {
		"line_pixels": line_pixels,
		"outside_brown_pixels": outside_brown_pixels,
		"full_tile": not tile_has_brown,
		"material_pixels": material_pixels,
		"water_pixels": water_pixels,
		"dry_brown_pixels": dry_brown,
		"unmasked_bed_pixels": unmasked_bed,
		"mask_outside_alpha_pixels": mask_outside_alpha,
	}


func _nearest_brown_y(
		source: Image,
		x: int,
		origin_y: int,
		desired_y: int,
		minimum_y: int,
		maximum_y: int) -> int:
	var best_y := -1
	var best_distance := 1_000_000
	for y in range(minimum_y, maximum_y + 1):
		if not _is_brown(source.get_pixel(x, origin_y + y)):
			continue
		var distance := absi(y - desired_y)
		if distance < best_distance:
			best_distance = distance
			best_y = y
	return best_y


func _is_brown(color: Color) -> bool:
	return color.a > 0.01 \
		and color.r > color.g * 1.06 \
		and color.g > color.b * 1.08 \
		and color.r > 0.18


func _write_json(path: String, data: Dictionary) -> int:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ERR_CANT_OPEN
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return OK
