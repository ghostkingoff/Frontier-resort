extends SceneTree
## Generate the seamless RGBA wave field used by buildable water.
## The full source domain is resampled to 1/sqrt(2) height; it is not cropped.

const OUT_DIR := "res://art/generated/water_channel_runtime"
const SOURCE_SIZE := 512
const OUTPUT_WIDTH := 512
const HEIGHT_SCALE := 0.7071067811865476


func _initialize() -> void:
	var source := _build_wave_source(SOURCE_SIZE)
	var output_height := roundi(float(OUTPUT_WIDTH) * HEIGHT_SCALE)
	var noise := _resample_wrapped(
		source,
		OUTPUT_WIDTH,
		output_height)
	var preview := Image.create(
		OUTPUT_WIDTH,
		output_height,
		false,
		Image.FORMAT_RGBA8)
	for y in range(output_height):
		for x in range(OUTPUT_WIDTH):
			var height := noise.get_pixel(x, y).r
			var crest := noise.get_pixel(x, y).g
			var value := clampf(height * 0.82 + crest * 0.18, 0.0, 1.0)
			preview.set_pixel(x, y, Color(value, value, value, 1.0))
	var seam := _seam_audit(noise)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var noise_error := noise.save_png(
		OUT_DIR + "/water_wave_noise.png")
	var preview_error := preview.save_png(
		OUT_DIR + "/water_wave_noise_preview.png")
	var audit_error := _write_json(
		OUT_DIR + "/water_wave_noise_audit.json",
		{
			"source_size": [SOURCE_SIZE, SOURCE_SIZE],
			"output_size": [OUTPUT_WIDTH, output_height],
			"height_scale": HEIGHT_SCALE,
			"cropped": false,
			"seam_mean_error": seam["mean"],
			"seam_max_error": seam["max"],
			"channels": {
				"r": "broad wave height",
				"g": "sharp crest / caustic ridge",
				"b": "fine ripple height",
				"a": "secondary flow phase",
			},
		})
	print("[water-wave-noise] output=%dx%d scale=%.8f cropped=false" % [
		OUTPUT_WIDTH,
		output_height,
		HEIGHT_SCALE,
	])
	print("[water-wave-noise] seam_mean=%.5f seam_max=%.5f" % [
		float(seam["mean"]),
		float(seam["max"]),
	])
	print("[water-wave-noise] noise=%s preview=%s audit=%s" % [
		error_string(noise_error),
		error_string(preview_error),
		error_string(audit_error),
	])
	quit(0 if noise_error == OK \
		and preview_error == OK \
		and audit_error == OK else 1)


func _build_wave_source(size: int) -> Image:
	var image := Image.create(
		size,
		size,
		false,
		Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			var warp_u := 0.042 \
				* sin(TAU * (2.0 * u + 3.0 * v) + 0.37) \
				+ 0.021 \
				* sin(TAU * (5.0 * u - 2.0 * v) + 1.13)
			var warp_v := 0.036 \
				* cos(TAU * (3.0 * u + 4.0 * v) - 0.71) \
				+ 0.018 \
				* cos(TAU * (7.0 * u - v) + 0.29)
			var wu := u + warp_u
			var wv := v + warp_v
			var main_phase := TAU * (2.0 * wu + 6.0 * wv) \
				+ 0.78 * sin(TAU * (3.0 * u - 2.0 * v) + 0.50)
			var cross_phase := TAU * (-5.0 * wu + 4.0 * wv) \
				+ 0.62 * cos(TAU * (4.0 * u + 2.0 * v) - 0.20)
			var fine_phase := TAU * (11.0 * wu - 5.0 * wv) \
				+ 1.08 * sin(TAU * (2.0 * u + 5.0 * v) + 0.90)
			var main_wave := 0.5 + 0.5 * sin(main_phase)
			var cross_wave := 0.5 + 0.5 * sin(cross_phase)
			var fine_wave := 0.5 + 0.5 * sin(fine_phase)
			var height := clampf(
				main_wave * 0.53
					+ cross_wave * 0.29
					+ fine_wave * 0.18,
				0.0,
				1.0)
			var crest_ridge := 1.0 - absf(main_wave * 2.0 - 1.0)
			var crest := smoothstep(0.18, 0.94, crest_ridge)
			crest = pow(crest, 2.4)
			var secondary_fine := 0.5 + 0.5 * sin(
				TAU * (15.0 * u + 9.0 * v)
					+ 0.85 * cos(TAU * (4.0 * u - 7.0 * v)))
			var fine_detail := clampf(
				fine_wave * 0.62 + secondary_fine * 0.38,
				0.0,
				1.0)
			var flow_phase := 0.5 + 0.5 * sin(
				TAU * (3.0 * u + 2.0 * v)
					+ 0.55 * sin(TAU * (8.0 * u - 3.0 * v)))
			image.set_pixel(x, y, Color(
				height,
				crest,
				fine_detail,
				flow_phase))
	return image


func _resample_wrapped(
		source: Image,
		target_width: int,
		target_height: int) -> Image:
	var output := Image.create(
		target_width,
		target_height,
		false,
		Image.FORMAT_RGBA8)
	var source_width := source.get_width()
	var source_height := source.get_height()
	for y in range(target_height):
		var source_y := float(y) / float(target_height) \
			* float(source_height)
		for x in range(target_width):
			var source_x := float(x) / float(target_width) \
				* float(source_width)
			output.set_pixel(
				x,
				y,
				_sample_wrapped_bilinear(
					source,
					source_x,
					source_y))
	return output


func _sample_wrapped_bilinear(
		source: Image,
		x: float,
		y: float) -> Color:
	var width := source.get_width()
	var height := source.get_height()
	var x0 := int(floor(x))
	var y0 := int(floor(y))
	var tx := x - float(x0)
	var ty := y - float(y0)
	var x1 := posmod(x0 + 1, width)
	var y1 := posmod(y0 + 1, height)
	x0 = posmod(x0, width)
	y0 = posmod(y0, height)
	var top := source.get_pixel(x0, y0).lerp(
		source.get_pixel(x1, y0),
		tx)
	var bottom := source.get_pixel(x0, y1).lerp(
		source.get_pixel(x1, y1),
		tx)
	return top.lerp(bottom, ty)


func _seam_audit(image: Image) -> Dictionary:
	var width := image.get_width()
	var height := image.get_height()
	var total := 0.0
	var maximum := 0.0
	var samples := 0
	for x in range(width):
		var first := image.get_pixel(x, 0)
		var last := image.get_pixel(x, height - 1)
		var first_channels := [first.r, first.g, first.b, first.a]
		var last_channels := [last.r, last.g, last.b, last.a]
		for channel_index in range(4):
			var error := absf(
				float(first_channels[channel_index])
					- float(last_channels[channel_index]))
			total += error
			maximum = maxf(maximum, error)
			samples += 1
	for y in range(height):
		var first := image.get_pixel(0, y)
		var last := image.get_pixel(width - 1, y)
		var first_channels := [first.r, first.g, first.b, first.a]
		var last_channels := [last.r, last.g, last.b, last.a]
		for channel_index in range(4):
			var error := absf(
				float(first_channels[channel_index])
					- float(last_channels[channel_index]))
			total += error
			maximum = maxf(maximum, error)
			samples += 1
	return {
		"mean": total / maxf(float(samples), 1.0),
		"max": maximum,
	}


func _write_json(path: String, data: Dictionary) -> int:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ERR_CANT_OPEN
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return OK
