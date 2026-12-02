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
		if not is_equal_approx(wind_x4, wind_x1 * 4.0) \
				or not is_zero_approx(wind_paused):
			push_error("[grass-field-check] wind did not follow game speed")
			failed += 1
		GameClock.speed = original_speed
		GameClock.paused = original_paused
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
		if not is_zero_approx(float(field.blade_material.get_shader_parameter(
				"wind_strength_px"))):
			push_error("[grass-field-check] winter grass is not static")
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
		world.set_ground(test_cell, World.GROUND_PATH)
		if field.is_cell_eligible(test_cell) \
				or field.is_base_cell_eligible(test_cell):
			push_error("[grass-field-check] paved cell still generates grass")
			failed += 1
		world.set_ground(test_cell, World.GROUND_WILD)
		if not field.is_cell_eligible(test_cell) \
				or not field.is_base_cell_eligible(test_cell):
			push_error("[grass-field-check] restored wild cell lost grass")
			failed += 1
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
				>= field.profile.lod_near_zoom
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
		var spring := main.get_node_or_null(
			"SpringWorldLighting") as SpringWorldLighting
		if spring != null:
			var night_state := spring._sample_light_state(1.0)
			var lamp_state := spring._update_lamp_state(
				1.0,
				float(night_state.get("sun_energy", 0.0)))
			spring._update_surface_parameters(
				night_state,
				spring._sun_to_screen_direction(1.0),
				lamp_state,
				0.0,
				1.0)
			var base_light_count := int(
				field.base_material.get_shader_parameter(
					"local_light_count"))
			var blade_light_count := int(
				field.blade_material.get_shader_parameter(
					"local_light_count"))
			if base_light_count <= 0 or blade_light_count <= 0:
				push_error("[grass-field-check] grass lost local light data")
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
	if world.ground != null and world.ground.visible:
		push_error("[grass-field-check] old wild grass TileMap is still visible")
		failed += 1
	print("[grass-field-check] result: %s (failed %d)" % [
		"PASS" if failed == 0 else "FAIL",
		failed,
	])
	get_tree().quit(0 if failed == 0 else 1)
