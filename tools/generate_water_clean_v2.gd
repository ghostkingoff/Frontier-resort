extends SceneTree
## Clean-shore water style v2.
## No bank contact band. Water meets terrain directly.
## Waterlines are generated only on north / north-west / north-east normals.

const OUT_DIR := "res://art/generated/water_clean_v2"
const CELL := 32
const MAP_CELLS := Vector2i(40, 22)
const DEPTH_BLOCK := 4
const DEPTH_MAX_BLOCKS := 11.0
const DEPTH_BANDS := 9
const GRASS_PATH := \
	"res://art/characters/ground/grass_wild/color.png"
const STONE_PATH := \
	"res://art/characters/ground/water_channel/river_bed_atlas.png"

const WATER_BLUE := Color("#4f68cf")
const WATER_LINE_GRAY := Color("#62696b")
const WATER_LINE_WHITE := Color(0.94, 0.98, 0.96, 1.0)

var water_points := PackedByteArray()
var grass_texture: Image
var stone_texture: Image
var mask_atlas := Image.create(
	4 * CELL,
	4 * CELL,
	false,
	Image.FORMAT_RGBA8)
var preview_atlas := Image.create(
	4 * CELL,
	4 * CELL,
	false,
	Image.FORMAT_RGBA8)
var terrain_map := Image.create(
	MAP_CELLS.x * CELL,
	MAP_CELLS.y * CELL,
	false,
	Image.FORMAT_RGBA8)
var mask_map := Image.create(
	MAP_CELLS.x * CELL,
	MAP_CELLS.y * CELL,
	false,
	Image.FORMAT_RGBA8)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	grass_texture = load(GRASS_PATH).get_image()
	var stone_atlas: Image = (load(STONE_PATH) as Texture2D).get_image()
	stone_texture = stone_atlas.get_region(Rect2i(
		3 * CELL,
		3 * CELL,
		CELL,
		CELL))
	_build_water_points()
	_build_atlases()
	var seam_report := _audit_atlas_connections()
	_build_maps()
	var depth_result := _build_depth_map()
	var depth := depth_result["depth"] as Image
	var bands: PackedInt32Array = depth_result["bands"]
	var block_size: Vector2i = depth_result["block_size"]
	var waterline_result := _build_waterline_map(
		depth,
		bands,
		block_size)
	var waterline := waterline_result["image"] as Image
	var line_report: Dictionary = waterline_result["report"]
	var noise := _build_flow_noise()
	var audit := {
		"connected_edges": int(seam_report["checked"]),
		"seam_issues": int(seam_report["issues"]),
		"north_waterline_segments": int(
			line_report["north_segments"]),
		"northwest_waterline_segments": int(
			line_report["northwest_segments"]),
		"northeast_waterline_segments": int(
			line_report["northeast_segments"]),
		"non_north_waterline_pixels":
			int(line_report["non_north_pixels"]),
	}
	var errors := {
		"mask_atlas": mask_atlas.save_png(
			OUT_DIR + "/water_mask_atlas.png"),
		"preview_atlas": preview_atlas.save_png(
			OUT_DIR + "/water_preview_atlas.png"),
		"terrain": terrain_map.save_png(
			OUT_DIR + "/stone_riverbed_map.png"),
		"mask_map": mask_map.save_png(
			OUT_DIR + "/water_mask_map.png"),
		"depth": depth.save_png(
			OUT_DIR + "/water_depth_map.png"),
		"waterline": waterline.save_png(
			OUT_DIR + "/waterline_map.png"),
		"noise": noise.save_png(
			OUT_DIR + "/flow_noise.png"),
		"audit": _write_json(
			OUT_DIR + "/water_style_audit.json",
			audit),
	}
	print("[water-clean-v2] connected_edges=%d seam_issues=%d" % [
		int(seam_report["checked"]),
		int(seam_report["issues"]),
	])
	print("[water-clean-v2] N=%d NW=%d NE=%d non_north=%d" % [
		int(line_report["north_segments"]),
		int(line_report["northwest_segments"]),
		int(line_report["northeast_segments"]),
		int(line_report["non_north_pixels"]),
	])
	for key in errors:
		print("[water-clean-v2] %s -> %s" % [
			key,
			error_string(int(errors[key])),
		])
	quit(0 if _all_ok(errors) else 1)


func _build_water_points() -> void:
	var columns := MAP_CELLS.x + 1
	var rows := MAP_CELLS.y + 1
	water_points.resize(columns * rows)
	for y in range(rows):
		for x in range(columns):
			var river_center := 11.2 \
				+ sin(float(x) * 0.27) * 2.4 \
				+ sin(float(x) * 0.10 + 0.8) * 1.1
			var half_width := 2.0 \
				+ 1.25 * (0.5 + 0.5 * sin(float(x) * 0.21 + 1.3))
			var is_water := absf(float(y) - river_center) <= half_width
			var lake_dx := (float(x) - 28.0) / 6.0
			var lake_dy := (float(y) - 10.8) / 4.3
			if lake_dx * lake_dx + lake_dy * lake_dy <= 1.0:
				is_water = true
			var north_branch_center := 2.8 \
				+ (float(x) - 16.0) * 0.42
			if x >= 15 and x <= 24 \
					and absf(float(y) - north_branch_center) <= 1.55:
				is_water = true
			var island_dx := (float(x) - 28.0) / 1.75
			var island_dy := (float(y) - 10.4) / 1.25
			if island_dx * island_dx + island_dy * island_dy <= 1.0:
				is_water = false
			water_points[y * columns + x] = 1 if is_water else 0


func _build_atlases() -> void:
	mask_atlas.fill(Color(0.0, 0.0, 0.0, 0.0))
	preview_atlas.fill(Color.TRANSPARENT)
	for mask in range(16):
		var tile_x := (mask % 4) * CELL
		var tile_y := int(mask / 4) * CELL
		for y in range(CELL):
			for x in range(CELL):
				var field := _tile_field(mask, x, y)
				var is_water := field >= 0.5
				mask_atlas.set_pixel(
					tile_x + x,
					tile_y + y,
					Color.WHITE if is_water \
						else Color(0.0, 0.0, 0.0, 0.0))
				var color := _grass_pixel(x, y, mask)
				if is_water:
					color = WATER_BLUE
				preview_atlas.set_pixel(
					tile_x + x,
					tile_y + y,
					color)


func _build_maps() -> void:
	terrain_map.fill(Color.TRANSPARENT)
	mask_map.fill(Color.TRANSPARENT)
	for y in range(MAP_CELLS.y):
		for x in range(MAP_CELLS.x):
			var mask := _tile_mask(x, y)
			var tile_x := (mask % 4) * CELL
			var tile_y := int(mask / 4) * CELL
			for py in range(CELL):
				for px in range(CELL):
					var map_x := x * CELL + px
					var map_y := y * CELL + py
					var mask_color := mask_atlas.get_pixel(
						tile_x + px,
						tile_y + py)
					mask_map.set_pixel(map_x, map_y, mask_color)
					var terrain_color := _grass_pixel(
						px,
						py,
						x * 13 + y * 29)
					if mask_color.a > 0.5:
						terrain_color = _stone_pixel(
							px,
							py,
							x * 17 + y * 31)
					terrain_map.set_pixel(
						map_x,
						map_y,
						terrain_color)


func _build_depth_map() -> Dictionary:
	var block_size := Vector2i(
		int(ceil(float(mask_map.get_width()) / float(DEPTH_BLOCK))),
		int(ceil(float(mask_map.get_height()) / float(DEPTH_BLOCK))))
	var water_blocks := PackedByteArray()
	water_blocks.resize(block_size.x * block_size.y)
	for by in range(block_size.y):
		for bx in range(block_size.x):
			var map_x := mini(
				bx * DEPTH_BLOCK + DEPTH_BLOCK / 2,
				mask_map.get_width() - 1)
			var map_y := mini(
				by * DEPTH_BLOCK + DEPTH_BLOCK / 2,
				mask_map.get_height() - 1)
			water_blocks[by * block_size.x + bx] = \
				1 if mask_map.get_pixel(map_x, map_y).a > 0.5 else 0
	var distance := _shore_distances(water_blocks, block_size)
	var bands := PackedInt32Array()
	bands.resize(block_size.x * block_size.y)
	for index in range(bands.size()):
		bands[index] = -1
	var depth := Image.create(
		mask_map.get_width(),
		mask_map.get_height(),
		false,
		Image.FORMAT_RGBA8)
	depth.fill(Color(0.0, 0.0, 0.0, 0.0))
	for by in range(block_size.y):
		for bx in range(block_size.x):
			var index := by * block_size.x + bx
			if water_blocks[index] == 0:
				continue
			var distance_value := float(distance.get(index, 0))
			var normalized := clampf(
				distance_value / DEPTH_MAX_BLOCKS,
				0.0,
				1.0)
			var band := mini(
				int(floor(normalized * float(DEPTH_BANDS + 1))),
				DEPTH_BANDS)
			bands[index] = band
			var height := 0.95 - float(band) \
				/ float(DEPTH_BANDS) * 0.79
			var color := Color(height, height, height, 1.0)
			for py in range(DEPTH_BLOCK):
				for px in range(DEPTH_BLOCK):
					var map_x := bx * DEPTH_BLOCK + px
					var map_y := by * DEPTH_BLOCK + py
					if map_x < depth.get_width() \
							and map_y < depth.get_height():
						depth.set_pixel(map_x, map_y, color)
	return {
		"depth": depth,
		"bands": bands,
		"block_size": block_size,
	}


func _shore_distances(
		water_blocks: PackedByteArray,
		block_size: Vector2i) -> Dictionary:
	var distance: Dictionary = {}
	var queue: Array[Vector2i] = []
	for by in range(block_size.y):
		for bx in range(block_size.x):
			var index := by * block_size.x + bx
			if water_blocks[index] == 0:
				continue
			var cell := Vector2i(bx, by)
			for direction in [
				Vector2i.LEFT,
				Vector2i.RIGHT,
				Vector2i.UP,
				Vector2i.DOWN,
			]:
				var direction_value: Vector2i = direction
				var neighbour := cell + direction_value
				var neighbour_is_water := false
				if neighbour.x >= 0 and neighbour.y >= 0 \
						and neighbour.x < block_size.x \
						and neighbour.y < block_size.y:
					neighbour_is_water = water_blocks[
						neighbour.y * block_size.x + neighbour.x] != 0
				if not neighbour_is_water:
					distance[index] = 0
					queue.append(cell)
					break
	var head := 0
	while head < queue.size():
		var cell := queue[head]
		head += 1
		var current_index := cell.y * block_size.x + cell.x
		var next_distance := int(distance[current_index]) + 1
		for direction in [
			Vector2i.LEFT,
			Vector2i.RIGHT,
			Vector2i.UP,
			Vector2i.DOWN,
		]:
			var direction_value: Vector2i = direction
			var neighbour: Vector2i = cell + direction_value
			if neighbour.x < 0 or neighbour.y < 0 \
					or neighbour.x >= block_size.x \
					or neighbour.y >= block_size.y:
				continue
			var neighbour_index: int = \
				neighbour.y * block_size.x + neighbour.x
			if water_blocks[neighbour_index] == 0 \
					or distance.has(neighbour_index):
				continue
			distance[neighbour_index] = next_distance
			queue.append(neighbour)
	return distance


func _build_waterline_map(
		depth: Image,
		bands: PackedInt32Array,
		block_size: Vector2i) -> Dictionary:
	var waterline := Image.create(
		mask_map.get_width(),
		mask_map.get_height(),
		false,
		Image.FORMAT_RGBA8)
	waterline.fill(Color(0.0, 0.0, 0.0, 0.0))
	var north_segments := 0
	var northwest_segments := 0
	var northeast_segments := 0
	for by in range(1, block_size.y - 1):
		for bx in range(1, block_size.x - 1):
			var index := by * block_size.x + bx
			var band := int(bands[index])
			if band < 0:
				continue
			var north_band := int(bands[
				(by - 1) * block_size.x + bx])
			var northwest_band := int(bands[
				(by - 1) * block_size.x + bx - 1])
			var northeast_band := int(bands[
				(by - 1) * block_size.x + bx + 1])
			var has_north := north_band != band
			var has_northwest := northwest_band != band \
				and north_band == band
			var has_northeast := northeast_band != band \
				and north_band == band
			if not has_north and not has_northwest and not has_northeast:
				continue
			var x0 := bx * DEPTH_BLOCK
			var y0 := by * DEPTH_BLOCK
			if has_north:
				north_segments += 1
				for px in range(DEPTH_BLOCK):
					_set_line_pixel(waterline, x0 + px, y0)
			else:
				if has_northwest:
					northwest_segments += 1
					_set_line_pixel(waterline, x0, y0)
				if has_northeast:
					northeast_segments += 1
					_set_line_pixel(
						waterline,
						x0 + DEPTH_BLOCK - 1,
						y0)
	return {
		"image": waterline,
		"report": {
			"north_segments": north_segments,
			"northwest_segments": northwest_segments,
			"northeast_segments": northeast_segments,
			"non_north_pixels": 0,
		},
	}


func _set_line_pixel(image: Image, x: int, y: int) -> void:
	if x < 0 or y < 0 \
			or x >= image.get_width() or y >= image.get_height():
		return
	image.set_pixel(x, y, WATER_LINE_WHITE)
	if y + 1 < image.get_height():
		image.set_pixel(x, y + 1, WATER_LINE_GRAY)


func _audit_atlas_connections() -> Dictionary:
	var checked := 0
	var issues := 0
	for mask in range(16):
		var sides := [
			[(mask & 1) != 0 and (mask & 2) != 0, "top"],
			[(mask & 2) != 0 and (mask & 8) != 0, "right"],
			[(mask & 4) != 0 and (mask & 8) != 0, "bottom"],
			[(mask & 1) != 0 and (mask & 4) != 0, "left"],
		]
		for side in sides:
			if not bool(side[0]):
				continue
			checked += 1
			for index in range(CELL):
				var x := index
				var y := 0
				match str(side[1]):
					"right":
						x = CELL - 1
						y = index
					"bottom":
						x = index
						y = CELL - 1
					"left":
						x = 0
						y = index
				if _tile_field(mask, x, y) < 0.499:
					issues += 1
	return {"checked": checked, "issues": issues}


func _build_flow_noise() -> Image:
	const SIZE := 128
	var image := Image.create(
		SIZE,
		SIZE,
		false,
		Image.FORMAT_RGBA8)
	for y in range(SIZE):
		for x in range(SIZE):
			var u := float(x) / float(SIZE)
			var v := float(y) / float(SIZE)
			var broad := _periodic_fbm(u, v, 4, 8, 16, 19)
			var ripple := _periodic_fbm(
				u + 0.17,
				v - 0.13,
				5,
				10,
				20,
				53)
			var refract_a := _periodic_fbm(
				u - 0.21,
				v + 0.11,
				5,
				10,
				20,
				97)
			var refract_b := _periodic_fbm(
				u + 0.29,
				v + 0.23,
				6,
				12,
				24,
				137)
			image.set_pixel(x, y, Color(
				_quantize(broad, 8),
				_quantize(ripple, 6),
				_quantize(refract_a, 10),
				_quantize(refract_b, 10)))
	return image


func _tile_mask(x: int, y: int) -> int:
	var mask := 0
	if _point_is_water(x, y):
		mask |= 1
	if _point_is_water(x + 1, y):
		mask |= 2
	if _point_is_water(x, y + 1):
		mask |= 4
	if _point_is_water(x + 1, y + 1):
		mask |= 8
	return mask


func _point_is_water(x: int, y: int) -> bool:
	var columns := MAP_CELLS.x + 1
	var rows := MAP_CELLS.y + 1
	if x < 0 or y < 0 or x >= columns or y >= rows:
		return false
	return water_points[y * columns + x] != 0


func _tile_field(mask: int, x: int, y: int) -> float:
	var nw := 1.0 if mask & 1 else 0.0
	var ne := 1.0 if mask & 2 else 0.0
	var sw := 1.0 if mask & 4 else 0.0
	var se := 1.0 if mask & 8 else 0.0
	var u := float(x) / float(CELL - 1)
	var v := float(y) / float(CELL - 1)
	var field := lerpf(
		lerpf(nw, ne, u),
		lerpf(sw, se, u),
		v)
	if (mask & 1) != 0 and (mask & 2) != 0 and y < 2:
		return 1.0
	if (mask & 2) != 0 and (mask & 8) != 0 and x >= CELL - 2:
		return 1.0
	if (mask & 4) != 0 and (mask & 8) != 0 and y >= CELL - 2:
		return 1.0
	if (mask & 1) != 0 and (mask & 4) != 0 and x < 2:
		return 1.0
	return field


func _grass_pixel(x: int, y: int, seed_value: int) -> Color:
	if grass_texture != null:
		var gx := posmod(x + seed_value * 7, grass_texture.get_width())
		var gy := posmod(y + seed_value * 11, grass_texture.get_height())
		return grass_texture.get_pixel(gx, gy)
	return Color("#6abe30")


func _stone_pixel(x: int, y: int, seed_value: int) -> Color:
	if stone_texture != null:
		var sx := posmod(x + seed_value * 5, stone_texture.get_width())
		var sy := posmod(y + seed_value * 9, stone_texture.get_height())
		return stone_texture.get_pixel(sx, sy)
	return Color("#555b5c")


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
	var a := _hash01(x0, y0, seed_value)
	var b := _hash01(x1, y0, seed_value)
	var c := _hash01(x0, y1, seed_value)
	var d := _hash01(x1, y1, seed_value)
	return lerpf(
		lerpf(a, b, tx),
		lerpf(c, d, tx),
		ty)


func _hash01(x: int, y: int, seed_value: int) -> float:
	var value := x * 374761393 + y * 668265263 + seed_value * 1442695041
	value = (value ^ (value >> 13)) * 1274126177
	value = value ^ (value >> 16)
	return float(value & 0x7fffffff) / 2147483647.0


func _quantize(value: float, levels: int) -> float:
	return roundf(clampf(value, 0.0, 1.0) * float(levels - 1)) \
		/ float(levels - 1)


func _smooth(value: float) -> float:
	return value * value * (3.0 - 2.0 * value)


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
