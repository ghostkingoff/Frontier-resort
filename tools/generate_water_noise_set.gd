extends SceneTree
## Generate three seamless water noises with independent jobs:
## 1. soft cloud shape for rain puddles
## 2. caustic network for deep-water highlights
## 3. blurred cellular field for reflection distortion
##
## Each full source domain is resampled to 1/sqrt(2) height, never cropped.

const OUT_DIR := "res://art/generated/water_channel_runtime"
const SOURCE_SIZE := 512
const OUTPUT_WIDTH := 512
const HEIGHT_SCALE := 0.7071067811865476
const HIGHLIGHT_FRAME_WIDTH := 256
const HIGHLIGHT_FRAME_SOURCE_SIZE := 256
const HIGHLIGHT_COLUMNS := 4
const HIGHLIGHT_ROWS := 4
const HIGHLIGHT_FRAME_COUNT := HIGHLIGHT_COLUMNS * HIGHLIGHT_ROWS
const HIGHLIGHT_MORPH_RATE := 10.0


func _initialize() -> void:
	var output_height := roundi(float(OUTPUT_WIDTH) * HEIGHT_SCALE)
	var puddle := _resample_wrapped(
		_build_puddle_shape(SOURCE_SIZE),
		OUTPUT_WIDTH,
		output_height)
	var highlight := _build_highlight_flipbook()
	var reflection := _resample_wrapped(
		_build_reflection_field(SOURCE_SIZE),
		OUTPUT_WIDTH,
		output_height)
	reflection = _blur_wrapped(reflection, 5, 2)
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var errors: Dictionary = {}
	errors["puddle"] = _save_with_preview(
		puddle,
		"puddle_shape_noise",
		false)
	errors["highlight"] = _save_with_preview(
		highlight,
		"water_highlight_flipbook",
		true)
	errors["reflection"] = _save_with_preview(
		reflection,
		"water_reflection_noise",
		false)
	var audit := {
		"source_size": [SOURCE_SIZE, SOURCE_SIZE],
		"output_size": [OUTPUT_WIDTH, output_height],
		"height_scale": HEIGHT_SCALE,
		"cropped": false,
		"textures": {
			"puddle_shape": {
				"file": "puddle_shape_noise.png",
				"role": "rain puddle generation mask",
				"seam": _seam_audit(puddle),
			},
			"water_highlight": {
				"file": "water_highlight_flipbook.png",
				"role": "16-frame looping deep-water caustic highlight",
				"frame_size": [
					HIGHLIGHT_FRAME_WIDTH,
					roundi(float(HIGHLIGHT_FRAME_WIDTH) * HEIGHT_SCALE),
				],
				"grid": [HIGHLIGHT_COLUMNS, HIGHLIGHT_ROWS],
				"frame_count": HIGHLIGHT_FRAME_COUNT,
				"runtime_mode": "continuous_morph_no_frame_stepping",
				"morph_rate": HIGHLIGHT_MORPH_RATE,
				"seam": _seam_audit(highlight),
			},
			"reflection_distortion": {
				"file": "water_reflection_noise.png",
				"role": "reflection UV gradient distortion",
				"seam": _seam_audit(reflection),
			},
		},
	}
	errors["audit"] = _write_json(
		OUT_DIR + "/water_noise_set_audit.json",
		audit)
	print("[water-noise-set] output=%dx%d scale=%.8f cropped=false" % [
		OUTPUT_WIDTH,
		output_height,
		HEIGHT_SCALE,
	])
	for key in errors:
		print("[water-noise-set] %s -> %s" % [
			key,
			error_string(int(errors[key])),
		])
	quit(0 if _all_ok(errors) else 1)


func _build_puddle_shape(size: int) -> Image:
	var image := Image.create(
		size,
		size,
		false,
		Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			var warp_u := (
				_periodic_fbm(u + 0.13, v + 0.27, 2, 4, 8, 11) - 0.5
			) * 0.24
			var warp_v := (
				_periodic_fbm(u - 0.21, v + 0.09, 2, 5, 9, 47) - 0.5
			) * 0.20
			var cloud_a := _periodic_fbm(
				u + warp_u,
				v + warp_v,
				3,
				6,
				12,
				29)
			var cloud_b := _periodic_fbm(
				u - warp_v + 0.17,
				v + warp_u - 0.11,
				5,
				10,
				20,
				83)
			var density := clampf(
				cloud_a * 0.72 + cloud_b * 0.28,
				0.0,
				1.0)
			density = smoothstep(0.18, 0.84, density)
			var core := smoothstep(0.48, 0.86, density)
			var soft_edge := 1.0 - smoothstep(
				0.0,
				0.18,
				absf(density - 0.55))
			image.set_pixel(x, y, Color(
				density,
				core,
				soft_edge,
				1.0))
	return image


func _build_highlight_flipbook() -> Image:
	var frame_height := roundi(
		float(HIGHLIGHT_FRAME_WIDTH) * HEIGHT_SCALE)
	var atlas := Image.create(
		HIGHLIGHT_FRAME_WIDTH * HIGHLIGHT_COLUMNS,
		frame_height * HIGHLIGHT_ROWS,
		false,
		Image.FORMAT_RGBA8)
	atlas.fill(Color.BLACK)
	for frame_index in range(HIGHLIGHT_FRAME_COUNT):
		var phase := TAU * float(frame_index) \
			/ float(HIGHLIGHT_FRAME_COUNT)
		var frame := _resample_wrapped(
			_build_highlight_frame(
				HIGHLIGHT_FRAME_SOURCE_SIZE,
				phase),
			HIGHLIGHT_FRAME_WIDTH,
			frame_height)
		var frame_x := (frame_index % HIGHLIGHT_COLUMNS) \
			* HIGHLIGHT_FRAME_WIDTH
		var frame_y := int(frame_index / HIGHLIGHT_COLUMNS) \
			* frame_height
		atlas.blit_rect(
			frame,
			Rect2i(0, 0, HIGHLIGHT_FRAME_WIDTH, frame_height),
			Vector2i(frame_x, frame_y))
	return atlas


func _build_highlight_frame(size: int, phase: float) -> Image:
	var image := Image.create(
		size,
		size,
		false,
		Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			var red := _caustic_at(
				u - 0.0018,
				v + 0.0008,
				phase)
			var green := _caustic_at(u, v, phase)
			var blue := _caustic_at(
				u + 0.0018,
				v - 0.0008,
				phase)
			var strength := maxf(red, maxf(green, blue))
			image.set_pixel(x, y, Color(red, green, blue, strength))
	return image


func _caustic_at(u: float, v: float, phase: float) -> float:
	var warp_u := (
		_periodic_fbm(u + 0.31, v - 0.19, 2, 4, 8, 101) - 0.5
	) * 0.19
	var warp_v := (
		_periodic_fbm(u - 0.07, v + 0.23, 3, 6, 12, 149) - 0.5
	) * 0.16
	var travel_u := cos(phase) * 0.055
	var travel_v := sin(phase) * 0.047
	var cross_u := sin(phase * 2.0 + 0.7) * 0.031
	var cross_v := cos(phase * 2.0 - 0.4) * 0.027
	var warped_u := u + warp_u + travel_u
	var warped_v := v + warp_v + travel_v
	var small := _periodic_worley(
		warped_u,
		warped_v,
		10,
		211)
	var medium := _periodic_worley(
		warped_u + 0.11 + cross_u,
		warped_v - 0.07 + cross_v,
		19,
		307)
	var small_edge := 1.0 - smoothstep(
		0.006,
		0.036,
		small.y - small.x)
	var medium_edge := 1.0 - smoothstep(
		0.004,
		0.025,
		medium.y - medium.x)
	var caustic := maxf(
		small_edge * 0.92,
		medium_edge * 0.54)
	var breakup := smoothstep(
		0.36,
		0.70,
		_periodic_fbm(
			warped_u + cross_v,
			warped_v - cross_u,
			14,
			28,
			56,
			401))
	caustic *= lerpf(0.08, 1.0, breakup)
	caustic += breakup * 0.035
	return clampf(pow(caustic, 1.85) * 1.08, 0.0, 1.0)


func _build_reflection_field(size: int) -> Image:
	var image := Image.create(
		size,
		size,
		false,
		Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			var warp_u := (
				_periodic_fbm(u + 0.19, v + 0.07, 2, 3, 7, 509) - 0.5
			) * 0.22
			var warp_v := (
				_periodic_fbm(u - 0.23, v + 0.17, 2, 4, 8, 601) - 0.5
			) * 0.18
			var field := _periodic_worley(
				u + warp_u,
				v + warp_v,
				5,
				701)
			var ring := 1.0 - smoothstep(
				0.035,
				0.27,
				absf(field.x - 0.42))
			var cell := _periodic_worley(
				u - warp_v + 0.13,
				v + warp_u - 0.09,
				9,
				809)
			var inner := 1.0 - smoothstep(
				0.04,
				0.22,
				absf(cell.x - 0.34))
			var value := clampf(ring * 0.76 + inner * 0.34, 0.0, 1.0)
			var shifted := clampf(
				value
					+ (warp_u - warp_v) * 0.18
					+ (field.y - field.x) * 0.08,
				0.0,
				1.0)
			image.set_pixel(x, y, Color(
				value,
				shifted,
				clampf(value * 0.82 + inner * 0.18, 0.0, 1.0),
				clampf(ring + inner, 0.0, 1.0)))
	return image


func _periodic_fbm(
		u: float,
		v: float,
		cells_a: int,
		cells_b: int,
		cells_c: int,
		seed_value: int) -> float:
	return _periodic_noise(u, v, cells_a, seed_value) * 0.52 \
		+ _periodic_noise(u, v, cells_b, seed_value + 17) * 0.31 \
		+ _periodic_noise(u, v, cells_c, seed_value + 43) * 0.17


func _periodic_noise(
		u: float,
		v: float,
		cells: int,
		seed_value: int) -> float:
	var grid_u := u * float(cells)
	var grid_v := v * float(cells)
	var x0 := floori(grid_u)
	var y0 := floori(grid_v)
	var tx := _smooth(grid_u - float(x0))
	var ty := _smooth(grid_v - float(y0))
	var x1 := (x0 + 1) % cells
	var y1 := (y0 + 1) % cells
	x0 = posmod(x0, cells)
	y0 = posmod(y0, cells)
	return lerpf(
		lerpf(
			_hash01(x0, y0, seed_value),
			_hash01(x1, y0, seed_value),
			tx),
		lerpf(
			_hash01(x0, y1, seed_value),
			_hash01(x1, y1, seed_value),
			tx),
		ty)


func _periodic_worley(
		u: float,
		v: float,
		cells: int,
		seed_value: int) -> Vector2:
	var point := Vector2(u, v) * float(cells)
	var base := Vector2i(floori(point.x), floori(point.y))
	var nearest := 1000000.0
	var second := 1000000.0
	for offset_y in range(-1, 2):
		for offset_x in range(-1, 2):
			var cell := base + Vector2i(offset_x, offset_y)
			var wrapped := Vector2i(
				posmod(cell.x, cells),
				posmod(cell.y, cells))
			var feature := Vector2(
				_hash01(wrapped.x, wrapped.y, seed_value),
				_hash01(wrapped.x, wrapped.y, seed_value + 31))
			feature = Vector2(float(cell.x), float(cell.y)) \
				+ feature * 0.82 + Vector2(0.09, 0.09)
			var distance := point.distance_to(feature)
			if distance < nearest:
				second = nearest
				nearest = distance
			elif distance < second:
				second = distance
	return Vector2(nearest, second)


func _save_with_preview(
		image: Image,
		base_name: String,
		colored: bool) -> int:
	var preview := Image.create(
		image.get_width(),
		image.get_height(),
		false,
		Image.FORMAT_RGBA8)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var color := image.get_pixel(x, y)
			if colored:
				preview.set_pixel(x, y, Color(
					pow(color.r, 0.78),
					pow(color.g, 0.78),
					pow(color.b, 0.78),
					1.0))
			else:
				var value := pow(color.r, 0.82)
				preview.set_pixel(x, y, Color(value, value, value, 1.0))
	var first_error := image.save_png(
		OUT_DIR + "/" + base_name + ".png")
	var preview_error := preview.save_png(
		OUT_DIR + "/" + base_name + "_preview.png")
	return OK if first_error == OK and preview_error == OK \
		else ERR_CANT_CREATE


func _resample_wrapped(
		source: Image,
		target_width: int,
		target_height: int) -> Image:
	var output := Image.create(
		target_width,
		target_height,
		false,
		Image.FORMAT_RGBA8)
	for y in range(target_height):
		var source_y := float(y) / float(target_height) \
			* float(source.get_height())
		for x in range(target_width):
			var source_x := float(x) / float(target_width) \
				* float(source.get_width())
			output.set_pixel(
				x,
				y,
				_sample_wrapped_bilinear(source, source_x, source_y))
	return output


func _sample_wrapped_bilinear(
		source: Image,
		x: float,
		y: float) -> Color:
	var width := source.get_width()
	var height := source.get_height()
	var x0 := floori(x)
	var y0 := floori(y)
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


func _blur_wrapped(
		source: Image,
		radius: int,
		passes: int) -> Image:
	var current: Image = source.duplicate()
	var width := current.get_width()
	var height := current.get_height()
	for pass_index in range(passes):
		var next := Image.create(
			width,
			height,
			false,
			Image.FORMAT_RGBA8)
		for y in range(height):
			for x in range(width):
				var total := Color(0.0, 0.0, 0.0, 0.0)
				var count := 0
				for offset_y in range(-radius, radius + 1):
					for offset_x in range(-radius, radius + 1):
						total += current.get_pixel(
							posmod(x + offset_x, width),
							posmod(y + offset_y, height))
						count += 1
				next.set_pixel(x, y, total / float(count))
		current = next
	return current


func _hash01(x: int, y: int, seed_value: int) -> float:
	var value := x * 374761393 + y * 668265263 + seed_value * 1442695041
	value = (value ^ (value >> 13)) * 1274126177
	value = value ^ (value >> 16)
	return float(value & 0x7fffffff) / 2147483647.0


func _smooth(value: float) -> float:
	return value * value * (3.0 - 2.0 * value)


func _seam_audit(image: Image) -> Dictionary:
	var total := 0.0
	var maximum := 0.0
	var samples := 0
	for x in range(image.get_width()):
		var first := image.get_pixel(x, 0)
		var last := image.get_pixel(x, image.get_height() - 1)
		var first_channels := [first.r, first.g, first.b, first.a]
		var last_channels := [last.r, last.g, last.b, last.a]
		for channel_index in range(4):
			var error := absf(
				float(first_channels[channel_index])
					- float(last_channels[channel_index]))
			total += error
			maximum = maxf(maximum, error)
			samples += 1
	for y in range(image.get_height()):
		var first := image.get_pixel(0, y)
		var last := image.get_pixel(image.get_width() - 1, y)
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
		"mean": total / float(samples),
		"max": maximum,
	}


func _write_json(path: String, data: Dictionary) -> int:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ERR_CANT_OPEN
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return OK


func _all_ok(errors: Dictionary) -> bool:
	for value in errors.values():
		if int(value) != OK:
			return false
	return true
