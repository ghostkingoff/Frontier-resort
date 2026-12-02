extends SceneTree
## Generates a tutorial-faithful top-down water asset set.
## Structure: 16-tile bank atlas + composed riverbed + depth map + highlight map.
## Run:
##   godot --headless --path . --script res://tools/generate_tutorial_water_assets.gd

const OUT_DIR := "res://art/generated/water_tutorial"
const CELL := 32
const ATLAS_COLS := 4
const ATLAS_ROWS := 4
const MAP_CELLS := Vector2i(40, 22)
const DEPTH_BLOCK := 4
const DEPTH_MAX_BLOCKS := 10.0
const DEPTH_BANDS := 7
const TEXTURE_SEED := 7
const CONNECTED_EDGE_MARGIN := 2
const GRASS_PATH := \
	"res://art/characters/ground/grass_wild/color.png"

const GRASS_DARK := Color("#1b6819")
const GRASS_MID := Color("#277818")
const GRASS_LIGHT := Color("#459719")
const GRASS_HIGHLIGHT := Color("#57a719")
const DIRT_DARK := Color("#342c24")
const DIRT_MID := Color("#685540")
const DIRT_LIGHT := Color("#8a7353")
const STONE_DARK := Color("#393738")
const STONE_MID := Color("#5b5d64")
const STONE_LIGHT := Color("#73747b")
const BED_DARK := Color("#34383a")
const BED_MID := Color("#555b5c")
const BED_LIGHT := Color("#737a79")
const WATER_RIM := Color("#182c38")
const HIGHLIGHT_WHITE := Color(0.86, 0.96, 0.96, 1.0)

var water_cells := PackedByteArray()
var grass_texture: Image
var atlas := Image.create(
	ATLAS_COLS * CELL,
	ATLAS_ROWS * CELL,
	false,
	Image.FORMAT_RGBA8)
var riverbed := Image.create(
	MAP_CELLS.x * CELL,
	MAP_CELLS.y * CELL,
	false,
	Image.FORMAT_RGBA8)
var shape_mask := Image.create(
	MAP_CELLS.x * CELL,
	MAP_CELLS.y * CELL,
	false,
	Image.FORMAT_RGBA8)


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	grass_texture = load(GRASS_PATH).get_image()
	atlas.fill(Color.TRANSPARENT)
	riverbed.fill(Color("#1b6819"))
	shape_mask.fill(Color.BLACK)
	_build_water_cells()
	var water_count := 0
	for value in water_cells:
		water_count += int(value)
	print("[tutorial-water-assets] water_cells=%d masks=%d,%d,%d" % [
		water_count,
		_tile_mask(20, 10),
		_tile_mask(25, 10),
		_tile_mask(28, 10),
	])
	for mask in range(16):
		_render_atlas_tile(mask)
	var seam_report := _audit_connected_edges()
	print("[tutorial-water-assets] connected_edges=%d seam_issues=%d" % [
		int(seam_report["checked"]),
		int(seam_report["issues"]),
	])
	_compose_river()
	var depth_result := _build_depth_map()
	var depth := depth_result["depth"] as Image
	var depth_levels: PackedInt32Array = depth_result["levels"]
	var block_size: Vector2i = depth_result["block_size"]
	var highlight := _build_highlight_map(
		depth_levels,
		block_size)
	var waterline_report := _audit_waterlines(
		depth_levels,
		block_size,
		highlight)
	print("[tutorial-water-assets] north_waterline_segments=%d south=%d west=%d east=%d southwest=%d southeast=%d" % [
		int(waterline_report["north_segments"]),
		int(waterline_report["south_pixels"]),
		int(waterline_report["west_pixels"]),
		int(waterline_report["east_pixels"]),
		int(waterline_report["southwest_pixels"]),
		int(waterline_report["southeast_pixels"]),
	])
	var noise := _build_flow_noise()
	var audit_path := OUT_DIR + "/water_asset_audit.json"
	var audit_file := FileAccess.open(audit_path, FileAccess.WRITE)
	var audit_error := ERR_CANT_OPEN
	if audit_file != null:
		audit_file.store_string(JSON.stringify({
			"connected_edges": int(seam_report["checked"]),
			"seam_issues": int(seam_report["issues"]),
			"north_waterline_segments":
				int(waterline_report["north_segments"]),
			"south_waterline_pixels":
				int(waterline_report["south_pixels"]),
			"west_waterline_pixels":
				int(waterline_report["west_pixels"]),
			"east_waterline_pixels":
				int(waterline_report["east_pixels"]),
			"southwest_waterline_pixels":
				int(waterline_report["southwest_pixels"]),
			"southeast_waterline_pixels":
				int(waterline_report["southeast_pixels"]),
		}, "\t"))
		audit_file.close()
		audit_error = OK
	var errors := {
		"atlas": atlas.save_png(OUT_DIR + "/river_bed_atlas.png"),
		"riverbed": riverbed.save_png(OUT_DIR + "/river_bed_map.png"),
		"mask": shape_mask.save_png(OUT_DIR + "/river_shape_mask.png"),
		"depth": depth.save_png(OUT_DIR + "/river_depth_map.png"),
		"highlight": highlight.save_png(
			OUT_DIR + "/river_highlight_map.png"),
		"noise": noise.save_png(OUT_DIR + "/flow_noise.png"),
		"audit": audit_error,
	}
	print("[tutorial-water-assets] map=%dx%d depth_bands=%d" % [
		riverbed.get_width(),
		riverbed.get_height(),
		DEPTH_BANDS + 1,
	])
	for key in errors:
		print("[tutorial-water-assets] %s -> %s" % [
			key,
			error_string(int(errors[key])),
		])
	var ok := true
	for value in errors.values():
		if int(value) != OK:
			ok = false
	quit(0 if ok else 1)


func _build_water_cells() -> void:
	var point_columns := MAP_CELLS.x + 1
	var point_rows := MAP_CELLS.y + 1
	water_cells.resize(point_columns * point_rows)
	for y in range(point_rows):
		for x in range(point_columns):
			var river_center := 10.0 \
				+ sin(float(x) * 0.31) * 2.25 \
				+ sin(float(x) * 0.13 + 1.2) * 1.15
			var half_width := 1.8 \
				+ 1.35 * (0.5 + 0.5 * sin(float(x) * 0.19 + 0.4))
			var is_water := absf(float(y) - river_center) <= half_width
			# 右侧扩展成不规则湖泊，制造多层水深。
			var lake_dx := (float(x) - 27.0) / 6.2
			var lake_dy := (float(y) - 10.5) / 4.4
			if lake_dx * lake_dx + lake_dy * lake_dy <= 1.0:
				is_water = true
			# 左上支流。
			var branch_dx := (float(x) - 16.0)
			var branch_center := 2.5 + branch_dx * 0.43
			if x >= 15 and x <= 24 \
					and absf(float(y) - branch_center) <= 1.45:
				is_water = true
			# 湖心石岛。
			var island_dx := (float(x) - 28.0) / 1.7
			var island_dy := (float(y) - 10.0) / 1.15
			if island_dx * island_dx + island_dy * island_dy <= 1.0:
				is_water = false
			water_cells[y * point_columns + x] = 1 if is_water else 0


func _render_atlas_tile(mask: int) -> void:
	var tile_x := (mask % ATLAS_COLS) * CELL
	var tile_y := int(mask / ATLAS_COLS) * CELL
	for y in range(CELL):
		for x in range(CELL):
			var water_fraction := _tile_water_fraction(mask, x, y)
			water_fraction = _enforce_connected_margins(
				mask,
				x,
				y,
				water_fraction)
			var color := _riverbed_pixel(
				water_fraction,
				x,
				y,
				TEXTURE_SEED)
			atlas.set_pixel(tile_x + x, tile_y + y, color)


func _enforce_connected_margins(
		mask: int,
		x: int,
		y: int,
		water_fraction: float) -> float:
	var result := water_fraction
	if (mask & 1) != 0 and (mask & 2) != 0 \
			and y < CONNECTED_EDGE_MARGIN:
		result = 1.0
	if (mask & 2) != 0 and (mask & 8) != 0 \
			and x >= CELL - CONNECTED_EDGE_MARGIN:
		result = 1.0
	if (mask & 4) != 0 and (mask & 8) != 0 \
			and y >= CELL - CONNECTED_EDGE_MARGIN:
		result = 1.0
	if (mask & 1) != 0 and (mask & 4) != 0 \
			and x < CONNECTED_EDGE_MARGIN:
		result = 1.0
	return result


func _audit_connected_edges() -> Dictionary:
	var checked := 0
	var issues := 0
	for mask in range(16):
		var connected_sides := [
			[(mask & 1) != 0 and (mask & 2) != 0, "top"],
			[(mask & 2) != 0 and (mask & 8) != 0, "right"],
			[(mask & 4) != 0 and (mask & 8) != 0, "bottom"],
			[(mask & 1) != 0 and (mask & 4) != 0, "left"],
		]
		for side in connected_sides:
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
				var water_fraction := _tile_water_fraction(mask, x, y)
				water_fraction = _enforce_connected_margins(
					mask,
					x,
					y,
					water_fraction)
				if water_fraction < 0.999:
					issues += 1
	return {
		"checked": checked,
		"issues": issues,
	}


func _compose_river() -> void:
	for y in range(MAP_CELLS.y):
		for x in range(MAP_CELLS.x):
			var mask := _tile_mask(x, y)
			var atlas_x := (mask % ATLAS_COLS) * CELL
			var atlas_y := int(mask / ATLAS_COLS) * CELL
			for py in range(CELL):
				for px in range(CELL):
					var map_x := x * CELL + px
					var map_y := y * CELL + py
					var color := atlas.get_pixel(
						atlas_x + px,
						atlas_y + py)
					riverbed.set_pixel(map_x, map_y, color)
					var water_fraction := _tile_water_fraction(
						mask,
						px,
						py)
					water_fraction = _enforce_connected_margins(
						mask,
						px,
						py,
						water_fraction)
					shape_mask.set_pixel(
						map_x,
						map_y,
						Color.WHITE if water_fraction >= 0.67 \
							else Color.BLACK)


func _build_depth_map() -> Dictionary:
	var block_size := Vector2i(
		int(ceil(float(riverbed.get_width()) / float(DEPTH_BLOCK))),
		int(ceil(float(riverbed.get_height()) / float(DEPTH_BLOCK))))
	var water_blocks := PackedByteArray()
	water_blocks.resize(block_size.x * block_size.y)
	for by in range(block_size.y):
		for bx in range(block_size.x):
			var map_x := mini(
				bx * DEPTH_BLOCK + DEPTH_BLOCK / 2,
				shape_mask.get_width() - 1)
			var map_y := mini(
				by * DEPTH_BLOCK + DEPTH_BLOCK / 2,
				shape_mask.get_height() - 1)
			water_blocks[by * block_size.x + bx] = \
				1 if shape_mask.get_pixel(map_x, map_y).r > 0.5 else 0
	var distance := _block_shore_distances(
		water_blocks,
		block_size)
	var south_distance := _directional_shore_distances(
		water_blocks,
		block_size,
		Vector2i.DOWN)
	var levels := PackedInt32Array()
	levels.resize(block_size.x * block_size.y)
	for index in range(levels.size()):
		levels[index] = -1
	var depth := Image.create(
		riverbed.get_width(),
		riverbed.get_height(),
		false,
		Image.FORMAT_RGBA8)
	depth.fill(Color(0.0, 0.0, 0.0, 0.0))
	for by in range(block_size.y):
		for bx in range(block_size.x):
			var index := by * block_size.x + bx
			if water_blocks[index] == 0:
				continue
			var distance_value := float(distance.get(index, 0))
			var south_distance_value := float(
				south_distance.get(index, 1_000_000))
			var normalized := clampf(
				distance_value / DEPTH_MAX_BLOCKS,
				0.0,
				1.0)
			var band := mini(
				int(floor(normalized * float(DEPTH_BANDS + 1))),
				DEPTH_BANDS)
			# 南岸是最近岸时使用陡切：岸边保留薄水层，
			# 下一段立即进入深水，不生成连续浅坡层级。
			if south_distance_value <= distance_value \
					and south_distance_value > 0.5:
				band = DEPTH_BANDS
			levels[index] = band
			# 岸边高、湖心低。水位高于河床高度时该位置被水覆盖。
			var height := 0.94 - float(band) / float(DEPTH_BANDS) * 0.76
			var color := Color(height, height, height, 1.0)
			for py in range(DEPTH_BLOCK):
				for px in range(DEPTH_BLOCK):
					var map_x := bx * DEPTH_BLOCK + px
					var map_y := by * DEPTH_BLOCK + py
					if map_x >= depth.get_width() \
							or map_y >= depth.get_height():
						continue
					depth.set_pixel(map_x, map_y, color)
	return {
		"depth": depth,
		"levels": levels,
		"block_size": block_size,
	}


func _block_shore_distances(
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
				var neighbour: Vector2i = cell + direction_value
				var is_water := false
				if neighbour.x >= 0 and neighbour.y >= 0 \
						and neighbour.x < block_size.x \
						and neighbour.y < block_size.y:
					is_water = water_blocks[
						neighbour.y * block_size.x + neighbour.x] != 0
				if not is_water:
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


func _directional_shore_distances(
		water_blocks: PackedByteArray,
		block_size: Vector2i,
		land_direction: Vector2i) -> Dictionary:
	var distance: Dictionary = {}
	var queue: Array[Vector2i] = []
	for by in range(block_size.y):
		for bx in range(block_size.x):
			var index := by * block_size.x + bx
			if water_blocks[index] == 0:
				continue
			var neighbour := Vector2i(bx, by) + land_direction
			var neighbour_is_water := false
			if neighbour.x >= 0 and neighbour.y >= 0 \
					and neighbour.x < block_size.x \
					and neighbour.y < block_size.y:
				neighbour_is_water = water_blocks[
					neighbour.y * block_size.x + neighbour.x] != 0
			if not neighbour_is_water:
				distance[index] = 0
				queue.append(Vector2i(bx, by))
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


func _build_highlight_map(
		levels: PackedInt32Array,
		block_size: Vector2i) -> Image:
	var highlight := Image.create(
		riverbed.get_width(),
		riverbed.get_height(),
		false,
		Image.FORMAT_RGBA8)
	highlight.fill(Color(0.0, 0.0, 0.0, 0.0))
	for by in range(block_size.y):
		for bx in range(block_size.x):
			var index := by * block_size.x + bx
			var level := int(levels[index])
			if level < 0:
				continue
			var north := Vector2i(bx, by - 1)
			var north_level := -1
			if north.x >= 0 and north.y >= 0 \
					and north.x < block_size.x \
					and north.y < block_size.y:
				north_level = int(levels[
					north.y * block_size.x + north.x])
			if north_level == level:
				continue
			if (bx * 5 + by * 7 + level * 3) % 11 > 7:
				continue
			# 教程方案只保留朝北的水位线；南侧不绘制任何水位线。
			_draw_highlight_edge(
				highlight,
				bx,
				by,
				Vector2i.UP,
				level)
	return highlight


func _audit_waterlines(
		levels: PackedInt32Array,
		block_size: Vector2i,
		image: Image) -> Dictionary:
	var north_segments := 0
	var south_pixels := 0
	var west_pixels := 0
	var east_pixels := 0
	var southwest_pixels := 0
	var southeast_pixels := 0
	for by in range(block_size.y):
		for bx in range(block_size.x):
			var index := by * block_size.x + bx
			var level := int(levels[index])
			if level < 0:
				continue
			var cell := Vector2i(bx, by)
			var x0 := bx * DEPTH_BLOCK
			var y0 := by * DEPTH_BLOCK
			for side in [
				[Vector2i.UP, "north"],
				[Vector2i.DOWN, "south"],
				[Vector2i.LEFT, "west"],
				[Vector2i.RIGHT, "east"],
				[Vector2i(-1, 1), "southwest"],
				[Vector2i(1, 1), "southeast"],
			]:
				var direction_value: Vector2i = side[0]
				var neighbour := cell + direction_value
				var neighbour_level := -1
				if neighbour.x >= 0 and neighbour.y >= 0 \
						and neighbour.x < block_size.x \
						and neighbour.y < block_size.y:
					neighbour_level = int(levels[
						neighbour.y * block_size.x + neighbour.x])
				if neighbour_level == level:
					continue
				var line_found := false
				for pixel in range(DEPTH_BLOCK):
					var sample_x := x0 + pixel
					var sample_y := y0 + pixel
					match str(side[1]):
						"south":
							sample_y = y0 + DEPTH_BLOCK - 1
							if image.get_pixel(sample_x, sample_y).a > 0.01:
								south_pixels += 1
						"west":
							if pixel == 0:
								continue
							sample_x = x0
							if image.get_pixel(sample_x, sample_y).a > 0.01:
								west_pixels += 1
						"east":
							if pixel == 0:
								continue
							sample_x = x0 + DEPTH_BLOCK - 1
							if image.get_pixel(sample_x, sample_y).a > 0.01:
								east_pixels += 1
						"southwest":
							if image.get_pixel(
									x0,
									y0 + DEPTH_BLOCK - 1).a > 0.01:
								southwest_pixels += 1
						"southeast":
							if image.get_pixel(
									x0 + DEPTH_BLOCK - 1,
									y0 + DEPTH_BLOCK - 1).a > 0.01:
								southeast_pixels += 1
						_:
							sample_y = y0
							if image.get_pixel(sample_x, sample_y).a > 0.01:
								line_found = true
				if str(side[1]) == "north" and line_found:
					north_segments += 1
	return {
		"north_segments": north_segments,
		"south_pixels": south_pixels,
		"west_pixels": west_pixels,
		"east_pixels": east_pixels,
		"southwest_pixels": southwest_pixels,
		"southeast_pixels": southeast_pixels,
	}


func _draw_highlight_edge(
		image: Image,
		block_x: int,
		block_y: int,
		direction: Vector2i,
		level: int) -> void:
	var x0 := block_x * DEPTH_BLOCK
	var y0 := block_y * DEPTH_BLOCK
	var color := HIGHLIGHT_WHITE
	color.a = 0.82 if level < 5 else 0.66
	if direction.x < 0:
		for y in range(DEPTH_BLOCK):
			_set_highlight_pixel(image, x0, y0 + y, color)
	elif direction.x > 0:
		for y in range(DEPTH_BLOCK):
			_set_highlight_pixel(image, x0 + DEPTH_BLOCK - 1, y0 + y, color)
	elif direction.y < 0:
		for x in range(DEPTH_BLOCK):
			_set_highlight_pixel(image, x0 + x, y0, color)
	else:
		for x in range(DEPTH_BLOCK):
			_set_highlight_pixel(
				image,
				x0 + x,
				y0 + DEPTH_BLOCK - 1,
				color)


func _set_highlight_pixel(
		image: Image,
		x: int,
		y: int,
		color: Color) -> void:
	if x < 0 or y < 0 or x >= image.get_width() or y >= image.get_height():
		return
	image.set_pixel(x, y, color)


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
			var wave_a := _periodic_fbm(u, v, 4, 8, 16, 17)
			var wave_b := _periodic_fbm(u, v, 5, 10, 20, 41)
			var caustic := _periodic_fbm(
				u + 0.19,
				v - 0.11,
				6,
				12,
				24,
				73)
			var refract_a := _periodic_fbm(
				u - 0.23,
				v + 0.17,
				5,
				10,
				20,
				109)
			var refract_b := _periodic_fbm(
				u + 0.31,
				v + 0.27,
				6,
				12,
				24,
				151)
			image.set_pixel(x, y, Color(
				_quantize(wave_a * 0.65 + wave_b * 0.35, 8),
				_quantize(pow(clampf(
					1.0 - absf(caustic * 2.0 - 1.0),
					0.0,
					1.0), 4.0), 6),
				_quantize(refract_a, 10),
				_quantize(refract_b, 10)))
	return image


func _riverbed_pixel(
		water_fraction: float,
		x: int,
		y: int,
		seed_value: int) -> Color:
	var grain := _hash01(x / 2, y / 2, seed_value)
	if water_fraction >= 0.76:
		var bed := BED_MID
		if grain > 0.78:
			bed = BED_LIGHT
		elif grain < 0.24:
			bed = BED_DARK
		if _hash01(x / 3, y / 3, seed_value + 31) > 0.91:
			bed = STONE_MID
		return bed
	if water_fraction >= 0.66:
		return WATER_RIM
	if water_fraction >= 0.22:
		if grain > 0.74:
			return DIRT_LIGHT
		if grain < 0.24:
			return DIRT_DARK
		if grain > 0.62:
			return STONE_DARK
		return DIRT_MID
	if grass_texture != null:
		var grass_x := posmod(x + seed_value * 7, grass_texture.get_width())
		var grass_y := posmod(y + seed_value * 11, grass_texture.get_height())
		return grass_texture.get_pixel(grass_x, grass_y)
	var grass_grain := _hash01(x / 4, y / 3, seed_value + 131)
	if grass_grain > 0.90:
		return GRASS_HIGHLIGHT
	if grass_grain > 0.58:
		return GRASS_LIGHT
	if grass_grain > 0.24:
		return GRASS_MID
	return GRASS_DARK


func _tile_water_fraction(mask: int, x: int, y: int) -> float:
	var nw := 1.0 if mask & 1 else 0.0
	var ne := 1.0 if mask & 2 else 0.0
	var sw := 1.0 if mask & 4 else 0.0
	var se := 1.0 if mask & 8 else 0.0
	var u := float(x) / float(CELL - 1)
	var v := float(y) / float(CELL - 1)
	var west_water := (nw + sw) * 0.5
	var east_water := (ne + se) * 0.5
	var west_bank_strength := clampf(
		east_water - west_water,
		0.0,
		1.0)
	var east_bank_strength := clampf(
		west_water - east_water,
		0.0,
		1.0)
	var field_u := u
	if west_bank_strength > 0.0:
		var west_u := 1.0 - pow(
			1.0 - u,
			1.0 + west_bank_strength)
		field_u = lerpf(u, west_u, west_bank_strength)
	elif east_bank_strength > 0.0:
		var east_u := pow(
			u,
			1.0 + east_bank_strength)
		field_u = lerpf(u, east_u, east_bank_strength)
	# 正俯视下，只强化压缩水体南侧（上方是水、下方是地）的岸带。
	# 西、东、南及两个南角统一使用窄岸，北侧保留正常渐变。
	var upper_water := (nw + ne) * 0.5
	var lower_water := (sw + se) * 0.5
	var lower_bank_strength := clampf(
		upper_water - lower_water,
		0.0,
		1.0)
	var lower_v := pow(
		v,
		1.0 + lower_bank_strength)
	var field_v := lerpf(v, lower_v, lower_bank_strength)
	var field := lerpf(
		lerpf(nw, ne, field_u),
		lerpf(sw, se, field_u),
		field_v)
	return field


func _tile_mask(x: int, y: int) -> int:
	var mask := 0
	if _is_water_point(x, y):
		mask |= 1
	if _is_water_point(x + 1, y):
		mask |= 2
	if _is_water_point(x, y + 1):
		mask |= 4
	if _is_water_point(x + 1, y + 1):
		mask |= 8
	return mask


func _is_water_point(x: int, y: int) -> bool:
	var point_columns := MAP_CELLS.x + 1
	var point_rows := MAP_CELLS.y + 1
	if x < 0 or y < 0 or x >= point_columns or y >= point_rows:
		return false
	return water_cells[y * point_columns + x] != 0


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


func _smoothstep(edge0: float, edge1: float, value: float) -> float:
	var t := clampf(
		(value - edge0) / maxf(edge1 - edge0, 0.0001),
		0.0,
		1.0)
	return _smooth(t)
