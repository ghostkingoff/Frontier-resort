class_name GrassField
extends Node2D
## Continuous, world-space grass rendering for one reusable ground profile.
##
## Logical cells are used only as an eligibility mask. Grass roots, long/short
## regions, density and wind travel are derived from continuous world space.

signal load_completed

const CELL := 32
const LANE_HEIGHT_PX := 8.0
const WATER_EDGE_INSET_PX := 5.0
const BUILDING_MASK_PIXEL_PX := 8
const BUILDING_MASK_SIZE := Vector2i(512, 320)
const FIELD_NOISE_SIZE := Vector2i(256, 160)
const ATLAS_FRAME_SIZE := Vector2i(24, 32)
const ATLAS_FRAME_COUNT := 4
const BASE_SHADER := preload(
	"res://shaders/grass_field/grass_field_base.gdshader")
const BLADE_SHADER := preload(
	"res://shaders/grass_field/grass_blade.gdshader")

var profile: GrassFieldProfile
var field_size_cells := Vector2i.ZERO
var field_size_px := Vector2.ZERO
var base_material: ShaderMaterial
var blade_material: ShaderMaterial
var blade_atlas: ImageTexture
var _field_image: Image
var _field_texture: ImageTexture
var _eligibility_image: Image
var _eligibility_texture: ImageTexture
var _base_eligibility_image: Image
var _base_eligibility_texture: ImageTexture
var _building_occlusion_image: Image
var _building_occlusion_texture: ImageTexture
var _base_rect: ColorRect
var _chunk_root: Node2D
var _blade_parent: Node2D
var _chunks: Dictionary = {}
var _water_cells: Dictionary = {}
var _chunk_size_cells := 16
var _chunk_size_px := 512
var _lane_width_px := 128.0
var _chunk_grid_size := Vector2i.ZERO
var _season_id := "spring"
var _season_density_multiplier := 1.0
var _season_height_scale := 1.0
var _quad_mesh: QuadMesh
var _active_lanes: Dictionary = {}
var _async_loading := false
var _loaded := false
var _season_rebuild_pending := false
var _render_chunk_rect := Rect2()
var _has_render_chunk_rect := false
var _debug_chunk_build_count := 0
var _generated_instance_cells: Dictionary = {}


func configure(
		size_cells: Vector2i,
		new_profile: GrassFieldProfile = null) -> void:
	_initialize_configuration(size_cells, new_profile)
	_build_field_noise()
	_build_eligibility_mask()
	_build_building_occlusion_mask()
	_build_blade_atlas()
	_create_base_layer()
	_create_chunk_root()
	apply_season("spring")
	_loaded = true
	process_priority = 100
	set_process(true)


func configure_async(
		size_cells: Vector2i,
		world: Node,
		new_profile: GrassFieldProfile = null,
		season_id: String = "spring") -> void:
	_initialize_configuration(size_cells, new_profile)
	_async_loading = true
	_loaded = false
	set_process(false)
	await _build_field_noise_async()
	if not is_inside_tree():
		return
	_build_eligibility_mask()
	_build_building_occlusion_mask()
	_build_blade_atlas()
	_create_base_layer()
	_create_chunk_root()
	apply_season(season_id)
	await _rebuild_from_world_async(world)
	if not is_inside_tree():
		return
	await _rebuild_building_occlusion_async(world)
	if not is_inside_tree():
		return
	if _season_rebuild_pending:
		_season_rebuild_pending = false
		await _rebuild_all_chunks_async()
	_async_loading = false
	_loaded = true
	process_priority = 100
	set_process(true)
	load_completed.emit()


func is_loaded() -> bool:
	return _loaded


func is_loading_async() -> bool:
	return _async_loading


func _initialize_configuration(
		size_cells: Vector2i,
		new_profile: GrassFieldProfile = null) -> void:
	field_size_cells = size_cells
	field_size_px = Vector2(size_cells * CELL)
	profile = new_profile if new_profile != null else GrassFieldProfile.new()
	_chunk_size_cells = clampi(profile.chunk_cells, 4, 64)
	_chunk_size_px = _chunk_size_cells * CELL
	_lane_width_px = float(profile.render_column_cells * CELL)
	_chunk_grid_size = Vector2i(
		ceili(float(field_size_cells.x) / float(_chunk_size_cells)),
		ceili(float(field_size_cells.y) / float(_chunk_size_cells)))
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = Vector2.ONE


func get_surface_materials() -> Array[ShaderMaterial]:
	var materials: Array[ShaderMaterial] = []
	if base_material != null:
		materials.append(base_material)
	if blade_material != null:
		materials.append(blade_material)
	return materials


func get_base_material() -> ShaderMaterial:
	return base_material


func get_blade_material() -> ShaderMaterial:
	return blade_material


func attach_to_y_sort(parent: Node2D) -> void:
	if parent == null:
		return
	_blade_parent = parent
	for lane in _chunks.values():
		var lane_item := lane as MultiMeshInstance2D
		if lane_item != null and lane_item.get_parent() != parent:
			lane_item.reparent(parent, true)


func set_render_chunk_rect(world_rect: Rect2) -> void:
	_render_chunk_rect = world_rect
	_has_render_chunk_rect = world_rect.size.x > 0.0 \
		and world_rect.size.y > 0.0


func apply_season(season_id: String) -> void:
	var next_season := season_id \
		if season_id in ["spring", "summer", "autumn", "winter"] \
		else "spring"
	if profile == null:
		return
	var season_changed := next_season != _season_id
	_season_id = next_season
	_season_density_multiplier = profile.density_multiplier_for_season(
		_season_id)
	_season_height_scale = profile.height_scale_for_season(_season_id)
	var palette := profile.palette_for_season(_season_id)
	if base_material != null:
		base_material.set_shader_parameter(
			"grass_ground_dark",
			palette["ground_dark"])
		base_material.set_shader_parameter(
			"grass_ground_mid",
			palette["ground_mid"])
		base_material.set_shader_parameter(
			"grass_ground_light",
			palette["ground_light"])
	if blade_material != null:
		blade_material.set_shader_parameter(
			"grass_blade_dark",
			palette["blade_dark"])
		blade_material.set_shader_parameter(
			"grass_blade_light",
			palette["blade_light"])
		_sync_wind_field_state()
	if season_changed and not _chunks.is_empty():
		if _async_loading:
			_season_rebuild_pending = true
		else:
			_rebuild_all_chunks()


func rebuild_from_world(world: Node) -> void:
	if world == null or _eligibility_image == null:
		return
	_water_cells.clear()
	for y in range(field_size_cells.y):
		for x in range(field_size_cells.x):
			var cell := Vector2i(x, y)
			var is_water := world.has_method("is_water_cell") \
				and bool(world.call("is_water_cell", cell))
			if is_water:
				_water_cells[cell] = true
			var ground_eligible := _is_world_ground_eligible(world, cell)
			var blade_eligible := _is_world_cell_eligible(world, cell)
			_eligibility_image.set_pixel(
				x,
				y,
				Color.WHITE if blade_eligible else Color.BLACK)
			_base_eligibility_image.set_pixel(
				x,
				y,
				Color.WHITE if ground_eligible else Color.BLACK)
	_eligibility_texture.update(_eligibility_image)
	_base_eligibility_texture.update(_base_eligibility_image)
	_rebuild_all_chunks()


func _rebuild_from_world_async(world: Node) -> void:
	if world == null or _eligibility_image == null:
		return
	_water_cells.clear()
	var row_step := 20
	for start_y in range(0, field_size_cells.y, row_step):
		if not is_inside_tree():
			return
		var end_y := mini(start_y + row_step, field_size_cells.y)
		for y in range(start_y, end_y):
			for x in range(field_size_cells.x):
				var cell := Vector2i(x, y)
				var is_water := world.has_method("is_water_cell") \
					and bool(world.call("is_water_cell", cell))
				if is_water:
					_water_cells[cell] = true
				_eligibility_image.set_pixel(
					x,
					y,
					Color.WHITE \
						if _is_world_cell_eligible(world, cell) \
						else Color.BLACK)
				_base_eligibility_image.set_pixel(
					x,
					y,
					Color.WHITE \
						if _is_world_ground_eligible(world, cell) \
						else Color.BLACK)
		await get_tree().process_frame
	_eligibility_texture.update(_eligibility_image)
	_base_eligibility_texture.update(_base_eligibility_image)
	await _rebuild_all_chunks_async()


func update_cell_from_world(world: Node, cell: Vector2i) -> void:
	if world == null or _eligibility_image == null:
		return
	if cell.x < 0 or cell.y < 0 \
			or cell.x >= field_size_cells.x \
			or cell.y >= field_size_cells.y:
		return
	if world.has_method("is_water_cell") and bool(world.call(
			"is_water_cell", cell)):
		_water_cells[cell] = true
	else:
		_water_cells.erase(cell)
	_set_base_cell_eligible(
		cell,
		_is_world_ground_eligible(world, cell))
	set_cell_eligible(cell, _is_world_cell_eligible(world, cell))


func rebuild_regions_around(cell: Vector2i, radius_cells: int = 1) -> void:
	var regions: Dictionary = {}
	for dy in range(-radius_cells, radius_cells + 1):
		for dx in range(-radius_cells, radius_cells + 1):
			var nearby := cell + Vector2i(dx, dy)
			var region := Vector2i(
				floori(float(nearby.x) / float(_chunk_size_cells)),
				floori(float(nearby.y) / float(_chunk_size_cells)))
			if region.x < 0 or region.y < 0 \
					or region.x >= _chunk_grid_size.x \
					or region.y >= _chunk_grid_size.y:
				continue
			regions[region] = true
	for region_value in regions.keys():
		_build_chunk(region_value)


func rebuild_building_occlusion(world: Node) -> void:
	if world == null or _building_occlusion_image == null:
		return
	_building_occlusion_image.fill(Color.BLACK)
	for building_value in world.get("buildings"):
		var building := building_value as Building
		if building == null:
			continue
		_stamp_building_footprint_occlusion(building)
		if building.ground_terrain == null \
				or building.ground_terrain.texture == null:
			continue
		var texture := building.ground_terrain.texture
		var image := texture.get_image()
		if image == null:
			continue
		if image.is_compressed():
			image.decompress()
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				if image.get_pixel(x, y).a < 0.08:
					continue
				var world_position := building.ground_terrain.to_global(
					Vector2(float(x) + 0.5, float(y) + 0.5))
				var mask_x := floori(
					world_position.x / float(BUILDING_MASK_PIXEL_PX))
				var mask_y := floori(
					world_position.y / float(BUILDING_MASK_PIXEL_PX))
				if mask_x < 0 or mask_y < 0 \
						or mask_x >= BUILDING_MASK_SIZE.x \
						or mask_y >= BUILDING_MASK_SIZE.y:
					continue
				_building_occlusion_image.set_pixel(
					mask_x,
					mask_y,
					Color.WHITE)
	_building_occlusion_texture.update(_building_occlusion_image)


func _rebuild_building_occlusion_async(world: Node) -> void:
	if world == null or _building_occlusion_image == null:
		return
	_building_occlusion_image.fill(Color.BLACK)
	var rows_until_yield := 64
	for building_value in world.get("buildings"):
		if not is_inside_tree():
			return
		var building := building_value as Building
		if building == null:
			continue
		_stamp_building_footprint_occlusion(building)
		if building.ground_terrain == null \
				or building.ground_terrain.texture == null:
			continue
		var texture := building.ground_terrain.texture
		var image := texture.get_image()
		if image == null:
			continue
		if image.is_compressed():
			image.decompress()
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				if image.get_pixel(x, y).a < 0.08:
					continue
				var world_position := building.ground_terrain.to_global(
					Vector2(float(x) + 0.5, float(y) + 0.5))
				var mask_x := floori(
					world_position.x / float(BUILDING_MASK_PIXEL_PX))
				var mask_y := floori(
					world_position.y / float(BUILDING_MASK_PIXEL_PX))
				if mask_x < 0 or mask_y < 0 \
						or mask_x >= BUILDING_MASK_SIZE.x \
						or mask_y >= BUILDING_MASK_SIZE.y:
					continue
				_building_occlusion_image.set_pixel(
					mask_x,
					mask_y,
					Color.WHITE)
			rows_until_yield -= 1
			if rows_until_yield <= 0:
				rows_until_yield = 64
				await get_tree().process_frame
	_building_occlusion_texture.update(_building_occlusion_image)


func _stamp_building_footprint_occlusion(building: Building) -> void:
	if building == null or not is_instance_valid(building) \
			or not building.blocks_grass_footprint_growth():
		return
	var world_min := Vector2(building.cell * CELL)
	var world_max := world_min + Vector2(building.footprint * CELL)
	var mask_min := Vector2i(
		floori(world_min.x / float(BUILDING_MASK_PIXEL_PX)),
		floori(world_min.y / float(BUILDING_MASK_PIXEL_PX)))
	var mask_max := Vector2i(
		ceili(world_max.x / float(BUILDING_MASK_PIXEL_PX)),
		ceili(world_max.y / float(BUILDING_MASK_PIXEL_PX)))
	mask_min.x = clampi(mask_min.x, 0, BUILDING_MASK_SIZE.x)
	mask_min.y = clampi(mask_min.y, 0, BUILDING_MASK_SIZE.y)
	mask_max.x = clampi(mask_max.x, 0, BUILDING_MASK_SIZE.x)
	mask_max.y = clampi(mask_max.y, 0, BUILDING_MASK_SIZE.y)
	if mask_max.x <= mask_min.x or mask_max.y <= mask_min.y:
		return
	_building_occlusion_image.fill_rect(
		Rect2i(mask_min, mask_max - mask_min),
		Color.WHITE)


func is_building_terrain_blocked_at(world_position: Vector2) -> bool:
	if _building_occlusion_image == null:
		return false
	var x := floori(world_position.x / float(BUILDING_MASK_PIXEL_PX))
	var y := floori(world_position.y / float(BUILDING_MASK_PIXEL_PX))
	if x < 0 or y < 0 \
			or x >= BUILDING_MASK_SIZE.x \
			or y >= BUILDING_MASK_SIZE.y:
		return false
	return _building_occlusion_image.get_pixel(x, y).r >= 0.5


func is_cell_eligible(cell: Vector2i) -> bool:
	if _eligibility_image == null:
		return false
	if cell.x < 0 or cell.y < 0 \
			or cell.x >= field_size_cells.x \
			or cell.y >= field_size_cells.y:
		return false
	return _eligibility_image.get_pixel(cell.x, cell.y).r >= 0.5


func is_base_cell_eligible(cell: Vector2i) -> bool:
	if _base_eligibility_image == null:
		return false
	if cell.x < 0 or cell.y < 0 \
			or cell.x >= field_size_cells.x \
			or cell.y >= field_size_cells.y:
		return false
	return _base_eligibility_image.get_pixel(cell.x, cell.y).r >= 0.5


func set_cell_eligible(cell: Vector2i, eligible: bool) -> void:
	if _eligibility_image == null:
		return
	if cell.x < 0 or cell.y < 0 \
			or cell.x >= field_size_cells.x \
			or cell.y >= field_size_cells.y:
		return
	var next := Color.WHITE if eligible else Color.BLACK
	var current := _eligibility_image.get_pixel(cell.x, cell.y)
	if is_equal_approx(current.r, next.r):
		return
	_eligibility_image.set_pixel(cell.x, cell.y, next)
	_eligibility_texture.update(_eligibility_image)
	# 不可长草的格子由草叶 Shader 直接裁掉，避免铺一格就重建整块草场。
	# 如果该格之前确实生成过草叶，恢复时直接复用旧实例；只有从未生成过
	# 草叶的道路/水面格子，才补生成所在区块。
	if eligible and not _generated_instance_cells.has(cell):
		var chunk_coord := Vector2i(
			floori(float(cell.x) / float(_chunk_size_cells)),
			floori(float(cell.y) / float(_chunk_size_cells)))
		_build_chunk(chunk_coord)


func set_all_cells_eligible(eligible: bool) -> void:
	if _eligibility_image == null or _base_eligibility_image == null:
		return
	var color := Color.WHITE if eligible else Color.BLACK
	_eligibility_image.fill(color)
	_base_eligibility_image.fill(color)
	_eligibility_texture.update(_eligibility_image)
	_base_eligibility_texture.update(_base_eligibility_image)
	_rebuild_all_chunks()


func debug_instance_count() -> int:
	var total := 0
	for chunk in _chunks.values():
		var multimesh := (chunk as MultiMeshInstance2D).multimesh
		if multimesh != null:
			total += multimesh.instance_count
	return total


func debug_visible_instance_count() -> int:
	var total := 0
	for chunk in _chunks.values():
		var multimesh := (chunk as MultiMeshInstance2D).multimesh
		if multimesh != null and (chunk as CanvasItem).visible:
			total += multimesh.visible_instance_count
	return total


func debug_visible_chunk_count() -> int:
	var total := 0
	for chunk in _chunks.values():
		if chunk is CanvasItem and (chunk as CanvasItem).visible:
			total += 1
	return total


func debug_chunk_build_count() -> int:
	return _debug_chunk_build_count


func wind_time_seconds() -> float:
	return WindField.wind_time_seconds()


func _build_field_noise() -> void:
	_field_image = Image.create(
		FIELD_NOISE_SIZE.x,
		FIELD_NOISE_SIZE.y,
		false,
		Image.FORMAT_RGBA8)
	var noises := _make_field_noises()
	_fill_field_noise_range(
		_field_image,
		noises,
		0,
		FIELD_NOISE_SIZE.y)
	_field_texture = ImageTexture.create_from_image(_field_image)


func _build_field_noise_async() -> void:
	_field_image = Image.create(
		FIELD_NOISE_SIZE.x,
		FIELD_NOISE_SIZE.y,
		false,
		Image.FORMAT_RGBA8)
	var noises := _make_field_noises()
	var row_step := 24
	for start_y in range(0, FIELD_NOISE_SIZE.y, row_step):
		if not is_inside_tree():
			return
		_fill_field_noise_range(
			_field_image,
			noises,
			start_y,
			mini(start_y + row_step, FIELD_NOISE_SIZE.y))
		await get_tree().process_frame
	_field_texture = ImageTexture.create_from_image(_field_image)


func _make_field_noises() -> Dictionary:
	var height_noise := FastNoiseLite.new()
	height_noise.seed = 14273
	height_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	height_noise.frequency = 0.0105
	height_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	height_noise.fractal_octaves = 4
	height_noise.fractal_gain = 0.54
	var density_noise := FastNoiseLite.new()
	density_noise.seed = 91831
	density_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	density_noise.frequency = 0.019
	density_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	density_noise.fractal_octaves = 3
	density_noise.fractal_gain = 0.58
	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = 47017
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	detail_noise.frequency = 0.057
	detail_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	detail_noise.fractal_octaves = 2
	var patch_noise := FastNoiseLite.new()
	patch_noise.seed = 60293
	patch_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	patch_noise.frequency = 0.032
	patch_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	patch_noise.fractal_octaves = 3
	return {
		"height": height_noise,
		"density": density_noise,
		"detail": detail_noise,
		"patch": patch_noise,
	}


func _fill_field_noise_range(
		image: Image,
		noises: Dictionary,
		start_y: int,
		end_y: int) -> void:
	var height_noise := noises["height"] as FastNoiseLite
	var density_noise := noises["density"] as FastNoiseLite
	var detail_noise := noises["detail"] as FastNoiseLite
	var patch_noise := noises["patch"] as FastNoiseLite
	for y in range(start_y, end_y):
		for x in range(FIELD_NOISE_SIZE.x):
			var warp := detail_noise.get_noise_2d(x, y) * 10.0
			var height_value := clampf(
				height_noise.get_noise_2d(x + warp, y - warp * 0.35) * 0.5
					+ 0.5,
				0.0,
				1.0)
			var density_value := clampf(
				density_noise.get_noise_2d(x, y) * 0.5 + 0.5,
				0.0,
				1.0)
			var detail_value := clampf(
				detail_noise.get_noise_2d(x, y) * 0.5 + 0.5,
				0.0,
				1.0)
			var patch_value := clampf(
				patch_noise.get_noise_2d(x, y) * 0.5 + 0.5,
				0.0,
				1.0)
			image.set_pixel(
				x,
				y,
				Color(
					height_value,
					density_value,
					detail_value,
					patch_value))


func _build_eligibility_mask() -> void:
	_eligibility_image = Image.create(
		field_size_cells.x,
		field_size_cells.y,
		false,
		Image.FORMAT_RGBA8)
	_eligibility_image.fill(Color.BLACK)
	_eligibility_texture = ImageTexture.create_from_image(
		_eligibility_image)
	_base_eligibility_image = Image.create(
		field_size_cells.x,
		field_size_cells.y,
		false,
		Image.FORMAT_RGBA8)
	_base_eligibility_image.fill(Color.BLACK)
	_base_eligibility_texture = ImageTexture.create_from_image(
		_base_eligibility_image)


func _build_building_occlusion_mask() -> void:
	_building_occlusion_image = Image.create(
		BUILDING_MASK_SIZE.x,
		BUILDING_MASK_SIZE.y,
		false,
		Image.FORMAT_RGBA8)
	_building_occlusion_image.fill(Color.BLACK)
	_building_occlusion_texture = ImageTexture.create_from_image(
		_building_occlusion_image)


func _build_blade_atlas() -> void:
	var atlas_width := ATLAS_FRAME_SIZE.x * ATLAS_FRAME_COUNT
	var image := Image.create(
		atlas_width,
		ATLAS_FRAME_SIZE.y,
		false,
		Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for frame in range(ATLAS_FRAME_COUNT):
		var rng := RandomNumberGenerator.new()
		rng.seed = 8111 + frame * 7919
		var frame_x := frame * ATLAS_FRAME_SIZE.x
		var blade_count := 6 + (frame % 3)
		for blade_index in range(blade_count):
			_draw_atlas_blade(
				image,
				frame_x,
				rng,
				blade_index,
				blade_count)
	blade_atlas = ImageTexture.create_from_image(image)


func _draw_atlas_blade(
		image: Image,
		frame_x: int,
		rng: RandomNumberGenerator,
		blade_index: int,
		blade_count: int) -> void:
	var frame_width := ATLAS_FRAME_SIZE.x
	var frame_height := ATLAS_FRAME_SIZE.y
	var spacing := float(frame_width - 6) / float(maxi(blade_count, 1))
	var root_x := clampi(
		int(round(3.0 + spacing * (float(blade_index) + 0.5)
			+ rng.randf_range(-1.6, 1.6))),
		2,
		frame_width - 3)
	var height := rng.randi_range(15, 30)
	var lean := rng.randi_range(-6, 6)
	var curve_phase := rng.randf_range(0.0, TAU)
	var curve_amount := rng.randf_range(0.5, 1.8)
	for step in range(height):
		var t := float(step) / float(maxi(height - 1, 1))
		var y := frame_height - 1 - step
		var curve := sin(curve_phase + t * 2.8) * curve_amount * t
		var x := clampi(
			root_x + int(round(float(lean) * pow(t, 1.55) + curve)),
			1,
			frame_width - 2)
		var brightness := lerpf(0.50, 1.0, pow(t, 0.76))
		image.set_pixel(
			frame_x + x,
			y,
			Color(brightness, brightness, brightness, 1.0))
		if step < int(float(height) * 0.27):
			var side := 1 if rng.randf() > 0.5 else -1
			image.set_pixel(
				frame_x + clampi(x + side, 1, frame_width - 2),
				y,
				Color(brightness * 0.82, brightness * 0.82,
					brightness * 0.82, 1.0))
	# A tiny dark root mass keeps individual clumps grounded.
	for offset in range(-1, 2):
		image.set_pixel(
			frame_x + clampi(root_x + offset, 1, frame_width - 2),
			frame_height - 1,
			Color(0.34, 0.34, 0.34, 1.0))


func _create_base_layer() -> void:
	base_material = ShaderMaterial.new()
	base_material.shader = BASE_SHADER
	base_material.set_shader_parameter("field_noise_texture", _field_texture)
	base_material.set_shader_parameter("eligibility_mask",
		_base_eligibility_texture)
	base_material.set_shader_parameter("field_size_px", field_size_px)
	base_material.set_shader_parameter(
		"texture_y_compression",
		World.TEXTURE_Y_COMPRESSION)
	_base_rect = ColorRect.new()
	_base_rect.name = "ContinuousGrassBase"
	_base_rect.position = Vector2.ZERO
	_base_rect.size = field_size_px
	_base_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_base_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_base_rect.material = base_material
	_base_rect.z_index = 0
	add_child(_base_rect)


func _create_chunk_root() -> void:
	blade_material = ShaderMaterial.new()
	blade_material.shader = BLADE_SHADER
	blade_material.set_shader_parameter("blade_atlas", blade_atlas)
	blade_material.set_shader_parameter(
		"atlas_columns",
		float(ATLAS_FRAME_COUNT))
	_sync_wind_field_state()
	blade_material.set_shader_parameter(
		"building_terrain_mask",
		_building_occlusion_texture)
	blade_material.set_shader_parameter(
		"eligibility_mask",
		_eligibility_texture)
	blade_material.set_shader_parameter("field_size_px", field_size_px)
	_chunk_root = Node2D.new()
	_chunk_root.name = "GrassBladeChunks"
	add_child(_chunk_root)
	if _blade_parent == null:
		_blade_parent = _chunk_root


func _rebuild_all_chunks() -> void:
	for chunk_y in range(_chunk_grid_size.y):
		for chunk_x in range(_chunk_grid_size.x):
			_build_chunk(Vector2i(chunk_x, chunk_y))


func _rebuild_all_chunks_async() -> void:
	var chunks_since_yield := 0
	for chunk_y in range(_chunk_grid_size.y):
		for chunk_x in range(_chunk_grid_size.x):
			if not is_inside_tree():
				return
			_build_chunk(Vector2i(chunk_x, chunk_y))
			chunks_since_yield += 1
			if chunks_since_yield >= 2:
				chunks_since_yield = 0
				await get_tree().process_frame


func _build_chunk(cell_chunk_coord: Vector2i) -> void:
	if _eligibility_image == null:
		return
	_debug_chunk_build_count += 1
	var candidates_by_lane: Dictionary = {}
	var start_x := cell_chunk_coord.x * _chunk_size_cells
	var start_y := cell_chunk_coord.y * _chunk_size_cells
	var end_x := mini(start_x + _chunk_size_cells, field_size_cells.x)
	var end_y := mini(start_y + _chunk_size_cells, field_size_cells.y)
	for cell_y in range(start_y, end_y):
		for cell_x in range(start_x, end_x):
			_generated_instance_cells.erase(Vector2i(cell_x, cell_y))
	for cell_y in range(start_y, end_y):
		for cell_x in range(start_x, end_x):
			if _eligibility_image.get_pixel(cell_x, cell_y).r < 0.5:
				continue
			var cell := Vector2i(cell_x, cell_y)
			_generated_instance_cells[cell] = true
			var rng := RandomNumberGenerator.new()
			rng.seed = _cell_seed(cell)
			var world_cell_origin := Vector2(cell * CELL)
			var near_water := _cell_touches_water(cell)
			var field_sample := _sample_field_world(
				world_cell_origin + Vector2(CELL, CELL) * 0.5)
			var density_value := smoothstep(
				0.18,
				0.84,
				field_sample.g)
			var slot_count := int(round(lerpf(
				float(profile.blades_per_cell_min),
				float(profile.blades_per_cell_max),
				density_value)))
			if rng.randf() > lerpf(0.58, 1.0, density_value):
				slot_count -= 1
			slot_count = maxi(
				int(round(
					float(slot_count)
						* profile.density_scale
						* _season_density_multiplier)),
				0)
			for slot in range(slot_count):
				var local_position := Vector2(
					rng.randf_range(1.5, CELL - 1.5),
					rng.randf_range(2.0, CELL - 1.0))
				if near_water:
					local_position = _inset_from_water_edges(
						cell,
						local_position)
				var sample_position := world_cell_origin + local_position
				var sample := _sample_field_world(sample_position)
				var macro_height := smoothstep(0.22, 0.82, sample.r)
				var height_band := clampf(macro_height * 3.0, 0.0, 2.999)
				var band_index := floorf(height_band)
				var band_fraction := height_band - band_index
				var plateau := (
					band_index
					+ smoothstep(0.56, 0.94, band_fraction)
					) / 3.0
				var height_norm := clampf(
					plateau + rng.randf_range(-0.055, 0.055),
					0.0,
					1.0)
				var height_px: float
				if _season_id == "winter":
					var winter_tier := smoothstep(
						0.38,
						0.68,
						sample.a)
					height_px = lerpf(
						profile.winter_short_height_px,
						profile.winter_tall_height_px,
						winter_tier)
					height_norm = clampf(
						height_px
							/ maxf(profile.blade_height_max_px, 1.0),
						0.0,
						1.0)
				else:
					height_px = lerpf(
						profile.blade_height_min_px,
						profile.blade_height_max_px,
						height_norm) * _season_height_scale
				var width_px := profile.blade_width_px \
					* lerpf(0.64, 1.06, height_norm) \
					* rng.randf_range(0.86, 1.12)
				if near_water:
					width_px *= 0.82
				var wind_factor := lerpf(0.22, 1.0, plateau)
				var variant := posmod(
					cell.x * 17 + cell.y * 29 + slot * 5 + rng.randi(),
					ATLAS_FRAME_COUNT)
				var angle := rng.randf_range(-0.035, 0.035)
				var brightness := rng.randf_range(0.90, 1.09)
				var global_root_x := float(cell_x * CELL) + local_position.x
				var global_root_y := float(cell_y * CELL) + local_position.y
				var column_x := floori(global_root_x / _lane_width_px)
				var lane_y := floori(global_root_y / LANE_HEIGHT_PX)
				var lane_key := Vector2i(column_x, lane_y)
				if not candidates_by_lane.has(lane_key):
					candidates_by_lane[lane_key] = []
				(candidates_by_lane[lane_key] as Array).append({
					"height": height_px,
					"width": width_px,
					"angle": angle,
					"root": Vector2(
						global_root_x - float(column_x) * _lane_width_px,
						global_root_y
							- float(lane_y) * LANE_HEIGHT_PX),
					"color": Color(brightness, brightness, brightness, 1.0),
					"custom": Color(
						float(variant),
						0.0,
						wind_factor,
						height_norm),
				})
	var first_column := floori(
		float(start_x * CELL) / _lane_width_px)
	var last_column := ceili(
		float(end_x * CELL) / _lane_width_px) - 1
	var first_lane := floori(
		float(start_y * CELL) / LANE_HEIGHT_PX)
	var last_lane := ceili(
		float(end_y * CELL) / LANE_HEIGHT_PX) - 1
	for column_x in range(first_column, last_column + 1):
		for lane_y in range(first_lane, last_lane + 1):
			var lane_key := Vector2i(column_x, lane_y)
			_set_lane_instances(
				lane_key,
				candidates_by_lane.get(lane_key, []))


func _set_lane_instances(
		lane_key: Vector2i,
		candidates: Array) -> void:
	var lane := _ensure_lane_node(lane_key)
	if lane == null:
		return
	candidates.sort_custom(_sort_tall_blades_first)
	var multimesh := lane.multimesh
	multimesh.instance_count = candidates.size()
	for index in range(candidates.size()):
		var candidate: Dictionary = candidates[index]
		var height_px := float(candidate["height"])
		var root: Vector2 = candidate["root"]
		var instance_transform := Transform2D(
			float(candidate["angle"]),
			Vector2(float(candidate["width"]), height_px),
			0.0,
			Vector2(
				root.x,
				root.y - LANE_HEIGHT_PX * 0.5
					+ World.ACTOR_FOOT_SORT_OFFSET_PX
					- height_px * 0.5))
		var instance_color: Color = candidate["color"]
		var instance_custom: Color = candidate["custom"]
		multimesh.set_instance_transform_2d(
			index,
			instance_transform)
		multimesh.set_instance_color(index, instance_color)
		multimesh.set_instance_custom_data(index, instance_custom)
	multimesh.visible_instance_count = candidates.size()
	lane.set_meta("instance_count", candidates.size())
	lane.set_meta("render_ratio", -1.0)


func _ensure_lane_node(lane_key: Vector2i) -> MultiMeshInstance2D:
	var existing := _chunks.get(lane_key) as MultiMeshInstance2D
	if existing != null:
		return existing
	var lane := MultiMeshInstance2D.new()
	lane.name = "GrassLane_%d_%d" % [lane_key.x, lane_key.y]
	lane.position = Vector2(
		float(lane_key.x) * _lane_width_px,
		float(lane_key.y) * LANE_HEIGHT_PX + LANE_HEIGHT_PX * 0.5
			- World.ACTOR_FOOT_SORT_OFFSET_PX)
	lane.texture = blade_atlas
	lane.material = blade_material
	lane.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	lane.visible = false
	lane.set_meta("render_band", "hidden")
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _quad_mesh
	multimesh.instance_count = 0
	lane.multimesh = multimesh
	var parent := _blade_parent if _blade_parent != null else _chunk_root
	parent.add_child(lane)
	_chunks[lane_key] = lane
	return lane


func _sort_tall_blades_first(left: Dictionary, right: Dictionary) -> bool:
	return float(left["height"]) > float(right["height"])


func _sample_field_world(world_position: Vector2) -> Color:
	if _field_image == null:
		return Color(0.5, 0.5, 0.5, 0.5)
	var uv := Vector2(
		clampf(world_position.x / maxf(field_size_px.x, 1.0), 0.0, 0.99999),
		clampf(world_position.y / maxf(field_size_px.y, 1.0), 0.0, 0.99999))
	var x := clampi(
		int(floor(uv.x * float(FIELD_NOISE_SIZE.x))),
		0,
		FIELD_NOISE_SIZE.x - 1)
	var y := clampi(
		int(floor(uv.y * float(FIELD_NOISE_SIZE.y))),
		0,
		FIELD_NOISE_SIZE.y - 1)
	return _field_image.get_pixel(x, y)


func _cell_seed(cell: Vector2i) -> int:
	var value := cell.x * 73856093 ^ cell.y * 19349663 \
		^ field_size_cells.x * 83492791
	return absi(value) + 1


func _cell_touches_water(cell: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if _water_cells.has(cell + Vector2i(dx, dy)):
				return true
	return false


func _inset_from_water_edges(
		cell: Vector2i,
		local_position: Vector2) -> Vector2:
	var minimum := Vector2(1.5, 2.0)
	var maximum := Vector2(CELL - 1.5, CELL - 1.0)
	for dx in range(-1, 2):
		if _water_cells.has(cell + Vector2i(dx, -1)):
			minimum.y = maxf(minimum.y, WATER_EDGE_INSET_PX)
		if _water_cells.has(cell + Vector2i(dx, 1)):
			maximum.y = minf(maximum.y, CELL - WATER_EDGE_INSET_PX)
	for dy in range(-1, 2):
		if _water_cells.has(cell + Vector2i(-1, dy)):
			minimum.x = maxf(minimum.x, WATER_EDGE_INSET_PX)
		if _water_cells.has(cell + Vector2i(1, dy)):
			maximum.x = minf(maximum.x, CELL - WATER_EDGE_INSET_PX)
	return Vector2(
		clampf(local_position.x, minimum.x, maximum.x),
		clampf(local_position.y, minimum.y, maximum.y))


func _is_world_cell_eligible(world: Node, cell: Vector2i) -> bool:
	if world.has_method("is_water_cell") and bool(world.call(
			"is_water_cell", cell)):
		return false
	return _is_world_ground_eligible(world, cell)


func _is_world_ground_eligible(world: Node, cell: Vector2i) -> bool:
	if not world.has_method("ground_type"):
		return false
	return str(world.call("ground_type", cell)) in profile.allowed_kinds


func _set_base_cell_eligible(cell: Vector2i, eligible: bool) -> void:
	if _base_eligibility_image == null:
		return
	if cell.x < 0 or cell.y < 0 \
			or cell.x >= field_size_cells.x \
			or cell.y >= field_size_cells.y:
		return
	var next := Color.WHITE if eligible else Color.BLACK
	var current := _base_eligibility_image.get_pixel(cell.x, cell.y)
	if is_equal_approx(current.r, next.r):
		return
	_base_eligibility_image.set_pixel(cell.x, cell.y, next)
	_base_eligibility_texture.update(_base_eligibility_image)


func _process(_delta: float) -> void:
	if _chunks.is_empty() or not is_inside_tree():
		return
	_sync_wind_field_state()
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var visible_rect := _camera_world_rect(camera)
	var full_density_rect := visible_rect.grow(
		float(profile.full_density_margin_cells) * CELL)
	var offscreen_rect := full_density_rect.grow(
		float(profile.offscreen_margin_cells) * CELL)
	var stream_rect := _render_chunk_rect \
		if _has_render_chunk_rect else offscreen_rect
	var stream_exit_rect := stream_rect
	if not _has_render_chunk_rect:
		stream_exit_rect = stream_rect.grow(
			float(profile.cull_release_margin_cells) * CELL)
	var lod_ratio := _lod_instance_ratio(camera.zoom.x)
	if blade_material != null:
		blade_material.set_shader_parameter(
			"grass_full_density_rect",
			Vector4(
				full_density_rect.position.x,
				full_density_rect.position.y,
				full_density_rect.end.x,
				full_density_rect.end.y))
		blade_material.set_shader_parameter(
			"grass_offscreen_rect",
			Vector4(
				stream_rect.position.x,
				stream_rect.position.y,
				stream_rect.end.x,
				stream_rect.end.y))
		blade_material.set_shader_parameter(
			"grass_outer_keep_ratio",
			profile.offscreen_density_ratio)
	for active_key_value in _active_lanes.keys():
		var active_key: Vector2i = active_key_value
		var active_lane := _chunks.get(active_key) as MultiMeshInstance2D
		if active_lane == null:
			_active_lanes.erase(active_key)
			continue
		if stream_exit_rect.intersects(_lane_world_rect(active_key)):
			continue
		active_lane.visible = false
		active_lane.set_meta("render_band", "hidden")
		_active_lanes.erase(active_key)
	var first_column := floori(
		stream_rect.position.x / _lane_width_px)
	var last_column := ceili(
		stream_rect.end.x / _lane_width_px) - 1
	var first_lane := floori(
		stream_rect.position.y / LANE_HEIGHT_PX)
	var last_lane := ceili(
		stream_rect.end.y / LANE_HEIGHT_PX) - 1
	for column_x in range(first_column, last_column + 1):
		for lane_y in range(first_lane, last_lane + 1):
			var lane_key := Vector2i(column_x, lane_y)
			var lane := _chunks.get(lane_key) as MultiMeshInstance2D
			if lane == null:
				continue
			lane.visible = lod_ratio > 0.0
			lane.set_meta(
				"render_band",
				"stream" if lane.visible else "culled")
			_active_lanes[lane_key] = true
			if not lane.visible:
				continue
			var previous_ratio := float(lane.get_meta(
				"render_ratio",
				-1.0))
			if not is_equal_approx(lod_ratio, previous_ratio):
				_apply_chunk_lod(lane, lod_ratio)
				lane.set_meta("render_ratio", lod_ratio)


func _lane_world_rect(lane_key: Vector2i) -> Rect2:
	var cull_margin_x := 16.0
	var cull_margin_y := profile.blade_height_max_px + 4.0
	return Rect2(
		Vector2(
			float(lane_key.x) * _lane_width_px - cull_margin_x,
			float(lane_key.y) * LANE_HEIGHT_PX - cull_margin_y),
		Vector2(
			_lane_width_px + cull_margin_x * 2.0,
			LANE_HEIGHT_PX + cull_margin_y))


func _advance_wind_time(delta: float) -> void:
	WindField.advance_time(delta)
	_sync_wind_field_state()


func _sync_wind_field_state() -> void:
	if blade_material == null or profile == null:
		return
	blade_material.set_shader_parameter(
		"wind_strength_px",
		profile.wind_amplitude_px * WindField.effective_multiplier())
	blade_material.set_shader_parameter("wind_speed", WindField.speed)
	blade_material.set_shader_parameter(
		"wind_wavelength_px",
		WindField.wavelength_px)
	blade_material.set_shader_parameter(
		"wind_direction",
		WindField.direction.normalized())
	blade_material.set_shader_parameter(
		"grass_wind_time",
		WindField.wind_time_seconds())


func _camera_world_rect(camera: Camera2D) -> Rect2:
	var viewport_size := get_viewport().get_visible_rect().size
	var visible_world_size := viewport_size / Vector2(
		maxf(camera.zoom.x, 0.001),
		maxf(camera.zoom.y, 0.001))
	var camera_rect := Rect2(
		camera.get_screen_center_position() - visible_world_size * 0.5,
		visible_world_size)
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	var screen_size := get_viewport_rect().size
	var points := [
		inverse * Vector2.ZERO,
		inverse * Vector2(screen_size.x, 0.0),
		inverse * Vector2(0.0, screen_size.y),
		inverse * screen_size,
	]
	var minimum: Vector2 = points[0]
	var maximum: Vector2 = points[0]
	for point_value in points:
		var point: Vector2 = point_value
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	var canvas_rect := Rect2(minimum, maximum - minimum)
	return camera_rect.merge(canvas_rect).grow(2.0)


func _lod_instance_ratio(zoom_value: float) -> float:
	if zoom_value >= profile.lod_full_zoom:
		return 1.0
	if zoom_value >= profile.lod_three_quarter_zoom:
		return 0.75
	if zoom_value >= profile.lod_half_zoom:
		return 0.5
	if zoom_value > profile.lod_quarter_zoom:
		return 0.25
	return 0.0


func _apply_chunk_lod(
		chunk: MultiMeshInstance2D,
		ratio: float) -> void:
	if chunk == null or chunk.multimesh == null:
		return
	var total := chunk.multimesh.instance_count
	if total <= 0 or ratio <= 0.0:
		chunk.multimesh.visible_instance_count = 0
		return
	chunk.multimesh.visible_instance_count = clampi(
		int(round(float(total) * ratio)),
		1,
		total)
