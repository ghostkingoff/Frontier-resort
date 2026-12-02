extends SceneTree
## 生成可建造水地块使用的无缝噪声与建造预览。
## 运行：godot --headless --path . --script res://tools/generate_water_textures.gd

const OUTPUT_DIR := "res://art/generated/lighting_v2"
const NOISE_SIZE := 256
const PREVIEW_SIZE := 32


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT_DIR)
	var noise := Image.create(
		NOISE_SIZE,
		NOISE_SIZE,
		false,
		Image.FORMAT_RGBA8)
	for y in range(NOISE_SIZE):
		for x in range(NOISE_SIZE):
			var u := float(x) / float(NOISE_SIZE)
			var v := float(y) / float(NOISE_SIZE)
			var broad := _fbm(u, v, 4, 8, 16, 19)
			var caustic_a := _fbm(u, v, 5, 10, 20, 47)
			var caustic_b := _fbm(
				u + 0.173,
				v - 0.119,
				7,
				14,
				28,
				83)
			var caustic_line := pow(
				clampf(
					1.0 - absf(caustic_a * 2.0 - 1.0),
					0.0,
					1.0),
				5.0)
			var caustic_line_b := pow(
				clampf(
					1.0 - absf(caustic_b * 2.0 - 1.0),
					0.0,
					1.0),
				7.0)
			var refraction_x := _fbm(
				u,
				v,
				6,
				12,
				24,
				131)
			var refraction_y := _fbm(
				u - 0.271,
				v + 0.217,
				6,
				12,
				24,
				211)
			noise.set_pixel(x, y, Color(
				broad,
				clampf(caustic_line * 0.72 + caustic_line_b, 0.0, 1.0),
				refraction_x,
				refraction_y))
	var noise_error := noise.save_png(
		OUTPUT_DIR + "/water_noise.png")
	var preview := Image.create(
		PREVIEW_SIZE,
		PREVIEW_SIZE,
		false,
		Image.FORMAT_RGBA8)
	preview.fill(Color("#356c80"))
	for y in range(PREVIEW_SIZE):
		for x in range(PREVIEW_SIZE):
			var wave := sin(float(x) * 0.52 + float(y) * 0.29)
			var ripple := sin(float(x) * 1.17 - float(y) * 0.83 + 1.4)
			var highlight := clampf(wave * 0.10 + ripple * 0.07, 0.0, 0.22)
			var color := Color("#356c80").lerp(
				Color("#8fc5ce"),
				highlight)
			if x == 0 or y == 0 or x == PREVIEW_SIZE - 1 \
					or y == PREVIEW_SIZE - 1:
				color = color.lerp(Color("#b8e0df"), 0.34)
			preview.set_pixel(x, y, color)
	var preview_error := preview.save_png(
		OUTPUT_DIR + "/water_preview.png")
	print("[generate-water-textures] noise=%s preview=%s" % [
		error_string(noise_error),
		error_string(preview_error),
	])
	quit(0 if noise_error == OK and preview_error == OK else 1)


func _fbm(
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
	var a := _hash01(x0, y0, seed_value)
	var b := _hash01(x1, y0, seed_value)
	var c := _hash01(x0, y1, seed_value)
	var d := _hash01(x1, y1, seed_value)
	return lerpf(
		lerpf(a, b, tx),
		lerpf(c, d, tx),
		ty)


func _smooth(value: float) -> float:
	return value * value * (3.0 - 2.0 * value)


func _hash01(x: int, y: int, seed_value: int) -> float:
	var value := x * 374761393 + y * 668265263 + seed_value * 1442695041
	value = (value ^ (value >> 13)) * 1274126177
	value = value ^ (value >> 16)
	return float(value & 0x7fffffff) / 2147483647.0
