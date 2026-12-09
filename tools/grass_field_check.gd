extends Node

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _ready() -> void:
	SaveManager.read_only = true
	var main := MAIN_SCENE.instantiate()
	add_child(main)
	for _frame in range(12):
		await get_tree().process_frame
	var world := get_tree().get_first_node_in_group("world") as World
	var failed := 0
	if world == null:
		push_error("[grass-field-check] world missing")
		get_tree().quit(1)
		return
	var field := world.grass_field
	if field == null:
		push_error("[grass-field-check] GrassField missing")
		failed += 1
	else:
		var total := field.debug_instance_count()
		var visible := field.debug_visible_instance_count()
		var visible_chunks := field.debug_visible_chunk_count()
		print("[grass-field-check] instances=%d visible=%d visible_chunks=%d" % [
			total,
			visible,
			visible_chunks,
		])
		if total <= 0:
			push_error("[grass-field-check] no grass instances generated")
			failed += 1
		if visible <= 0:
			push_error("[grass-field-check] no grass instances visible")
			failed += 1
		if visible_chunks <= 0:
			push_error("[grass-field-check] no grass chunks visible")
			failed += 1
		var original_speed := GameClock.speed
		var original_paused := GameClock.paused
		var original_wind_level := WindField.level_index
		var original_wind_season := WindField.season_id()
		WindField.set_season("spring")
		var wind_levels_ok := true
		for level in range(WindField.LEVEL_COUNT):
			WindField.set_level(level)
			var expected_normalized := float(level) / float(
				WindField.LEVEL_COUNT - 1)
			wind_levels_ok = wind_levels_ok \
				and is_equal_approx(
					WindField.normalized_strength(),
					expected_normalized) \
				and is_equal_approx(
					WindField.base_force,
					float(level))
		WindField.set_level(4)
		field.call("_sync_wind_field_state")
		var maximum_grass_wind_ok := is_equal_approx(
			float(field.blade_material.get_shader_parameter(
				"wind_strength_px")),
			field.profile.wind_amplitude_px
				* WindField.effective_multiplier())
		if not maximum_grass_wind_ok:
			push_error("[grass-field-check] maximum wind scale is wrong")
			failed += 1
		WindField.set_level(original_wind_level)
		if not wind_levels_ok:
			push_error("[grass-field-check] global wind levels are wrong")
			failed += 1
		GameClock.paused = false
		GameClock.speed = GameClock.Speed.X1
		var wind_before := field.wind_time_seconds()
		field._advance_wind_time(1.0)
		var wind_x1 := field.wind_time_seconds() - wind_before
		GameClock.speed = GameClock.Speed.X4
		wind_before = field.wind_time_seconds()
		field._advance_wind_time(1.0)
		var wind_x4 := field.wind_time_seconds() - wind_before
		GameClock.paused = true
		wind_before = field.wind_time_seconds()
		field._advance_wind_time(1.0)
		var wind_paused := field.wind_time_seconds() - wind_before
		if not is_equal_approx(wind_x1, 1.0) \
				or not is_equal_approx(wind_x4, wind_x1 * 4.0) \
				or not is_zero_approx(wind_paused):
			push_error("[grass-field-check] wind did not follow game speed")
			failed += 1
		GameClock.paused = false
		wind_before = field.wind_time_seconds()
		WindField.advance_game_hours(1.0)
		var skipped_wind_seconds := field.wind_time_seconds() - wind_before
		if not is_equal_approx(
				skipped_wind_seconds,
				GameClock.cycle_length_seconds / 24.0):
			push_error("[grass-field-check] skipped game hour used wrong wind units")
			failed += 1
		GameClock.speed = original_speed
		GameClock.paused = original_paused
		WindField.set_season(original_wind_season)
		var original_season := SeasonCalendar.current_season_id()
		var season_counts := {}
		for season_id in ["spring", "summer", "autumn", "winter"]:
			world._apply_ground_season(season_id)
			season_counts[season_id] = field.debug_instance_count()
		if int(season_counts["summer"]) <= int(season_counts["spring"]) \
				or int(season_counts["autumn"]) \
					>= int(season_counts["spring"]) \
				or int(season_counts["winter"]) \
					>= int(season_counts["autumn"]):
			push_error("[grass-field-check] seasonal density ordering is wrong")
			failed += 1
		var spring_palette := field.profile.palette_for_season("spring")
		var summer_palette := field.profile.palette_for_season("summer")
		var spring_mid: Color = spring_palette["ground_mid"]
		var summer_mid: Color = summer_palette["ground_mid"]
		var palette_distance := Vector3(
			spring_mid.r - summer_mid.r,
			spring_mid.g - summer_mid.g,
			spring_mid.b - summer_mid.b).length()
		if palette_distance > 0.12:
			push_error("[grass-field-check] summer palette differs too much")
			failed += 1
		if float(field.blade_material.get_shader_parameter(
				"wind_strength_px")) <= 0.001:
			push_error("[grass-field-check] winter wind is unexpectedly off")
			failed += 1
		if field.profile.winter_short_height_px \
				>= field.profile.winter_tall_height_px:
			push_error("[grass-field-check] winter short tiers are invalid")
			failed += 1
		world._apply_ground_season(original_season)
		var test_cell := Vector2i(1, 1)
		if not field.is_cell_eligible(test_cell) \
				or not field.is_base_cell_eligible(test_cell):
			push_error("[grass-field-check] default wild cell is not eligible")
			failed += 1
		var chunk_builds_before := field.debug_chunk_build_count()
		world.set_ground(test_cell, World.GROUND_PATH)
		var paving_without_rebuild := \
			field.debug_chunk_build_count() == chunk_builds_before
		if field.is_cell_eligible(test_cell) \
				or field.is_base_cell_eligible(test_cell):
			push_error("[grass-field-check] paved cell still generates grass")
			failed += 1
		world.set_ground(test_cell, World.GROUND_WILD)
		var restoring_reused_instances := \
			field.debug_chunk_build_count() == chunk_builds_before
		if not field.is_cell_eligible(test_cell) \
				or not field.is_base_cell_eligible(test_cell):
			push_error("[grass-field-check] restored wild cell lost grass")
			failed += 1
		if not paving_without_rebuild:
			push_error("[grass-field-check] paving rebuilt a grass chunk")
			failed += 1
		if not restoring_reused_instances:
			push_error("[grass-field-check] restoring wild cell rebuilt instead of reusing")
			failed += 1
		print("[grass-field-check] incremental paving: no_rebuild=%s restore_reuses=%s builds=%d→%d" % [
			str(paving_without_rebuild),
			str(restoring_reused_instances),
			chunk_builds_before,
			field.debug_chunk_build_count(),
		])
		world.set_ground(test_cell, World.GROUND_WATER)
		if field.is_cell_eligible(test_cell) \
				or not field.is_base_cell_eligible(test_cell):
			push_error("[grass-field-check] water coverage mask is wrong")
			failed += 1
		world.clear_water_cell(test_cell)
		if not field.is_cell_eligible(test_cell) \
				or not field.is_base_cell_eligible(test_cell):
			push_error("[grass-field-check] cleared water cell lost grass")
			failed += 1
		var water_neighbour := test_cell + Vector2i.RIGHT
		world.set_ground(water_neighbour, World.GROUND_WATER)
		var inset_root := field._inset_from_water_edges(
			test_cell,
			Vector2(31.0, 31.0))
		if inset_root.x > float(World.CELL) - 5.0 + 0.01:
			push_error("[grass-field-check] water edge grass inset is missing")
			failed += 1
		world.clear_water_cell(water_neighbour)
		if not is_equal_approx(field.profile.density_scale, 4.0):
			push_error("[grass-field-check] grass density is not quadrupled")
			failed += 1
		var render_bands := {
			"stream": 0,
			"hidden": 0,
		}
		for lane_value in field.get("_chunks").values():
			var lane := lane_value as MultiMeshInstance2D
			if lane == null:
				continue
			var band := str(lane.get_meta("render_band", "hidden"))
			if not lane.visible:
				band = "hidden"
			elif band != "stream":
				band = "stream"
			render_bands[band] = int(render_bands.get(band, 0)) + 1
		if int(render_bands["stream"]) <= 0 \
				or int(render_bands["hidden"]) <= 0:
			push_error("[grass-field-check] viewport grass bands are incomplete")
			failed += 1
		var test_camera := get_viewport().get_camera_2d()
		if test_camera != null:
			var visible_rect := field._camera_world_rect(test_camera)
			var full_lod_active := test_camera.zoom.x \
				>= field.profile.lod_full_zoom
			for lane_key_value in field.get("_chunks"):
				var lane_key: Vector2i = lane_key_value
				var lane := field.get("_chunks")[lane_key] as MultiMeshInstance2D
				if lane == null:
					continue
				var lane_rect: Rect2 = field._lane_world_rect(lane_key)
				if lane_rect.intersects(visible_rect) and not lane.visible:
					push_error("[grass-field-check] visible grass lane was hidden")
					failed += 1
					break
				if full_lod_active and lane.visible \
						and lane.multimesh != null \
						and lane.multimesh.visible_instance_count \
							!= lane.multimesh.instance_count:
					push_error(
						"[grass-field-check] viewport culling changed row density")
					failed += 1
					break
			if field.blade_material.get_shader_parameter(
					"grass_full_density_rect") == null \
					or field.blade_material.get_shader_parameter(
						"grass_offscreen_rect") == null:
				push_error("[grass-field-check] density mask uniforms missing")
				failed += 1
		var lod_test_zooms := [2.8, 1.3, 1.0, 0.71, 0.7]
		var lod_expected := [1.0, 0.75, 0.5, 0.25, 0.0]
		for index in range(lod_test_zooms.size()):
			var actual_ratio := field._lod_instance_ratio(
				float(lod_test_zooms[index]))
			if not is_equal_approx(
					actual_ratio,
					float(lod_expected[index])):
				push_error(
					"[grass-field-check] four-stage LOD ratio is wrong")
				failed += 1
				break
		var zero_lod_applied := false
		var restore_ratio := 1.0
		if test_camera != null:
			restore_ratio = field._lod_instance_ratio(test_camera.zoom.x)
		for lane_value in field.get("_chunks").values():
			var lane := lane_value as MultiMeshInstance2D
			if lane == null or lane.multimesh == null \
					or lane.multimesh.instance_count <= 0:
				continue
			field._apply_chunk_lod(lane, 0.0)
			zero_lod_applied = lane.multimesh.visible_instance_count == 0
			field._apply_chunk_lod(lane, restore_ratio)
			lane.set_meta("render_ratio", restore_ratio)
			break
		if not zero_lod_applied:
			push_error("[grass-field-check] zero grass LOD still draws blades")
			failed += 1
		if not is_equal_approx(field.profile.blade_height_max_px, 24.0) \
				or not is_equal_approx(
					field.profile.wind_amplitude_px,
					3.2):
			push_error("[grass-field-check] grass size tuning is stale")
			failed += 1
		for lane_value in field.get("_chunks").values():
			var lane := lane_value as MultiMeshInstance2D
			if lane == null:
				continue
			if lane.get_parent() != world.outdoor_sort:
				push_error("[grass-field-check] grass lane is not Y-sorted")
				failed += 1
			var lane_key_text := lane.name.trim_prefix("GrassLane_")
			var lane_parts := lane_key_text.split("_")
			if lane_parts.size() == 2:
				var lane_y := int(lane_parts[1])
				var expected_lane_y := (
					float(lane_y) * field.LANE_HEIGHT_PX
						+ field.LANE_HEIGHT_PX * 0.5
						- World.ACTOR_FOOT_SORT_OFFSET_PX)
				if not is_equal_approx(lane.position.y, expected_lane_y):
					push_error(
						"[grass-field-check] grass foot-sort anchor is wrong")
					failed += 1
			break
		for building_value in world.buildings:
			var building := building_value as Building
			if building == null or building.roof_root == null \
					or building.roof_sort_proxy == null:
				continue
			if building.roof_root.get_parent() != building.roof_sort_proxy \
					or building.roof_sort_proxy.get_parent() \
						!= world.outdoor_sort:
				push_error("[grass-field-check] building foot sort proxy is wrong")
				failed += 1
			var expected_roof_y := building.global_position.y \
				+ building.wall_foot_offset_y() \
				- World.ACTOR_FOOT_SORT_OFFSET_PX
			if not is_equal_approx(
					building.roof_sort_proxy.global_position.y,
					expected_roof_y):
				push_error(
					"[grass-field-check] building foot-sort anchor is wrong")
				failed += 1
			break
		var terrain_mask_verified := false
		for building_value in world.buildings:
			var building := building_value as Building
			if building == null or building.ground_terrain == null \
					or building.ground_terrain.texture == null:
				continue
			var terrain_image := building.ground_terrain.texture.get_image()
			if terrain_image == null:
				continue
			if terrain_image.is_compressed():
				terrain_image.decompress()
			for y in range(terrain_image.get_height()):
				for x in range(terrain_image.get_width()):
					if terrain_image.get_pixel(x, y).a < 0.2:
						continue
					var world_point := building.ground_terrain.to_global(
						Vector2(float(x) + 0.5, float(y) + 0.5))
					if not field.is_building_terrain_blocked_at(world_point):
						push_error(
							"[grass-field-check] building terrain mask is missing")
						failed += 1
					terrain_mask_verified = true
					break
				if terrain_mask_verified:
					break
			if terrain_mask_verified:
				break
		if not terrain_mask_verified:
			push_error("[grass-field-check] no building terrain mask was tested")
			failed += 1
		var footprint_mask_verified := false
		for building_value in world.buildings:
			var building := building_value as Building
			if building == null or not building.blocks_grass_footprint_growth():
				continue
			for y in range(building.cell.y, building.cell.y + building.footprint.y):
				for x in range(building.cell.x, building.cell.x + building.footprint.x):
					if not field.is_building_terrain_blocked_at(
							world.cell_center(Vector2i(x, y))):
						push_error(
							"[grass-field-check] building footprint mask is missing")
						failed += 1
					footprint_mask_verified = true
			break
		if not footprint_mask_verified:
			push_error("[grass-field-check] no building footprint mask was tested")
			failed += 1
		var lamp_probe := Building.new()
		lamp_probe.data = DataRegistry.get_building("street_lamp")
		var pine_probe := Building.new()
		pine_probe.data = DataRegistry.get_building("landscape_pine")
		var lodge_probe := Building.new()
		lodge_probe.data = DataRegistry.get_building("lodge_ordinary")
		var footprint_exempt_ok := not lamp_probe.blocks_grass_footprint_growth() \
			and not pine_probe.blocks_grass_footprint_growth() \
			and lodge_probe.blocks_grass_footprint_growth()
		lamp_probe.free()
		pine_probe.free()
		lodge_probe.free()
		if not footprint_exempt_ok:
			push_error(
				"[grass-field-check] lamp/pine grass footprint exemption is wrong")
			failed += 1
		var spring := main.get_node_or_null(
			"SpringWorldLighting") as SpringWorldLighting
		if spring != null:
			var season_document: Dictionary = \
				spring.season_light_profile.document
			var season_sources: Dictionary = season_document.get(
				"seasons",
				{})
			var autumn_source: Dictionary = season_sources.get("autumn", {})
			if float(autumn_source.get("grade_saturation", 1.0)) >= 1.0:
				push_error(
					"[grass-field-check] autumn saturation was not reduced")
				failed += 1
			var summer_source: Dictionary = season_sources.get("summer", {})
			var summer_phases: Array = summer_source.get("phases", [])
			var summer_noon: Dictionary = {}
			for phase_value in summer_phases:
				var phase: Dictionary = phase_value
				if str(phase.get("id", "")) == "noon":
					summer_noon = phase
					break
			if float(summer_noon.get("sun_energy", 0.0)) < 0.88 \
					or float(summer_noon.get("shadow_alpha", 0.0)) < 0.60:
				push_error(
					"[grass-field-check] summer sun/shadow tuning is stale")
				failed += 1
			var night_state := spring._sample_light_state(1.0)
			var lamp: Building = null
			for building_value in world.buildings:
				var existing_lamp := building_value as Building
				if existing_lamp != null and existing_lamp.id == "street_lamp":
					lamp = existing_lamp
					break
			if lamp == null:
				for y in range(
						world.build_area.position.y,
						world.build_area.end.y):
					for x in range(
							world.build_area.position.x,
							world.build_area.end.x):
						var candidate := Vector2i(x, y)
						if world.can_place(candidate, Vector2i.ONE):
							lamp = world.place_building(
								"street_lamp",
								candidate) as Building
							break
					if lamp != null:
						break
			if lamp != null and spring.camera != null:
				spring.camera.position = lamp.global_position \
					+ Vector2(16.0, 16.0)
				spring.camera.force_update_scroll()
			var lamp_state := spring._update_lamp_state(
				1.0,
				float(night_state.get("sun_energy", 0.0)))
			spring._update_surface_parameters(
				night_state,
				spring._sun_to_screen_direction(1.0),
				lamp_state,
				0.0,
				1.0,
				true)
			var base_world_lightmap: Variant = \
				field.base_material.get_shader_parameter(
					"world_lamp_lightmap")
			var blade_world_lightmap: Variant = \
				field.blade_material.get_shader_parameter(
					"world_lamp_lightmap")
			var base_world_energy := float(
				field.base_material.get_shader_parameter(
					"world_lamp_energy"))
			var blade_world_energy := float(
				field.blade_material.get_shader_parameter(
					"world_lamp_energy"))
			if base_world_lightmap == null or blade_world_lightmap == null \
					or base_world_energy <= 0.0 \
					or blade_world_energy <= 0.0:
				push_error(
					"[grass-field-check] grass lost world lamp lightmap")
				failed += 1
			for grass_material in [
				field.get_base_material(),
				field.get_blade_material(),
			]:
				if grass_material.get_shader_parameter(
						"sun_shadow_texture") == null \
						or grass_material.get_shader_parameter(
							"detail_sun_shadow_texture") == null \
						or grass_material.get_shader_parameter(
							"player_sun_shadow_texture") == null:
					push_error(
						"[grass-field-check] grass shadow textures missing")
					failed += 1
			if field.get_base_material().get_shader_parameter(
					"rain_noise_texture") == null \
					or field.get_base_material().get_shader_parameter(
						"water_reflection_texture") == null:
				push_error("[grass-field-check] grass rain uniforms missing")
				failed += 1
			if not is_equal_approx(
					float(field.get_base_material().get_shader_parameter(
						"texture_y_compression")),
					World.TEXTURE_Y_COMPRESSION):
				push_error(
					"[grass-field-check] grass texture squash is wrong")
				failed += 1
		if field.blade_atlas != null:
			DirAccess.make_dir_recursive_absolute("res://.tmp/grass_field")
			var atlas := field.blade_atlas.get_image()
			var error := atlas.save_png("res://.tmp/grass_field/blade_atlas.png")
			print("[grass-field-check] atlas=%dx%d save=%s" % [
				atlas.get_width(),
				atlas.get_height(),
				error_string(error),
			])
	var lawn: Node = world.lawn_field
	if lawn == null:
		push_error("[grass-field-check] continuous lawn field missing")
		failed += 1
	else:
		var lawn_cell := Vector2i(-9999, -9999)
		for y in range(
				world.build_area.position.y,
				world.build_area.end.y):
			for x in range(
					world.build_area.position.x,
					world.build_area.end.x - 1):
				var cell := Vector2i(x, y)
				if world.occupancy.has(cell) or world.is_wall(cell) \
						or world.is_water_cell(cell) \
						or world.occupancy.has(cell + Vector2i.RIGHT) \
						or world.is_wall(cell + Vector2i.RIGHT) \
						or world.is_water_cell(cell + Vector2i.RIGHT):
					continue
				lawn_cell = cell
				break
			if lawn_cell.x != -9999:
				break
		if lawn_cell.x == -9999:
			push_error("[grass-field-check] no lawn probe cells found")
			failed += 1
		else:
			var original_left := world.ground_type(lawn_cell)
			var original_right := world.ground_type(
				lawn_cell + Vector2i.RIGHT)
			world.set_ground(lawn_cell, World.GROUND_LAWN)
			world.set_ground(
				lawn_cell + Vector2i.RIGHT,
				World.GROUND_LAWN)
			if not lawn.call("is_cell_eligible", lawn_cell) \
					or not lawn.call("is_cell_eligible",
						lawn_cell + Vector2i.RIGHT) \
					or not world.is_walkable(lawn_cell):
				push_error(
					"[grass-field-check] continuous lawn mask is wrong")
				failed += 1
			if world.ground_lawn.get_cell_source_id(lawn_cell) != -1:
				push_error(
					"[grass-field-check] legacy lawn tile still drawn")
				failed += 1
			var lawn_material: ShaderMaterial = lawn.call(
				"get_field_material")
			if lawn_material == null \
					or lawn_material.get_shader_parameter(
						"field_noise_texture") == null \
					or lawn_material.get_shader_parameter(
						"eligibility_mask") == null \
					or not is_equal_approx(
						float(lawn_material.get_shader_parameter(
							"texture_y_compression")),
						World.TEXTURE_Y_COMPRESSION):
				push_error(
					"[grass-field-check] lawn material is incomplete")
				failed += 1
			lawn.call("apply_season", "autumn")
			var autumn_mid: Color = lawn_material.get_shader_parameter(
				"lawn_mid")
			lawn.call("apply_season", "spring")
			var spring_mid: Color = lawn_material.get_shader_parameter(
				"lawn_mid")
			if autumn_mid.is_equal_approx(spring_mid):
				push_error(
					"[grass-field-check] lawn palette is not seasonal")
				failed += 1
			var spring_lighting := main.get_node_or_null(
				"SpringWorldLighting") as SpringWorldLighting
			if spring_lighting != null \
					and (not spring_lighting.ground_materials.has(
							lawn_material) \
						or float(lawn_material.get_shader_parameter(
							"grass_noise_shadow_strength")) <= 0.0):
				push_error(
					"[grass-field-check] lawn lighting material missing")
				failed += 1
			world.set_ground(lawn_cell, original_left)
			world.set_ground(
				lawn_cell + Vector2i.RIGHT,
				original_right)
	var wasteland: Node = world.wasteland_field
	if wasteland == null:
		push_error("[grass-field-check] continuous wasteland field missing")
		failed += 1
	else:
		var wasteland_cell := Vector2i(-9999, -9999)
		for y in range(
				world.build_area.position.y,
				world.build_area.end.y):
			for x in range(
					world.build_area.position.x,
					world.build_area.end.x - 1):
				var cell := Vector2i(x, y)
				if world.occupancy.has(cell) or world.is_wall(cell) \
						or world.is_water_cell(cell) \
						or world.occupancy.has(cell + Vector2i.RIGHT) \
						or world.is_wall(cell + Vector2i.RIGHT) \
						or world.is_water_cell(cell + Vector2i.RIGHT):
					continue
				wasteland_cell = cell
				break
			if wasteland_cell.x != -9999:
				break
		if wasteland_cell.x == -9999:
			push_error("[grass-field-check] no wasteland probe cells found")
			failed += 1
		else:
			var original_left := world.ground_type(wasteland_cell)
			var original_right := world.ground_type(
				wasteland_cell + Vector2i.RIGHT)
			world.set_ground(wasteland_cell, World.GROUND_WASTELAND)
			world.set_ground(
				wasteland_cell + Vector2i.RIGHT,
				World.GROUND_WASTELAND)
			if not wasteland.call("is_cell_eligible", wasteland_cell) \
					or not wasteland.call("is_cell_eligible",
						wasteland_cell + Vector2i.RIGHT):
				push_error(
					"[grass-field-check] wasteland cells are not continuous")
				failed += 1
			if world.ground_misc.get_cell_source_id(
					wasteland_cell) != -1:
				push_error(
					"[grass-field-check] legacy wasteland tile still drawn")
				failed += 1
			var wasteland_material: ShaderMaterial = wasteland.call(
				"get_field_material")
			if wasteland_material == null \
					or wasteland_material.get_shader_parameter(
						"field_noise_texture") == null \
					or wasteland_material.get_shader_parameter(
						"eligibility_mask") == null:
				push_error(
					"[grass-field-check] wasteland material is incomplete")
				failed += 1
			if not is_equal_approx(
					float(wasteland_material.get_shader_parameter(
						"texture_y_compression")),
					World.TEXTURE_Y_COMPRESSION):
				push_error(
					"[grass-field-check] wasteland texture squash is wrong")
				failed += 1
			wasteland.call("apply_season", "autumn")
			var autumn_mid: Color = wasteland_material.get_shader_parameter(
				"soil_mid")
			wasteland.call("apply_season", "spring")
			var spring_mid: Color = wasteland_material.get_shader_parameter(
				"soil_mid")
			if autumn_mid.is_equal_approx(spring_mid):
				push_error(
					"[grass-field-check] wasteland palette is not seasonal")
				failed += 1
			var spring_lighting := main.get_node_or_null(
				"SpringWorldLighting") as SpringWorldLighting
			if spring_lighting != null \
					and not spring_lighting.ground_materials.has(
						wasteland_material):
				push_error(
					"[grass-field-check] wasteland lighting material missing")
				failed += 1
			world.set_ground(wasteland_cell, original_left)
			world.set_ground(
				wasteland_cell + Vector2i.RIGHT,
				original_right)
	if world.get_node_or_null("MapLayer/GroundGrass") != null:
		push_error("[grass-field-check] legacy GroundGrass layer still exists")
		failed += 1
	print("[grass-field-check] result: %s (failed %d)" % [
		"PASS" if failed == 0 else "FAIL",
		failed,
	])
	get_tree().quit(0 if failed == 0 else 1)
