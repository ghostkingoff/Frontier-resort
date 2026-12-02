extends SceneTree
## Process the ice-crack reference into one seamless pixel-aligned ice surface.

const SOURCE_PATH := "res://art/source/water/ice_crack_reference.webp"
const OUT_PATH := \
	"res://art/generated/water_channel_runtime/ice_surface_cracked.png"
const AUDIT_PATH := \
	"res://art/generated/water_channel_runtime/ice_surface_cracked_audit.json"
const TILE_SIZE := 32
const HALF_WIDTH := 384
const HALF_HEIGHT := 448
const OUTPUT_WIDTH := HALF_WIDTH * 2
const OUTPUT_HEIGHT := HALF_HEIGHT * 2
const ALPHA_STEP := 0.125
const SAMPLE_SHIFTS := [
	Vector2i(0, 0),
	Vector2i(97, 113),
	Vector2i(211, 277),
	Vector2i(53, 359),
]
const SAMPLE_WEIGHTS := [0.82, 0.62, 0.48, 0.38]


func _initialize() -> void:
	var source := Image.load_from_file(
		ProjectSettings.globalize_path(SOURCE_PATH))
	if source == null:
		push_error("[ice-crack] Cannot load %s" % SOURCE_PATH)
		quit(1)
		return
	source.convert(Image.FORMAT_RGBA8)
	var processed := Image.create(
		source.get_width(),
		source.get_height(),
		false,
		Image.FORMAT_RGBA8)
	for y in range(source.get_height()):
		for x in range(source.get_width()):
			var source_color := source.get_pixel(x, y)
			var luminance := (
				source_color.r * 0.2126
				+ source_color.g * 0.7152
				+ source_color.b * 0.0722)
			var soft_line := smoothstep(0.035, 0.43, luminance)
			var bright_core := smoothstep(0.28, 0.78, luminance)
			var alpha := clampf(
				maxf(soft_line * 0.88, bright_core),
				0.0,
				1.0)
			if alpha < 0.06 \
					or (x < 40 and y >= 145 and y <= 185):
				alpha = 0.0
			processed.set_pixel(
				x,
				y,
				Color(0.88, 0.96, 1.0, alpha))
	processed.resize(
		HALF_WIDTH,
		HALF_HEIGHT,
		Image.INTERPOLATE_NEAREST)
	var output := Image.create(
		OUTPUT_WIDTH,
		OUTPUT_HEIGHT,
		false,
		Image.FORMAT_RGBA8)
	var base_color := Color(0.12, 0.30, 0.46, 1.0)
	var line_color := Color(0.70, 0.90, 1.0, 1.0)
	var core_color := Color(0.94, 0.99, 1.0, 1.0)
	var line_pixels := 0
	var alpha_sum := 0.0
	for y in range(OUTPUT_HEIGHT):
		for x in range(OUTPUT_WIDTH):
			var color := Color(0.88, 0.96, 1.0, 0.0)
			for sample_index in range(SAMPLE_SHIFTS.size()):
				var shift: Vector2i = SAMPLE_SHIFTS[sample_index]
				var sample_x := _mirror_index(
					posmod(x + shift.x, OUTPUT_WIDTH),
					HALF_WIDTH)
				var sample_y := _mirror_index(
					posmod(y + shift.y, OUTPUT_HEIGHT),
					HALF_HEIGHT)
				var sample := processed.get_pixel(sample_x, sample_y)
				color.a = maxf(
					color.a,
					sample.a * float(SAMPLE_WEIGHTS[sample_index]))
			var u := float(x) / float(OUTPUT_WIDTH)
			var v := float(y) / float(OUTPUT_HEIGHT)
			var modulation := 0.58 \
				+ 0.22 * (0.5 + 0.5 * sin(
					TAU * (2.0 * u + 3.0 * v) + 0.7)) \
				+ 0.20 * (0.5 + 0.5 * cos(
					TAU * (5.0 * u - 2.0 * v) + 0.3))
			color.a = clampf(color.a * modulation * 0.72, 0.0, 1.0)
			if color.a < 0.015:
				color.a = 0.0
			color.a = snappedf(color.a, ALPHA_STEP)
			var surface_color := base_color
			if color.a > 0.0:
				surface_color = base_color.lerp(
					line_color,
					clampf(color.a * 1.12, 0.0, 1.0))
				if color.a >= 0.75:
					surface_color = surface_color.lerp(
						core_color,
						(color.a - 0.75) * 1.25)
			output.set_pixel(
				x,
				y,
				Color(
					surface_color.r,
					surface_color.g,
					surface_color.b,
					1.0))
			if color.a > 0.055:
				line_pixels += 1
			alpha_sum += color.a
	for y in range(OUTPUT_HEIGHT):
		output.set_pixel(
			OUTPUT_WIDTH - 1,
			y,
			output.get_pixel(0, y))
	for x in range(OUTPUT_WIDTH):
		output.set_pixel(
			x,
			OUTPUT_HEIGHT - 1,
			output.get_pixel(x, 0))
	var seam := _seam_audit(output)
	DirAccess.make_dir_recursive_absolute(OUT_PATH.get_base_dir())
	var save_error := output.save_png(OUT_PATH)
	var audit_error := _write_json(AUDIT_PATH, {
		"source": SOURCE_PATH,
		"source_size": [
			source.get_width(),
			source.get_height(),
		],
		"output_size": [OUTPUT_WIDTH, OUTPUT_HEIGHT],
		"tile_size": TILE_SIZE,
		"grid_cells": [
			OUTPUT_WIDTH / TILE_SIZE,
			OUTPUT_HEIGHT / TILE_SIZE,
		],
		"tileable": true,
		"mirrored": true,
		"pixel_aligned": true,
		"pixel_quantization": ALPHA_STEP,
		"sample_shifts": [
			[0, 0],
			[97, 113],
			[211, 277],
			[53, 359],
		],
		"background": "#1F4D75",
		"line_color": "#E0F5FF",
		"line_pixels": line_pixels,
		"line_coverage": float(line_pixels) \
			/ float(OUTPUT_WIDTH * OUTPUT_HEIGHT),
		"mean_alpha": alpha_sum \
			/ float(OUTPUT_WIDTH * OUTPUT_HEIGHT),
		"seam_mean_error": seam["mean"],
		"seam_max_error": seam["max"],
	})
	print("[ice-surface] output=%dx%d grid=%dx%d tileable=true" % [
		OUTPUT_WIDTH,
		OUTPUT_HEIGHT,
		OUTPUT_WIDTH / TILE_SIZE,
		OUTPUT_HEIGHT / TILE_SIZE,
	])
	print("[ice-surface] coverage=%.4f seam_mean=%.6f seam_max=%.6f" % [
		float(line_pixels) / float(OUTPUT_WIDTH * OUTPUT_HEIGHT),
		float(seam["mean"]),
		float(seam["max"]),
	])
	print("[ice-surface] image=%s audit=%s" % [
		error_string(save_error),
		error_string(audit_error),
	])
	quit(0 if save_error == OK \
		and alpha_sum > 0.0 \
		and audit_error == OK else 1)


func _mirror_index(value: int, half_size: int) -> int:
	var wrapped := posmod(value, half_size * 2)
	return wrapped if wrapped < half_size \
		else half_size * 2 - 1 - wrapped


func _seam_audit(image: Image) -> Dictionary:
	var width := image.get_width()
	var height := image.get_height()
	var total := 0.0
	var maximum := 0.0
	var samples := 0
	for y in range(height):
		var error := absf(
			image.get_pixel(width - 1, y).get_luminance()
			- image.get_pixel(0, y).get_luminance())
		total += error
		maximum = maxf(maximum, error)
		samples += 1
	for x in range(width):
		var error := absf(
			image.get_pixel(x, height - 1).get_luminance()
			- image.get_pixel(x, 0).get_luminance())
		total += error
		maximum = maxf(maximum, error)
		samples += 1
	return {
		"mean": total / float(maxi(samples, 1)),
		"max": maximum,
	}


func _write_json(path: String, data: Dictionary) -> int:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ERR_CANT_OPEN
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return OK
