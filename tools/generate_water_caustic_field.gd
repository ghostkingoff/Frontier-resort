extends SceneTree
## Generate one seamless color-split Voronoi caustic texture.
## Motion is produced by two opposite texture panners in the shader.
## Run:
##   godot --headless --path . --script res://tools/generate_water_caustic_field.gd

const SIZE := 512
const CELL_COUNT := 13
const DISPERSION_PX := 2.0
const TAU_LOCAL := PI * 2.0
const OUTPUT_PATH := \
	"res://art/generated/water_channel_runtime/water_caustic_texture.png"
const AUDIT_PATH := \
	"res://art/generated/water_channel_runtime/water_caustic_texture_audit.json"

var local_x := PackedFloat32Array()
var local_y := PackedFloat32Array()
var drift_x := PackedFloat32Array()
var drift_y := PackedFloat32Array()
var drift_phase_x := PackedFloat32Array()
var drift_phase_y := PackedFloat32Array()
var weight_base := PackedFloat32Array()
var weight_amplitude := PackedFloat32Array()
var weight_phase := PackedFloat32Array()
var stretch_x := PackedFloat32Array()
var stretch_y := PackedFloat32Array()
var rotation := PackedFloat32Array()
var shape_phase_x := PackedFloat32Array()
var shape_phase_y := PackedFloat32Array()


func _initialize() -> void:
	_setup_cells()
	var values := _render_voronoi_field(0.0)
	var image := Image.create(
		SIZE,
		SIZE,
		false,
		Image.FORMAT_RGBA8)
	var dispersion := Vector2(1.0, 0.32).normalized() \
		* DISPERSION_PX / float(SIZE)
	for y in range(SIZE):
		var v := (float(y) + 0.5) / float(SIZE)
		for x in range(SIZE):
			var u := (float(x) + 0.5) / float(SIZE)
			var red := _sample_wrapped(
				values,
				u + dispersion.x,
				v + dispersion.y)
			var green := _sample_wrapped(values, u, v)
			var blue := _sample_wrapped(
				values,
				u - dispersion.x,
				v - dispersion.y)
			var core := maxf(red, maxf(green, blue))
			red = lerpf(red, core, 0.55)
			green = lerpf(green, core, 0.55)
			blue = lerpf(blue, core, 0.55)
			image.set_pixel(x, y, Color(red, green, blue, 1.0))
	var image_error := image.save_png(OUTPUT_PATH)
	var audit := {
		"generator": "res://tools/generate_water_caustic_field.gd",
		"license": "Original project-generated texture",
		"role": "single seamless color-split Voronoi caustic texture",
		"size": [SIZE, SIZE],
		"cell_count": CELL_COUNT,
		"junction_glow_strength": 0.82,
		"junction_radius": [0.018, 0.160],
		"rgb_dispersion_pixels": DISPERSION_PX,
		"runtime_motion": "two opposite panners combined with min()",
	}
	var audit_error := ERR_CANT_OPEN
	var audit_file := FileAccess.open(AUDIT_PATH, FileAccess.WRITE)
	if audit_file != null:
		audit_file.store_string(JSON.stringify(audit, "\t"))
		audit_file.close()
		audit_error = OK
	print("[water-caustic-texture] image=%s (%s)" % [
		OUTPUT_PATH,
		error_string(image_error),
	])
	print("[water-caustic-texture] audit=%s (%s)" % [
		AUDIT_PATH,
		error_string(audit_error),
	])
	quit(0 if image_error == OK and audit_error == OK else 1)


func _setup_cells() -> void:
	var count := CELL_COUNT * CELL_COUNT
	local_x.resize(count)
	local_y.resize(count)
	drift_x.resize(count)
	drift_y.resize(count)
	drift_phase_x.resize(count)
	drift_phase_y.resize(count)
	weight_base.resize(count)
	weight_amplitude.resize(count)
	weight_phase.resize(count)
	stretch_x.resize(count)
	stretch_y.resize(count)
	rotation.resize(count)
	shape_phase_x.resize(count)
	shape_phase_y.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x51A7C3
	for cell_y in range(CELL_COUNT):
		for cell_x in range(CELL_COUNT):
			var index := cell_y * CELL_COUNT + cell_x
			local_x[index] = 0.5 + rng.randf_range(-0.34, 0.34)
			local_y[index] = 0.5 + rng.randf_range(-0.34, 0.34)
			drift_x[index] = rng.randf_range(0.025, 0.070)
			drift_y[index] = rng.randf_range(0.025, 0.070)
			drift_phase_x[index] = rng.randf_range(0.0, TAU_LOCAL)
			drift_phase_y[index] = rng.randf_range(0.0, TAU_LOCAL)
			weight_base[index] = rng.randf_range(-0.15, 0.03)
			weight_amplitude[index] = rng.randf_range(0.015, 0.050)
			weight_phase[index] = rng.randf_range(0.0, TAU_LOCAL)
			stretch_x[index] = rng.randf_range(1.0, 1.28)
			stretch_y[index] = rng.randf_range(1.0, 1.28)
			rotation[index] = rng.randf_range(0.0, PI)
			shape_phase_x[index] = rng.randf_range(0.0, TAU_LOCAL)
			shape_phase_y[index] = rng.randf_range(0.0, TAU_LOCAL)


func _render_voronoi_field(phase_angle: float) -> PackedFloat32Array:
	var count := CELL_COUNT * CELL_COUNT
	var animated_x := PackedFloat32Array()
	var animated_y := PackedFloat32Array()
	var animated_weight := PackedFloat32Array()
	var inv_scale_x := PackedFloat32Array()
	var inv_scale_y := PackedFloat32Array()
	var cosine := PackedFloat32Array()
	var sine := PackedFloat32Array()
	animated_x.resize(count)
	animated_y.resize(count)
	animated_weight.resize(count)
	inv_scale_x.resize(count)
	inv_scale_y.resize(count)
	cosine.resize(count)
	sine.resize(count)
	for index in range(count):
		animated_x[index] = (
			local_x[index]
			+ drift_x[index] * sin(
				phase_angle + drift_phase_x[index]))
		animated_y[index] = (
			local_y[index]
			+ drift_y[index] * sin(
				phase_angle * 2.0 + drift_phase_y[index]))
		animated_weight[index] = (
			weight_base[index]
			+ weight_amplitude[index] * sin(
				phase_angle + weight_phase[index]))
		var sx := stretch_x[index] * (
			1.0 + 0.055 * sin(
				phase_angle + shape_phase_x[index]))
		var sy := stretch_y[index] * (
			1.0 + 0.055 * sin(
				phase_angle * 2.0 + shape_phase_y[index]))
		inv_scale_x[index] = 1.0 / maxf(sx, 0.5)
		inv_scale_y[index] = 1.0 / maxf(sy, 0.5)
		var current_rotation := (
			rotation[index]
			+ 0.045 * sin(
				phase_angle + shape_phase_y[index]))
		cosine[index] = cos(current_rotation)
		sine[index] = sin(current_rotation)
	var values := PackedFloat32Array()
	values.resize(SIZE * SIZE)
	for y in range(SIZE):
		var v := (float(y) + 0.5) / float(SIZE)
		for x in range(SIZE):
			var u := (float(x) + 0.5) / float(SIZE)
			var point := Vector2(u, v) * float(CELL_COUNT)
			var base_cell := Vector2i(
				floori(point.x),
				floori(point.y))
			var nearest := INF
			var second := INF
			var third := INF
			for oy in range(-1, 2):
				for ox in range(-1, 2):
					var raw_cell := base_cell + Vector2i(ox, oy)
					var wrapped := Vector2i(
						posmod(raw_cell.x, CELL_COUNT),
						posmod(raw_cell.y, CELL_COUNT))
					var index := wrapped.y * CELL_COUNT + wrapped.x
					var delta := Vector2(
						point.x
							- (float(raw_cell.x)
								+ animated_x[index]),
						point.y
							- (float(raw_cell.y)
								+ animated_y[index]))
					var rotated_x := (
						delta.x * cosine[index]
						+ delta.y * sine[index])
					var rotated_y := (
						-delta.x * sine[index]
						+ delta.y * cosine[index])
					var distance := (
						rotated_x * rotated_x
							* inv_scale_x[index]
							* inv_scale_x[index]
						+ rotated_y * rotated_y
							* inv_scale_y[index]
							* inv_scale_y[index]
						- animated_weight[index])
					if distance < nearest:
						third = second
						second = nearest
						nearest = distance
					elif distance < second:
						third = second
						second = distance
					elif distance < third:
						third = distance
			var border := (
				sqrt(maxf(second, 0.0))
				- sqrt(maxf(nearest, 0.0)))
			var edge := 1.0 - smoothstep(0.015, 0.105, border)
			var third_gap := (
				sqrt(maxf(third, 0.0))
				- sqrt(maxf(second, 0.0)))
			var junction_radius := (
				1.0 - smoothstep(0.018, 0.160, third_gap))
			var junction_glow := (
				(1.0 - smoothstep(0.085, 0.205, border))
				* junction_radius
				* 0.82)
			values[y * SIZE + x] = clampf(
				maxf(edge, junction_glow),
				0.0,
				1.0)
	return values


func _sample_wrapped(
		values: PackedFloat32Array,
		u: float,
		v: float) -> float:
	var x := fposmod(u, 1.0) * float(SIZE) - 0.5
	var y := fposmod(v, 1.0) * float(SIZE) - 0.5
	var x0 := floori(x)
	var y0 := floori(y)
	var tx := x - float(x0)
	var ty := y - float(y0)
	var xa := posmod(x0, SIZE)
	var ya := posmod(y0, SIZE)
	var xb := posmod(x0 + 1, SIZE)
	var yb := posmod(y0 + 1, SIZE)
	var top := lerpf(
		values[ya * SIZE + xa],
		values[ya * SIZE + xb],
		tx)
	var bottom := lerpf(
		values[yb * SIZE + xa],
		values[yb * SIZE + xb],
		tx)
	return lerpf(top, bottom, ty)
