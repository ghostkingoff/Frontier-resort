extends SceneTree
## Replace the gray river-bed interior with noise-generated trimmed turf while
## preserving the existing brown banks, white waterline and dark outlines.

const SOURCE_PATH := \
	"res://art/generated/water_channel_runtime/river_bed_atlas_runtime.png"
const OUT_PATH := \
	"res://art/generated/water_channel_runtime/river_bed_lawn_atlas.png"
const AUDIT_PATH := \
	"res://art/generated/water_channel_runtime/river_bed_lawn_atlas_audit.json"

const DARK := Color("#418936")
const MID := Color("#60a83f")
const LIGHT := Color("#80c153")
const TIP := Color("#9ad46c")
const TEXTURE_Y_COMPRESSION := 0.70710678


func _initialize() -> void:
	var source := Image.load_from_file(
		ProjectSettings.globalize_path(SOURCE_PATH))
	if source == null:
		push_error("[water-bed-lawn] Cannot load %s" % SOURCE_PATH)
		quit(1)
		return
	source.convert(Image.FORMAT_RGBA8)
	var output := Image.create(
		source.get_width(),
		source.get_height(),
		false,
		Image.FORMAT_RGBA8)
	var broad := _make_noise(18311, 0.055, 4, 0.56)
	var clumps := _make_noise(51749, 0.16, 3, 0.58)
	var fibers := _make_noise(93263, 0.52, 2, 0.52)
	var fine := _make_noise(27409, 0.90, 2, 0.50)
	var replaced_pixels := 0
	var preserved_pixels := 0
	for y in range(source.get_height()):
		var noise_y := float(y) / TEXTURE_Y_COMPRESSION
		for x in range(source.get_width()):
			var base := source.get_pixel(x, y)
			if base.a < 0.01:
				output.set_pixel(x, y, base)
				continue
			var broad_value := _unit(broad.get_noise_2d(x, noise_y))
			var clump_value := _unit(clumps.get_noise_2d(x, noise_y))
			var fiber_value := _unit(fibers.get_noise_2d(x, noise_y))
			var fine_value := _unit(fine.get_noise_2d(x, noise_y))
			var turf := DARK.lerp(MID, smoothstep(0.18, 0.82, broad_value))
			turf = turf.lerp(
				LIGHT,
				smoothstep(0.34, 0.78, clump_value) * 0.42)
			turf = turf.lerp(
				TIP,
				smoothstep(0.62, 0.88, fiber_value) * 0.34)
			var checker := _hash(Vector2i(
				floori(float(x) / 2.0),
				floori(float(y) / 4.0)))
			turf = turf.lerp(
				TIP,
				(1.0 if checker >= 0.88 else 0.0) * 0.26)
			turf *= 0.91 + fine_value * 0.14

			var luma := base.get_luminance()
			var brown_chroma := base.r - (base.g + base.b) * 0.5
			var brown_bank := smoothstep(0.035, 0.14, brown_chroma)
			var white_line := smoothstep(
				0.68,
				0.90,
				minf(base.r, minf(base.g, base.b)))
			var dark_outline := 1.0 - smoothstep(0.16, 0.30, luma)
			var preserve := maxf(
				brown_bank,
				maxf(white_line, dark_outline))
			var color := turf.lerp(base, preserve)
			color.a = base.a
			output.set_pixel(x, y, color)
			if preserve >= 0.5:
				preserved_pixels += 1
			if preserve < 0.5 and base.a >= 0.5:
				replaced_pixels += 1
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var save_error := output.save_png(OUT_PATH)
	var audit_error := _write_json(AUDIT_PATH, {
		"source": SOURCE_PATH,
		"output": OUT_PATH,
		"size": [output.get_width(), output.get_height()],
		"tile_size": 32,
		"replaced_bed_pixels": replaced_pixels,
		"preserved_bank_or_line_pixels": preserved_pixels,
		"palette": {
			"dark": DARK.to_html(false),
			"mid": MID.to_html(false),
			"light": LIGHT.to_html(false),
			"tip": TIP.to_html(false),
		},
		"snow_enabled": false,
	})
	print("[water-bed-lawn] output=%s error=%s replaced=%d preserved=%d" % [
		OUT_PATH,
		error_string(save_error),
		replaced_pixels,
		preserved_pixels,
	])
	quit(0 if save_error == OK and audit_error == OK else 1)


func _make_noise(
		seed_value: int,
		frequency: float,
		octaves: int,
		gain: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_gain = gain
	return noise


func _unit(value: float) -> float:
	return clampf(value * 0.5 + 0.5, 0.0, 1.0)


func _hash(cell: Vector2i) -> float:
	var value := float(cell.x) * 374761393.0 \
		+ float(cell.y) * 668265263.0
	value = fmod(value, 2147483647.0)
	value = value * value * 1274126177.0
	return fmod(value, 16777216.0) / 16777216.0


func _write_json(path: String, data: Dictionary) -> int:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ERR_CANT_OPEN
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return OK
