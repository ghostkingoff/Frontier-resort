extends Node
## 可建造水地块专项测试。
## Run: godot --headless --path . res://tools/water_feature_check.tscn

const CONNECTION_SAMPLE := [
	"..##...",
	"...#...",
	"...###.",
	"###.##.",
	".#.####",
	".#####.",
	".....#.",
]
const ACTOR_SCRIPT := preload("res://scripts/actors/actor.gd")

var main: Node
var world: World
var spring: SpringWorldLighting
var hold_seconds := 0.0
var capture_winter := false
var capture_sky_debug := false
var capture_water_bed := false
var pond_origin := Vector2i(-1, -1)
var gallery_origin := Vector2i(-1, -1)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hold-seconds="):
			hold_seconds = maxf(
				float(arg.trim_prefix("--hold-seconds=")),
				0.0)
		elif arg == "--capture-winter":
			capture_winter = true
		elif arg == "--capture-sky-debug":
			capture_sky_debug = true
		elif arg == "--capture-water-bed":
			capture_water_bed = true
	SaveManager.save_dir = SaveManager._best_test_dir()
	SaveManager.read_only = false
	SaveManager.active_slot = 1
	SaveManager.wipe_test_saves()
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	_run_checks()


func _run_checks() -> void:
	for _index in range(8):
		await get_tree().process_frame
	world = get_tree().get_first_node_in_group("world") as World
	spring = main.get_node_or_null(
		"SpringWorldLighting") as SpringWorldLighting
	var failed := 0
	if world == null or spring == null:
		print("[water-check] 主场景节点缺失：FAIL")
		get_tree().quit(1)
		return
	GameClock.paused = true
	pond_origin = _find_clear_origin(world, Vector2i(12, 8))
	if pond_origin.x < 0:
		print("[water-check] 找不到空水域测试区：FAIL")
		get_tree().quit(1)
		return
	var center := pond_origin + Vector2i(5, 3)
	var underlying_before := world.ground_type(center)
	var expected_cells: Array[Vector2i] = []
	for y in range(7):
		for x in range(10):
			var normalized_x := (float(x) - 4.5) / 4.8
			var normalized_y := (float(y) - 3.0) / 3.2
			if normalized_x * normalized_x \
					+ normalized_y * normalized_y > 1.0:
				continue
			var cell := pond_origin + Vector2i(x, y)
			world.set_ground(cell, World.GROUND_WATER)
			expected_cells.append(cell)
	var isolated := pond_origin + Vector2i(13, 0)
	world.set_ground(isolated, World.GROUND_WATER)
	for _index in range(3):
		await get_tree().process_frame
	var centre_body := world.water_body_id_at(center)
	var neighbour_body := world.water_body_id_at(
		pond_origin + Vector2i(4, 3))
	var isolated_body := world.water_body_id_at(isolated)
	failed += _check(
		"逐格绘制与 4 向连通",
		world.water_cell_count == expected_cells.size() + 1
			and world.water_body_count == 2
			and centre_body == neighbour_body
			and centre_body != isolated_body,
		"cells=%d bodies=%d centre=%s isolated=%s" % [
			world.water_cell_count,
			world.water_body_count,
			str(centre_body),
			str(isolated_body),
		])
	failed += _check(
		"水格阻挡行走与建筑",
		not world.is_walkable(center)
			and not world.can_place(center, Vector2i(1, 1)),
		"walkable=%s can_place=%s" % [
			str(world.is_walkable(center)),
			str(world.can_place(center, Vector2i(1, 1))),
		])
	var water_info := DataRegistry.ground_tile_config(
		World.GROUND_WATER)
	var water_coords: Array = water_info.get("coords", [])
	failed += _check(
		"建造画笔素材与价格已接入",
		str(water_info.get("atlas", "")).ends_with(
			"water_channel_runtime/river_bed_lawn_atlas.png")
			and water_coords.size() == 2
			and int(water_coords[0]) == 3
			and int(water_coords[1]) == 3
			and int(water_info.get("source", 0)) == 6
			and int(DataRegistry.ground_config().get(
				"cost",
				{}).get("water", 0)) == 45,
		JSON.stringify(water_info))
	var overlay_sources_ok := true
	var overlay_tiles: Dictionary = {}
	for overlay_cell in world.water_overlay.get_used_cells():
		if world.water_overlay.get_cell_source_id(overlay_cell) != 6:
			overlay_sources_ok = false
			break
		overlay_tiles[world.water_overlay.get_cell_atlas_coords(
			overlay_cell)] = true
	var overlay_signature := _connection_signature(world.water_overlay)
	var surface_signature := _connection_signature(
		world.water_surface_overlay)
	var mapped_indices: Dictionary = {}
	var mapping: Array = World.WATER_OVERLAY_TILE_FOR_MASK
	for tile_index in mapping:
		mapped_indices[int(tile_index)] = true
	var water_atlas_image := (
		load(str(water_info.get("atlas", ""))) as Texture2D
	).get_image()
	var brown_tile_used := false
	for atlas_coords in overlay_tiles.keys():
		var coords: Vector2i = atlas_coords
		var tile_image := water_atlas_image.get_region(Rect2i(
			coords.x * 32,
			coords.y * 32,
			32,
			32))
		for y in range(tile_image.get_height()):
			for x in range(tile_image.get_width()):
				var color := tile_image.get_pixel(x, y)
				if color.r > color.g * 1.06 \
						and color.g > color.b * 1.08:
					brown_tile_used = true
					break
			if brown_tile_used:
				break
		if brown_tile_used:
			break
	failed += _check(
		"双网格映射覆盖全部 16 图块",
		not world.water_overlay.get_used_cells().is_empty()
			and overlay_sources_ok
			and mapping.size() == 16
			and mapped_indices.size() == 16
			and overlay_tiles.size() > 1
			and brown_tile_used
			and not overlay_signature.is_empty()
			and overlay_signature == surface_signature
			and world.ground_type(center) == underlying_before,
		"overlay_cells=%d used_tiles=%d mapping=%d brown=%s surface_match=%s ground=%s" % [
			world.water_overlay.get_used_cells().size(),
			overlay_tiles.size(),
			mapped_indices.size(),
			str(brown_tile_used),
			str(overlay_signature == surface_signature),
			world.ground_type(center),
		])
	var hud := main.get_node_or_null("HUD")
	failed += _check(
		"HUD 仅保留水渠建造入口",
		hud != null
			and hud.water_button != null
			and hud.get("water_level_slider") == null
			and hud.get("water_level_label") == null,
		"button=%s slider=%s label=%s" % [
			str(hud != null and hud.water_button != null),
			str(hud != null and hud.get("water_level_slider") != null),
			str(hud != null and hud.get("water_level_label") != null),
		])
	await get_tree().process_frame
	var bed_material := world.water_overlay.material as ShaderMaterial
	var surface_material := world.water_surface_overlay.material as ShaderMaterial
	var surface_enabled := -1.0
	var surface_only := -1.0
	var bed_enabled := -1.0
	var shader_field: Texture2D = null
	var shader_fill_mask: Texture2D = null
	if surface_material != null:
		surface_enabled = float(surface_material.get_shader_parameter(
			"buildable_water_enabled"))
		surface_only = float(surface_material.get_shader_parameter(
			"buildable_water_surface_only"))
		shader_field = surface_material.get_shader_parameter(
			"buildable_water_field_texture") as Texture2D
		shader_fill_mask = surface_material.get_shader_parameter(
			"buildable_water_fill_mask_texture") as Texture2D
	if bed_material != null:
		bed_enabled = float(bed_material.get_shader_parameter(
			"buildable_water_enabled"))
	failed += _check(
		"唯一水面材质使用水域遮罩，河床层保持干燥",
		surface_material != null
			and bed_material != null
			and surface_material != bed_material
			and surface_enabled > 0.5
			and surface_only > 0.5
			and bed_enabled < 0.5
			and shader_field == world.water_field_texture
			and shader_fill_mask != null,
		"surface=%.1f surface_only=%.1f bed=%.1f field=%s mask=%s" % [
			surface_enabled,
			surface_only,
			bed_enabled,
			str(shader_field != null),
			str(shader_fill_mask != null),
		])
	var bed_audit_value: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(
			"res://art/generated/water_channel_runtime/"
				+ "river_bed_lawn_atlas_audit.json"))
	var bed_audit: Dictionary = bed_audit_value \
		if bed_audit_value is Dictionary else {}
	var bed_meta: Dictionary = spring.surface_meta.get(
		bed_material,
		{}) if spring.surface_meta.get(
			bed_material,
			{}) is Dictionary else {}
	failed += _check(
		"水渠底床使用噪波草坪新图集且不积雪",
		bed_material != null
			and bed_material.shader != null
			and bed_material.shader.resource_path.ends_with(
				"spring_tile.gdshader")
			and not bed_audit.is_empty()
			and int(bed_audit.get("replaced_bed_pixels", 0)) > 0
			and int(bed_audit.get(
				"preserved_bank_or_line_pixels",
				0)) > 0
			and not bool(bed_audit.get("snow_enabled", true))
			and str(bed_meta.get("snow_layer_kind", "")) == "none",
		"shader=%s replaced=%d preserved=%d snow=%s" % [
			bed_material.shader.resource_path.get_file() \
				if bed_material != null and bed_material.shader != null \
				else "null",
			int(bed_audit.get("replaced_bed_pixels", 0)),
			int(bed_audit.get(
				"preserved_bank_or_line_pixels",
				0)),
			str(bed_meta.get("snow_layer_kind", "")),
		])
	var runtime_audit: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(
			"res://art/generated/water_channel_runtime/"
				+ "water_runtime_mask_audit.json"))
	var audit: Dictionary = runtime_audit if runtime_audit is Dictionary else {}
	failed += _check(
		"白色水位线不超出棕色区域",
		not audit.is_empty()
			and int(audit.get(
				"line_outside_brown_pixels",
				1)) == 0,
		JSON.stringify(audit))
	failed += _check(
		"所有有素材的图块均生成水体，仅白线以上棕色岸面保持干燥",
		not audit.is_empty()
			and int(audit.get("material_tiles", 0)) == 15
			and int(audit.get("tiles_with_water_mask", 0)) == 15
			and int(audit.get("unmasked_bed_pixels", 1)) == 0
			and int(audit.get("mask_outside_alpha_pixels", 1)) == 0
			and int(audit.get("dry_brown_pixels", 0)) > 0
			and int(audit.get("water_masked_pixels", 0))
				+ int(audit.get("dry_brown_pixels", 0))
				== int(audit.get("opaque_pixels", -1)),
		"tiles=%.0f/%.0f water=%.0f dry_brown=%.0f unmasked=%.0f outside_alpha=%.0f" % [
			float(audit.get("tiles_with_water_mask", 0)),
			float(audit.get("material_tiles", 0)),
			float(audit.get("water_masked_pixels", 0)),
			float(audit.get("dry_brown_pixels", 0)),
			float(audit.get("unmasked_bed_pixels", 0)),
			float(audit.get("mask_outside_alpha_pixels", 0)),
		])
	var saved := SaveManager.save_game(1)
	var data := SaveManager.load_game(1)
	world.set_ground(center, World.GROUND_WILD)
	for _index in range(2):
		await get_tree().process_frame
	SaveManager.apply_save(data)
	for _index in range(2):
		await get_tree().process_frame
	failed += _check(
		"水渠覆盖层随存档恢复",
		saved
			and world.is_water_cell(center)
			and world.water_cell_count == expected_cells.size() + 1,
		"center_water=%s center_kind=%s cells=%d" % [
			str(world.is_water_cell(center)),
			world.ground_type(center),
			world.water_cell_count,
		])
	# 截图只保留主池塘，并把水位调到能同时看见岸线和深水的区间。
	world.set_ground(isolated, World.GROUND_WILD)
	gallery_origin = _find_clear_origin(
		world,
		Vector2i(9, 8),
		Vector2i(76, 24))
	if gallery_origin.x >= 0:
		_paint_connection_gallery(world, gallery_origin)
	for _index in range(3):
		await get_tree().process_frame
	var visible_masks: Dictionary = {}
	var mapping_errors: Array[String] = []
	for overlay_cell in world.water_overlay.get_used_cells():
		var mask := _water_mask_at(world, overlay_cell)
		visible_masks[mask] = true
		var expected_index := int(mapping[mask])
		var expected_coords := Vector2i(
			expected_index % 4,
			int(expected_index / 4))
		if world.water_overlay.get_cell_atlas_coords(overlay_cell) \
				!= expected_coords \
				or world.water_surface_overlay.get_cell_atlas_coords(
					overlay_cell) != expected_coords \
				or world.water_surface_overlay.get_cell_source_id(
					overlay_cell) != 6:
			mapping_errors.append("%s:mask%d" % [
				str(overlay_cell),
				mask,
			])
	var missing_masks: Array[int] = []
	for mask in range(1, 16):
		if not visible_masks.has(mask):
			missing_masks.append(mask)
	failed += _check(
		"全部 15 种可绘制四角连接均使用对应图块",
		gallery_origin.x >= 0
			and missing_masks.is_empty()
			and mapping_errors.is_empty()
			and _connection_signature(world.water_overlay)
				== _connection_signature(world.water_surface_overlay),
		"gallery=%s visible=%d missing=%s errors=%d" % [
			str(gallery_origin),
			visible_masks.size(),
			str(missing_masks),
			mapping_errors.size(),
		])
	var puddle_reflection_strength := float(
		surface_material.get_shader_parameter("rain_reflection_strength"))
	var ripple_world_px := float(surface_material.get_shader_parameter(
		"buildable_water_ripple_world_px"))
	var ripple_screen_scale := surface_material.get_shader_parameter(
		"buildable_water_ripple_screen_scale") as Vector2
	var ripple_scale := surface_material.get_shader_parameter(
		"buildable_water_ripple_scale_px") as Vector2
	var ripple_speed := float(surface_material.get_shader_parameter(
		"buildable_water_ripple_speed"))
	var ripple_vertical_ratio := float(
		surface_material.get_shader_parameter(
			"buildable_water_ripple_vertical_ratio"))
	var surface_max_alpha := float(surface_material.get_shader_parameter(
		"water_surface_max_alpha"))
	var reflection_texture := surface_material.get_shader_parameter(
		"water_reflection_texture") as Texture2D
	var rain_noise_texture := surface_material.get_shader_parameter(
		"rain_noise_texture") as Texture2D
	var caustic_texture := bed_material.get_shader_parameter(
		"buildable_water_caustic_texture") as Texture2D
	var bed_caustic_enabled := float(bed_material.get_shader_parameter(
		"buildable_water_caustic_enabled"))
	var surface_caustic_enabled := float(
		surface_material.get_shader_parameter(
			"buildable_water_caustic_enabled"))
	var caustic_scale := float(bed_material.get_shader_parameter(
		"buildable_water_caustic_scale_px"))
	var caustic_vertical_scale := float(
		bed_material.get_shader_parameter(
			"buildable_water_caustic_vertical_scale"))
	var caustic_offset := bed_material.get_shader_parameter(
		"buildable_water_caustic_offset_px") as Vector2
	var caustic_strength := float(bed_material.get_shader_parameter(
		"buildable_water_caustic_strength"))
	var caustic_opacity_multiplier := float(
		bed_material.get_shader_parameter(
			"buildable_water_caustic_opacity_multiplier"))
	var caustic_speed_a := bed_material.get_shader_parameter(
		"buildable_water_caustic_speed_a") as Vector2
	var caustic_speed_b := bed_material.get_shader_parameter(
		"buildable_water_caustic_speed_b") as Vector2
	var tile_shader_source := FileAccess.get_file_as_string(
		"res://shaders/lighting_v2/spring_tile.gdshader")
	var rain_noise_image := rain_noise_texture.get_image() \
		if rain_noise_texture != null else null
	var caustic_image := caustic_texture.get_image() \
		if caustic_texture != null else null
	var caustic_audit_value: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(
			"res://art/generated/water_channel_runtime/"
				+ "water_caustic_texture_audit.json"))
	var caustic_audit: Dictionary = caustic_audit_value \
		if caustic_audit_value is Dictionary else {}
	var ripple_camera := get_viewport().get_camera_2d()
	var ripple_scale_follows_zoom := false
	if ripple_camera != null:
		var viewport_size := get_viewport().get_visible_rect().size
		var expected_scale: Vector2 = spring._water_ripple_screen_scale_for(
			ripple_camera.zoom,
			viewport_size)
		var doubled_scale: Vector2 = spring._water_ripple_screen_scale_for(
			ripple_camera.zoom * 2.0,
			viewport_size)
		ripple_scale_follows_zoom = \
			ripple_screen_scale.is_equal_approx(expected_scale) \
			and doubled_scale.is_equal_approx(expected_scale * 2.0)
	var noise_audit_value: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(
			"res://art/generated/water_channel_runtime/"
				+ "water_noise_set_audit.json"))
	var noise_audit: Dictionary = noise_audit_value \
		if noise_audit_value is Dictionary else {}
	failed += _check(
		"旧高光与噪声扭曲已移除，并接入水平波纹反射",
		puddle_reflection_strength > 0.0
			and is_equal_approx(ripple_world_px, 6.0)
			and ripple_scale_follows_zoom
			and ripple_scale.is_equal_approx(Vector2(900.0, 420.0))
			and is_equal_approx(ripple_speed, 0.85)
			and is_equal_approx(ripple_vertical_ratio, 0.035)
			and is_equal_approx(surface_max_alpha, 0.8)
			and reflection_texture != null
			and rain_noise_texture != null
			and rain_noise_texture.resource_path.ends_with(
				"puddle_shape_noise.png")
			and tile_shader_source.contains(
				"buildable_water_ripple_world_px")
			and tile_shader_source.contains(
				"buildable_water_ripple_screen_scale")
			and tile_shader_source.contains(
				"water_ripple_warp(")
			and tile_shader_source.contains(
				"horizontal_ripple")
			and not tile_shader_source.contains(
				"buildable_water_highlight")
			and not tile_shader_source.contains(
				"buildable_water_reflection_noise_texture")
			and tile_shader_source.contains(
				"exposed_water_surface")
			and tile_shader_source.count(
				"buildable_deep_puddle_water_surface(") >= 3
			and tile_shader_source.contains("build_sky_reflection(")
			and tile_shader_source.contains(
				"sky_reflection.gdshaderinc")
			and spring.rain_reflection_viewport.render_target_update_mode \
				in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED],
		"puddle=%.2f ripple_world_px=%.2f screen_scale=%s zoom_bound=%s scale=%s speed=%.2f vertical=%.2f alpha=%.2f reflection=%s noise=%s viewport=%d" % [
			puddle_reflection_strength,
			ripple_world_px,
			str(ripple_screen_scale),
			str(ripple_scale_follows_zoom),
			str(ripple_scale),
			ripple_speed,
			ripple_vertical_ratio,
			surface_max_alpha,
			str(reflection_texture != null),
			rain_noise_texture.resource_path.get_file() \
				if rain_noise_texture != null else "null",
			spring.rain_reflection_viewport.render_target_update_mode,
		])
	failed += _check(
		"水下地面焦散使用自制彩色纹理与双反向Panner",
		caustic_texture != null
			and caustic_texture.resource_path.ends_with(
				"water_caustic_texture.png")
			and caustic_image != null
			and caustic_image.get_size() == Vector2i(512, 512)
			and is_equal_approx(bed_caustic_enabled, 1.0)
			and surface_caustic_enabled < 0.5
			and is_equal_approx(caustic_scale, 220.0)
			and is_equal_approx(
				caustic_vertical_scale,
				0.7071067811865476)
			and caustic_offset.is_equal_approx(Vector2(0.0, 8.0))
			and is_equal_approx(caustic_strength, 1.0)
			and is_equal_approx(caustic_opacity_multiplier, 0.5)
			and caustic_speed_a.is_equal_approx(Vector2(0.018, 0.011))
			and caustic_speed_b.is_equal_approx(Vector2(0.013, 0.016))
			and caustic_audit.get("generator", "") == \
				"res://tools/generate_water_caustic_field.gd"
			and caustic_audit.get("license", "") == \
				"Original project-generated texture"
			and caustic_audit.get("runtime_motion", "") == \
				"two opposite panners combined with min()"
			and is_equal_approx(
				float(caustic_audit.get(
					"rgb_dispersion_pixels",
					0.0)),
				2.0)
			and is_equal_approx(
				float(caustic_audit.get(
					"junction_glow_strength",
					0.0)),
				0.82)
			and tile_shader_source.contains(
				"buildable_water_caustic_texture")
			and tile_shader_source.contains(
				"buildable_water_caustic_speed_a")
			and tile_shader_source.contains(
				"buildable_water_caustic_speed_b")
			and tile_shader_source.contains(
				"vec3 caustic = min(caustic_a, caustic_b)")
			and tile_shader_source.contains(
				"buildable_water_caustic_offset_px")
			and tile_shader_source.contains(
				"buildable_water_caustic_vertical_scale")
			and tile_shader_source.contains(
				"buildable_water_caustic_light(")
			and tile_shader_source.contains(
				"reflection_luminance")
			and tile_shader_source.contains(
				"lamp_luminance")
			and tile_shader_source.contains(
				"reflection_visibility")
			and tile_shader_source.contains(
				"cloud_caustic_attenuation")
			and tile_shader_source.contains(
				"cloud_occlusion * cloud_shadow_direct_strength")
			and tile_shader_source.contains(
				"caustic_lamp_visibility")
			and tile_shader_source.contains(
				"moon_ambient_luminance")
			and tile_shader_source.contains(
				"moon_ambient_gate")
			and tile_shader_source.contains(
				"moon_cloud_attenuation")
			and tile_shader_source.contains(
				"moon_ambient_visibility")
			and tile_shader_source.contains(
				"sky_reflect_moon_visibility")
			and tile_shader_source.contains(
				"* water_brightness")
			and tile_shader_source.contains(
				"buildable_water_caustic_opacity_multiplier")
			and tile_shader_source.contains(
				"buildable_water_surface_only < 0.5")
			and tile_shader_source.contains(
				"smoothstep(0.02, 0.98, base.a)")
			and tile_shader_source.contains(
				"brown_surface_mask")
			and tile_shader_source.contains(
				"lit += caustic_light")
			and not tile_shader_source.contains(
				"buildable_water_caustic_atlas_texture")
			and not tile_shader_source.contains(
				"buildable_water_bed_caustic"),
		"texture=%s size=%s enabled=bed%.0f/surface%.0f scale=%.0f y_scale=%.4f offset=%s strength=%.2f opacity_mul=%.2f speed_a=%s speed_b=%s" % [
			caustic_texture.resource_path.get_file() \
				if caustic_texture != null else "null",
			str(Vector2i(
				caustic_image.get_width(),
				caustic_image.get_height())) \
					if caustic_image != null else "null",
			bed_caustic_enabled,
			surface_caustic_enabled,
			caustic_scale,
			caustic_vertical_scale,
			str(caustic_offset),
			caustic_strength,
			caustic_opacity_multiplier,
			str(caustic_speed_a),
			str(caustic_speed_b),
		])
	var reflection_probe := Sprite2D.new()
	var reflection_light_root_excluded := false
	if spring._lamp_overlay_root != null:
		spring._lamp_overlay_root.add_child(reflection_probe)
		reflection_light_root_excluded = \
			spring._rain_reflection_excludes(reflection_probe)
		reflection_probe.queue_free()
	else:
		reflection_probe.queue_free()
	failed += _check(
		"路灯地面光池与灯头辉光不进入水面反射",
		spring._lamp_overlay_root != null
			and bool(spring._lamp_overlay_root.get_meta(
				"exclude_rain_reflection",
				false))
			and reflection_light_root_excluded,
		"light_root=%s excluded=%s" % [
			str(spring._lamp_overlay_root != null),
			str(reflection_light_root_excluded),
		])
	failed += _check(
		"雨坑形状噪声保持压缩尺寸与无缝采样",
		rain_noise_image != null
			and rain_noise_image.get_width() == 512
			and rain_noise_image.get_height() == 362
			and not noise_audit.is_empty()
			and not bool(noise_audit.get("cropped", true))
			and is_equal_approx(
				float(noise_audit.get("height_scale", 0.0)),
				1.0 / sqrt(2.0)),
		"size=%s audit=%s" % [
			str(Vector2i(
				rain_noise_image.get_width(),
				rain_noise_image.get_height())) if rain_noise_image != null else "null",
			JSON.stringify(noise_audit),
		])
	var sky_cloud_texture := surface_material.get_shader_parameter(
		"sky_reflect_cloud_texture") as Texture2D
	var sky_ripple_texture := surface_material.get_shader_parameter(
		"sky_reflect_ripple_texture") as Texture2D
	var sky_ripple_scale := surface_material.get_shader_parameter(
		"sky_reflect_ripple_scale_px") as Vector2
	var sky_wave_world_px := float(surface_material.get_shader_parameter(
		"sky_reflect_wave_world_px"))
	var sky_wave_screen_scale := surface_material.get_shader_parameter(
		"sky_reflect_wave_screen_scale") as Vector2
	var sky_ripple_speed := float(surface_material.get_shader_parameter(
		"sky_reflect_ripple_speed"))
	var sky_ripple_vertical := float(surface_material.get_shader_parameter(
		"sky_reflect_ripple_vertical_ratio"))
	var shared_sky_sources_ok := true
	for shader_path in [
		"res://shaders/lighting_v2/spring_tile.gdshader",
		"res://shaders/grass_field/grass_field_base.gdshader",
		"res://shaders/lawn_field/lawn_field.gdshader",
		"res://shaders/wasteland_field/wasteland_field.gdshader",
	]:
		var source := FileAccess.get_file_as_string(shader_path)
		shared_sky_sources_ok = shared_sky_sources_ok \
			and source.contains("sky_reflection.gdshaderinc") \
			and source.contains("build_sky_reflection(")
	failed += _check(
		"所有动态水面共用天空四段渐变、云场和波纹参数",
		sky_cloud_texture != null
			and sky_cloud_texture.resource_path.ends_with(
				"fog_density.png")
			and sky_ripple_texture != null
			and sky_ripple_texture.resource_path.ends_with(
				"water_wave_noise.png")
			and sky_ripple_scale.is_equal_approx(Vector2(900.0, 420.0))
			and is_equal_approx(sky_ripple_speed, 0.85)
			and is_equal_approx(sky_ripple_vertical, 0.035)
			and is_equal_approx(sky_wave_world_px, 12.0)
			and sky_wave_screen_scale.is_equal_approx(
				ripple_screen_scale)
			and float(surface_material.get_shader_parameter(
				"sky_reflect_strength")) > 0.0
			and float(surface_material.get_shader_parameter(
				"sky_water_channel_strength")) > 0.0
			and float(surface_material.get_shader_parameter(
				"sky_water_deep_strength")) > 0.0
			and float(surface_material.get_shader_parameter(
				"sky_water_shallow_strength")) > 0.0
			and float(surface_material.get_shader_parameter(
				"sky_water_snowmelt_strength")) > 0.0
			and float(surface_material.get_shader_parameter(
				"sky_reflect_view_reflection_mix")) > 0.5
			and spring.rain_reflection_viewport.transparent_bg
			and not spring.rain_reflection_sky_rect.visible
			and FileAccess.get_file_as_string(
				"res://shaders/lighting_v2/spring_tile.gdshader").contains(
					"view_reflection_sample.a")
			and surface_material.get_shader_parameter(
				"sky_reflect_moon_visibility") != null
			and surface_material.get_shader_parameter(
				"sky_reflect_moon_position") is Vector2
			and shared_sky_sources_ok,
		"cloud=%s ripple=%s/%s/%.2f/%.2f world_px=%.2f screen_scale=%s shared=%s object_overlay=%s channel=%.2f deep=%.2f shallow=%.2f snowmelt=%.2f" % [
			sky_cloud_texture.resource_path.get_file() \
				if sky_cloud_texture != null else "null",
			sky_ripple_texture.resource_path.get_file() \
				if sky_ripple_texture != null else "null",
			str(sky_ripple_scale),
			sky_ripple_speed,
			sky_ripple_vertical,
			sky_wave_world_px,
			str(sky_wave_screen_scale),
			str(shared_sky_sources_ok),
			str(spring.rain_reflection_viewport.transparent_bg
				and not spring.rain_reflection_sky_rect.visible),
			float(surface_material.get_shader_parameter(
				"sky_water_channel_strength")),
			float(surface_material.get_shader_parameter(
				"sky_water_deep_strength")),
			float(surface_material.get_shader_parameter(
				"sky_water_shallow_strength")),
			float(surface_material.get_shader_parameter(
				"sky_water_snowmelt_strength")),
		])
	var sky_day_backup := GameState.day
	WorldWeather.clear_weather_events()
	GameState.day = 15
	var noon_light: Dictionary = spring._sample_light_state(12.0)
	spring._update_current_sky_state(noon_light, 12.0)
	var noon_sky: Dictionary = spring._current_sky_state.duplicate(true)
	GameState.day = 17
	spring._moon_sample_day = -1
	spring._moon_sample_hour = -INF
	spring._moon_visibility = 1.0
	var night_base: Dictionary = spring._sample_light_state(0.0)
	var moon_light: Dictionary = spring._moon_adjusted_light_state(
		night_base,
		0.0,
		0.0)
	spring._update_current_sky_state(moon_light, 0.0)
	var moon_sky: Dictionary = spring._current_sky_state.duplicate(true)
	WorldWeather.trigger_weather_event("cloud", "large", 4.0)
	WorldWeather.set_weather_event_remaining_hours("cloud", 1.5)
	spring._moon_sample_day = -1
	spring._moon_sample_hour = -INF
	var cloud_moon_light: Dictionary = spring._moon_adjusted_light_state(
		night_base,
		0.0,
		0.0)
	spring._update_current_sky_state(cloud_moon_light, 0.0)
	var cloud_sky: Dictionary = spring._current_sky_state.duplicate(true)
	var sky_cycle_ok := float(noon_sky.get(
		"reflection_strength",
		0.0)) > 0.75 \
		and is_zero_approx(float(noon_sky.get(
			"cloud_shape_strength",
			-1.0))) \
		and is_zero_approx(float(noon_sky.get(
			"cloud_shape_coverage",
			-1.0))) \
		and is_zero_approx(float(noon_sky.get(
			"moon_disc_visibility",
			-1.0))) \
		and is_zero_approx(float(noon_sky.get(
			"night_factor",
			-1.0))) \
		and float(moon_sky.get(
			"moon_water_reflection",
			0.0)) > 0.0 \
		and float(moon_sky.get(
			"night_factor",
			0.0)) > 0.99 \
		and float(moon_sky.get(
			"moon_disc_visibility",
			0.0)) > 0.9 \
		and float((moon_sky.get(
			"moon_disc_position",
			Vector2.ZERO) as Vector2).y) < 0.45 \
		and float(moon_sky.get(
			"star_visibility",
			1.0)) < 0.2 \
		and float(cloud_sky.get(
			"cloud_shape_strength",
			0.0)) > 0.3 \
		and float(cloud_sky.get(
			"moon_water_reflection",
			0.0)) > 0.0 \
		and float(cloud_sky.get(
			"moon_water_reflection",
			1.0)) < float(moon_sky.get(
				"moon_water_reflection",
				0.0)) \
		and float(cloud_sky.get(
			"cloud_shape_coverage",
			0.0)) > 0.05
	failed += _check(
		"正午、满月与阴天驱动不同天空反射和云团形状",
		sky_cycle_ok,
		"noon=%.2f moon=%.2f stars=%.2f cloud=%.2f coverage=%.2f" % [
			float(noon_sky.get("reflection_strength", 0.0)),
			float(moon_sky.get("moon_water_reflection", 0.0)),
			float(moon_sky.get("star_visibility", 0.0)),
			float(cloud_sky.get("cloud_shape_strength", 0.0)),
			float(cloud_sky.get("cloud_shape_coverage", 0.0)),
		])
	var cloud_event_metrics: Array[Dictionary] = []
	for size_id in ["small", "medium", "large"]:
		WorldWeather.clear_weather_events()
		WorldWeather.trigger_weather_event("cloud", size_id, 4.0)
		WorldWeather.set_weather_event_remaining_hours("cloud", 1.5)
		spring._update_current_sky_state(moon_light, 0.0)
		cloud_event_metrics.append({
			"size": size_id,
			"strength": float(spring._current_sky_state.get(
				"cloud_shape_strength",
				0.0)),
			"coverage": float(spring._current_sky_state.get(
				"cloud_shape_coverage",
				0.0)),
			"weather_id": str(spring._current_sky_state.get(
				"weather_id",
				"")),
		})
	var cloud_events_scaled := \
		float(cloud_event_metrics[0]["strength"]) \
			< float(cloud_event_metrics[1]["strength"]) \
		and float(cloud_event_metrics[1]["strength"]) \
			< float(cloud_event_metrics[2]["strength"]) \
		and float(cloud_event_metrics[0]["coverage"]) \
			< float(cloud_event_metrics[1]["coverage"]) \
		and float(cloud_event_metrics[1]["coverage"]) \
			< float(cloud_event_metrics[2]["coverage"])
	failed += _check(
		"无云事件云形为零，小型 / 中型 / 大型云事件逐级增加",
		cloud_events_scaled,
		JSON.stringify(cloud_event_metrics))
	WorldWeather.clear_weather_events()
	GameState.day = sky_day_backup
	var bank_cell := Vector2i(-1, -1)
	for water_cell in world.water_cells.keys():
		var candidate: Vector2i = (water_cell as Vector2i) + Vector2i.UP
		if world.build_area.has_point(candidate) \
				and not world.water_cells.has(candidate) \
				and not world.occupancy.has(candidate) \
				and not world.is_wall(candidate):
			bank_cell = candidate
			break
	if bank_cell.x >= 0:
		world.set_ground(bank_cell, World.GROUND_PATH)
		await get_tree().process_frame
	var bank_x := world.cell_center(bank_cell).x
	var bank_top := float(bank_cell.y * World.CELL)
	var safe_point := Vector2(
		bank_x,
		bank_top + float(World.CELL) * 0.5)
	var blocked_point := Vector2(
		bank_x,
		bank_top + float(World.CELL) * 0.75)
	var player = world.player_avatar
	var visitor_probe = ACTOR_SCRIPT.new()
	visitor_probe.world = world
	var visitor_lane: Vector2 = visitor_probe._path_waypoint(bank_cell)
	var visitor_target := Vector2(
		bank_x,
		bank_top + float(World.CELL) * 0.42)
	var visitor_resolved: Vector2 = visitor_probe._resolve_water_bank_step(
		visitor_lane,
		visitor_target)
	var visitor_lane_safe: bool = \
		not visitor_probe._actor_foot_blocked_at_water_bank(visitor_lane)
	var visitor_lower_blocked: bool = \
		visitor_probe._actor_foot_blocked_at_water_bank(
			Vector2(bank_x, bank_top + 12.0))
	visitor_probe.free()
	failed += _check(
		"水渠北侧相邻格仅下 1/3 阻止玩家与游客进入",
		bank_cell.x >= 0
			and world.is_walkable(bank_cell)
			and not world.is_water_north_bank_blocked_at(safe_point)
			and world.is_water_north_bank_blocked_at(blocked_point)
			and player != null
			and player._can_stand(Vector2(bank_x, bank_top + 4.0))
			and not player._can_stand(Vector2(bank_x, bank_top + 6.0))
			and visitor_lane_safe
			and visitor_lower_blocked
			and visitor_resolved.y <= visitor_lane.y + 0.01,
		"cell=%s safe=%s blocked=%s player_safe=%s player_blocked=%s visitor_lane=%.1f visitor_resolved=%.1f" % [
			str(bank_cell),
			str(not world.is_water_north_bank_blocked_at(safe_point)),
			str(world.is_water_north_bank_blocked_at(blocked_point)),
			str(player != null and player._can_stand(
				Vector2(bank_x, bank_top + 4.0))),
			str(player != null and not player._can_stand(
				Vector2(bank_x, bank_top + 6.0))),
			visitor_lane.y,
			visitor_resolved.y,
		])
	var previous_day := GameState.day
	var days_per_year := SeasonCalendar.days_per_season \
		* maxi(SeasonCalendar.seasons.size(), 1)
	var year_index := floori(
		float(previous_day - 1) / float(maxi(days_per_year, 1)))
	GameState.day = year_index * days_per_year \
		+ SeasonCalendar.days_per_season * 3 + 1
	world._apply_ground_season("winter")
	for _index in range(3):
		await get_tree().process_frame
	var ice_approach: Array = world.find_path_cells(bank_cell, center)
	var static_ice_flag := float(surface_material.get_shader_parameter(
		"buildable_water_static_ice"))
	var static_ice_texture := surface_material.get_shader_parameter(
		"buildable_water_static_ice_texture") as Texture2D
	var static_ice_y_compression := float(
		surface_material.get_shader_parameter(
			"buildable_water_static_ice_y_compression"))
	var bed_static_ice_flag := float(bed_material.get_shader_parameter(
		"buildable_water_static_ice"))
	var winter_bed_caustic_enabled := float(
		bed_material.get_shader_parameter(
			"buildable_water_caustic_enabled"))
	var winter_surface_caustic_enabled := float(
		surface_material.get_shader_parameter(
			"buildable_water_caustic_enabled"))
	var static_ice_image := static_ice_texture.get_image() \
		if static_ice_texture != null else null
	var ice_surface_audit_value: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(
			"res://art/generated/water_channel_runtime/"
				+ "ice_surface_cracked_audit.json"))
	var ice_surface_audit: Dictionary = ice_surface_audit_value \
		if ice_surface_audit_value is Dictionary else {}
	failed += _check(
		"冬季水渠切换为可行走冰面并重算寻路",
		world.is_winter_ice_enabled()
			and world.is_ice_cell(center)
			and world.is_walkable(center)
			and not ice_approach.is_empty()
			and not world.is_water_north_bank_blocked_at(blocked_point)
			and world.ground_kind_name(center).begins_with("冰面"),
		"winter=%s walkable=%s bank=%s path=%d kind=%s" % [
			str(world.is_winter_ice_enabled()),
			str(world.is_walkable(center)),
			str(world.is_water_north_bank_blocked_at(blocked_point)),
			ice_approach.size(),
			world.ground_kind_name(center),
		])
	failed += _check(
		"冬季像素冰面仅覆盖水面材质遮罩",
		is_equal_approx(static_ice_flag, 1.0)
			and bed_static_ice_flag < 0.5
			and winter_bed_caustic_enabled < 0.5
			and winter_surface_caustic_enabled < 0.5
			and static_ice_texture != null
			and static_ice_texture.resource_path.ends_with(
				"ice_surface_cracked.png")
			and static_ice_image != null
			and static_ice_image.get_width() == 768
			and static_ice_image.get_height() == 896
			and is_equal_approx(
				static_ice_y_compression,
				World.TEXTURE_Y_COMPRESSION)
			and bool(ice_surface_audit.get("pixel_aligned", false))
			and int(ice_surface_audit.get("tile_size", 0)) == 32
			and is_zero_approx(float(ice_surface_audit.get(
				"seam_max_error",
				1.0)))
			and float(ice_surface_audit.get(
				"line_coverage",
				0.0)) > 0.05
			and tile_shader_source.contains(
				"buildable_water_static_ice_texture"),
		"surface=%.1f bed=%.1f caustic=%.1f/%.1f texture=%s size=%s squash=%.5f grid=%s seam=%.5f" % [
			static_ice_flag,
			bed_static_ice_flag,
			winter_bed_caustic_enabled,
			winter_surface_caustic_enabled,
			static_ice_texture.resource_path.get_file() \
				if static_ice_texture != null else "null",
			str(Vector2i(
				static_ice_image.get_width(),
				static_ice_image.get_height())) \
					if static_ice_image != null else "null",
			static_ice_y_compression,
			str(ice_surface_audit.get("grid_cells", [])),
			float(ice_surface_audit.get("seam_max_error", 1.0)),
		])
	failed += _check(
		"冬季不再因水渠持续刷新动态倒影",
		spring.rain_reflection_viewport.render_target_update_mode \
			== SubViewport.UPDATE_DISABLED,
		"viewport=%d" % spring.rain_reflection_viewport.render_target_update_mode)
	var ice_player = world.player_avatar
	var player_parent: Node = ice_player.get_parent()
	if player_parent != world.customers_root:
		ice_player.reparent(world.customers_root, true)
	ice_player.inside_reception = false
	ice_player.global_position = world.cell_center(center)
	ice_player._ice_velocity = Vector2.ZERO
	for _index in range(40):
		ice_player.move_step(Vector2.RIGHT, 1.0 / 60.0)
	var player_ice_speed: float = ice_player.current_ice_velocity().length()
	var player_release_start: Vector2 = ice_player.global_position
	for _index in range(120):
		ice_player.move_step(Vector2.ZERO, 1.0 / 60.0)
		if not ice_player.has_ice_velocity():
			break
	var player_slide_distance: float = ice_player.global_position.distance_to(
		player_release_start)
	var player_expected_speed := 96.0 * 2.0 / 3.0
	failed += _check(
		"玩家冰面最高速度为原来的 2/3 且松键后滑行",
		absf(player_ice_speed - player_expected_speed) <= 0.75
			and player_slide_distance > 4.0
			and player_slide_distance < 100.0
			and not ice_player.has_ice_velocity(),
		"speed=%.2f expected=%.2f slide=%.2f" % [
			player_ice_speed,
			player_expected_speed,
			player_slide_distance,
		])
	var ice_actor: Variant = ACTOR_SCRIPT.new()
	ice_actor.world = world
	ice_actor.global_position = world.cell_center(center)
	var actor_target: Vector2 = ice_actor.global_position + Vector2(200.0, 0.0)
	for _index in range(40):
		ice_actor._step_towards(actor_target, 1.0 / 60.0)
	var actor_ice_speed: float = ice_actor.current_ice_velocity().length()
	var actor_release_start: Vector2 = ice_actor.global_position
	for _index in range(120):
		if ice_actor._settle_ice_motion(1.0 / 60.0):
			break
	var actor_slide_distance: float = ice_actor.global_position.distance_to(
		actor_release_start)
	var actor_expected_speed := 74.0 * 2.0 / 3.0
	ice_actor.free()
	failed += _check(
		"游客与员工共用冰面 2/3 速度及惯性",
		absf(actor_ice_speed - actor_expected_speed) <= 0.75
			and actor_slide_distance > 3.0
			and actor_slide_distance < 80.0,
		"speed=%.2f expected=%.2f slide=%.2f" % [
			actor_ice_speed,
			actor_expected_speed,
			actor_slide_distance,
		])
	GameState.day = previous_day
	world._apply_ground_season(
		str(SeasonCalendar.date_info(previous_day).get("season_id", "spring")))
	print("[water-check] result: %s (failed %d)" % [
		"PASS" if failed == 0 else "FAIL",
		failed,
	])
	if failed != 0:
		get_tree().quit(1)
		return
	if hold_seconds > 0.0:
		await _hold_for_capture()
	get_tree().quit(0)


func _find_clear_origin(
		target_world: World,
		area: Vector2i,
		preferred := Vector2i(42, 52)) -> Vector2i:
	for radius in range(0, 28):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if radius > 0 \
						and maxi(absi(dx), absi(dy)) != radius:
					continue
				var origin := preferred + Vector2i(dx, dy)
				if _area_clear(target_world, origin, area):
					return origin
	return Vector2i(-1, -1)


func _area_clear(
		target_world: World,
		origin: Vector2i,
		area: Vector2i) -> bool:
	for y in range(area.y):
		for x in range(area.x):
			var cell := origin + Vector2i(x, y)
			if not target_world.build_area.has_point(cell):
				return false
			if target_world.occupancy.has(cell) \
					or target_world.is_wall(cell) \
					or target_world.water_cells.has(cell):
				return false
	return true


func _paint_connection_gallery(
		target_world: World,
		origin: Vector2i) -> void:
	for y in range(CONNECTION_SAMPLE.size()):
		var row: String = CONNECTION_SAMPLE[y]
		for x in range(row.length()):
			if row[x] != "#":
				continue
			target_world.set_ground(
				origin + Vector2i(x + 1, y + 1),
				World.GROUND_WATER)


func _water_mask_at(target_world: World, tile: Vector2i) -> int:
	var mask := 0
	if target_world.water_cells.has(tile + Vector2i(-1, -1)):
		mask |= 1
	if target_world.water_cells.has(tile + Vector2i(0, -1)):
		mask |= 2
	if target_world.water_cells.has(tile + Vector2i(-1, 0)):
		mask |= 4
	if target_world.water_cells.has(tile + Vector2i(0, 0)):
		mask |= 8
	return mask


func _connection_signature(layer: TileMapLayer) -> String:
	if layer == null:
		return ""
	var entries: Array[String] = []
	for cell in layer.get_used_cells():
		entries.append("%s:%d:%s" % [
			str(cell),
			layer.get_cell_source_id(cell),
			str(layer.get_cell_atlas_coords(cell)),
		])
	entries.sort()
	return "|".join(entries)


func _hold_for_capture() -> void:
	var hud := main.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	_add_reflection_fixture()
	var out_dir := "res://.tmp/water_feature_check"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var camera := get_viewport().get_camera_2d()
	if camera != null:
		camera.set_process(false)
		camera.zoom = Vector2(2.2, 2.2)
		camera.position = world.cell_center(
			gallery_origin + Vector2i(4, 4))
	GameClock.progress = 0.25
	GameClock.phase = GameClock.Phase.RUNNING
	GameClock.paused = false
	GameClock.cycle_length_seconds = 1000000000.0
	WorldWeather.trigger_weather_event("cloud", "medium", 1.0)
	WorldWeather.set_weather_event_remaining_hours("cloud", 0.5)
	if capture_sky_debug:
		spring.set_debug_mode(14)
	if capture_winter:
		var days_per_year := SeasonCalendar.days_per_season \
			* maxi(SeasonCalendar.seasons.size(), 1)
		var year_index := floori(
			float(GameState.day - 1) / float(maxi(days_per_year, 1)))
		GameState.day = year_index * days_per_year \
			+ SeasonCalendar.days_per_season * 3 + 1
		world._apply_ground_season("winter")
	for _index in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var reflection_image := spring.rain_reflection_viewport.get_texture() \
		.get_image()
	var reflection_capture_path := "%s/scene_reflection_overlay.png" % out_dir
	var reflection_capture_error := reflection_image.save_png(
		reflection_capture_path)
	var opaque_reflection_pixels := 0
	for y in range(0, reflection_image.get_height(), 4):
		for x in range(0, reflection_image.get_width(), 4):
			if reflection_image.get_pixel(x, y).a > 0.05:
				opaque_reflection_pixels += 1
	print("[water-check] 场景倒影透明层截图 -> %s (%s, 非透明采样 %d)" % [
		reflection_capture_path,
		error_string(reflection_capture_error),
		opaque_reflection_pixels,
	])
	var sky_image := get_viewport().get_texture().get_image()
	var sky_capture_path := "%s/sky_reflection_day_cloud.png" % out_dir
	var sky_capture_error := sky_image.save_png(sky_capture_path)
	var sky_material := world.water_surface_overlay.material as ShaderMaterial
	print("[water-check] 白天云层天空倒影截图 -> %s (%s)" % [
		sky_capture_path,
		error_string(sky_capture_error),
	])
	spring.set_process(false)
	sky_material.set_shader_parameter(
		"sky_reflect_cloud_strength",
		0.0)
	sky_material.set_shader_parameter(
		"sky_reflect_cloud_coverage",
		0.0)
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var no_cloud_image := get_viewport().get_texture().get_image()
	no_cloud_image.save_png(
		"%s/sky_reflection_no_cloud.png" % out_dir)
	spring.set_process(true)
	if sky_material != null:
		print("[water-check] sky uniform cloud=%.2f coverage=%.2f strength=%.2f zenith=%s horizon=%s moon=%.2f pos=%s stars=%.2f" % [
			float(sky_material.get_shader_parameter(
				"sky_reflect_cloud_softness")),
			float(sky_material.get_shader_parameter(
				"sky_reflect_cloud_coverage")),
			float(sky_material.get_shader_parameter(
				"sky_reflect_cloud_strength")),
			str(sky_material.get_shader_parameter(
				"sky_reflect_zenith_color")),
			str(sky_material.get_shader_parameter(
				"sky_reflect_horizon_color")),
			float(sky_material.get_shader_parameter(
				"sky_reflect_moon_visibility")),
			str(sky_material.get_shader_parameter(
				"sky_reflect_moon_position")),
			float(sky_material.get_shader_parameter(
				"sky_reflect_star_visibility")),
		])
	WorldWeather.clear_weather_events()
	GameState.day = 17
	GameState.day_changed.emit(GameState.day)
	spring.set_moon_phase_override(4)
	GameClock.progress = (24.0 - GameClock.DAY_START_HOUR) / 24.0
	GameClock.tick.emit(GameClock.progress, GameClock.current_hour())
	for _index in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var moon_image := get_viewport().get_texture().get_image()
	var moon_capture_path := "%s/sky_reflection_full_moon.png" % out_dir
	var moon_capture_error := moon_image.save_png(moon_capture_path)
	print("[water-check] 满月夜空水面倒影截图 -> %s (%s)" % [
		moon_capture_path,
		error_string(moon_capture_error),
	])
	if sky_material != null:
		print("[water-check] moon uniform visibility=%.2f pos=%s stars=%.2f moon_color=%s cloud=%.2f coverage=%.2f" % [
			float(sky_material.get_shader_parameter(
				"sky_reflect_moon_visibility")),
			str(sky_material.get_shader_parameter(
				"sky_reflect_moon_position")),
			float(sky_material.get_shader_parameter(
				"sky_reflect_star_visibility")),
			str(sky_material.get_shader_parameter(
				"sky_reflect_moon_color")),
			float(sky_material.get_shader_parameter(
				"sky_reflect_cloud_strength")),
			float(sky_material.get_shader_parameter(
				"sky_reflect_cloud_coverage")),
		])
	WorldWeather.trigger_weather_event("cloud", "medium", 4.0)
	WorldWeather.set_weather_event_remaining_hours("cloud", 1.5)
	for _index in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var moon_cloud_image := get_viewport().get_texture().get_image()
	var moon_cloud_capture_path := \
		"%s/sky_reflection_moon_behind_cloud.png" % out_dir
	var moon_cloud_capture_error := moon_cloud_image.save_png(
		moon_cloud_capture_path)
	print("[water-check] 满月被云层覆盖截图 -> %s (%s)" % [
		moon_cloud_capture_path,
		error_string(moon_cloud_capture_error),
	])
	WorldWeather.clear_weather_events()
	GameState.day = 15
	GameState.day_changed.emit(GameState.day)
	spring.set_moon_phase_override(-1)
	GameClock.progress = 0.25
	GameClock.tick.emit(GameClock.progress, GameClock.current_hour())
	for _index in range(12):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var clear_image := get_viewport().get_texture().get_image()
	var clear_capture_path := "%s/sky_reflection_clear_noon.png" % out_dir
	var clear_capture_error := clear_image.save_png(clear_capture_path)
	print("[water-check] 无云正午水面倒影截图 -> %s (%s)" % [
		clear_capture_path,
		error_string(clear_capture_error),
	])
	if capture_water_bed:
		var surface_was_visible := world.water_surface_overlay.visible
		var bed_material := world.water_overlay.material as ShaderMaterial
		var bed_debug_before := int(bed_material.get_shader_parameter(
			"debug_mode")) if bed_material != null else 0
		world.water_surface_overlay.visible = false
		if bed_material != null:
			bed_material.set_shader_parameter("debug_mode", 17)
		for _index in range(2):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var caustic_image := get_viewport().get_texture().get_image()
		var caustic_capture_path := "%s/water_bed_caustic.png" % out_dir
		var caustic_capture_error := caustic_image.save_png(
			caustic_capture_path)
		print("[water-check] 水下地面焦散调试截图 -> %s (%s)" % [
			caustic_capture_path,
			error_string(caustic_capture_error),
		])
		await get_tree().create_timer(0.6).timeout
		await RenderingServer.frame_post_draw
		var caustic_motion_image := get_viewport().get_texture().get_image()
		var caustic_motion_path := \
			"%s/water_bed_caustic_after.png" % out_dir
		var caustic_motion_error := caustic_motion_image.save_png(
			caustic_motion_path)
		print("[water-check] 水下地面焦散局部变化截图 -> %s (%s)" % [
			caustic_motion_path,
			error_string(caustic_motion_error),
		])
		if bed_material != null:
			bed_material.set_shader_parameter(
				"debug_mode",
				bed_debug_before)
		world.water_surface_overlay.visible = surface_was_visible
	if capture_winter:
		await RenderingServer.frame_post_draw
		var image := get_viewport().get_texture().get_image()
		var capture_path := "%s/winter_ice_surface.png" % out_dir
		var capture_error := image.save_png(capture_path)
		print("[water-check] 冬季冰面截图 -> %s (%s)" % [
			capture_path,
			error_string(capture_error),
		])
	_create_marker()
	var ready_path := "%s/os_hold_ready.json" % out_dir
	var ready_file := FileAccess.open(ready_path, FileAccess.WRITE)
	if ready_file != null:
		ready_file.store_string(JSON.stringify({
			"pid": OS.get_process_id(),
			"water_cells": world.water_cell_count,
			"water_bodies": world.water_body_count,
			"origin": [pond_origin.x, pond_origin.y],
		}, "\t"))
		ready_file.close()
	print("[water-check] OS_HOLD_READY %s" % ready_path)
	await get_tree().create_timer(hold_seconds).timeout


func _add_reflection_fixture() -> void:
	if world == null or gallery_origin.x < 0:
		return
	var source_cell := Vector2i(-1, -1)
	var selected_water := Vector2i(-1, -1)
	for water_value in world.water_cells.keys():
		var water_cell: Vector2i = water_value
		var north := water_cell + Vector2i.UP
		if water_cell.x < gallery_origin.x \
				or water_cell.x > gallery_origin.x + 7 \
				or water_cell.y < gallery_origin.y \
				or water_cell.y > gallery_origin.y + 7:
			continue
		if world.water_cells.has(north) \
				or not world.build_area.has_point(north):
			continue
		if source_cell.x < 0 or water_cell.y < selected_water.y:
			source_cell = north
			selected_water = water_cell
	if source_cell.x < 0:
		return
	var texture := load(
		"res://art/characters/trees/pine/color.png") as Texture2D
	if texture == null:
		return
	var marker := Sprite2D.new()
	marker.name = "WaterReflectionFixture"
	marker.texture = texture
	marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	marker.centered = false
	world.customers_root.add_child(marker)
	var boundary := Vector2(
		world.cell_center(selected_water).x,
		float(selected_water.y * World.CELL))
	marker.position = boundary - Vector2(
		texture.get_width() * 0.5,
		texture.get_height())


func _create_marker() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 200
	add_child(layer)
	var label := Label.new()
	label.position = Vector2(18.0, 16.0)
	label.text = \
		"BUILDABLE WATER  PASS\nCONNECTED SAMPLE · 15 STATES · ONE SURFACE MATERIAL · PID %d" % \
			OS.get_process_id()
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override(
		"font_color",
		Color(0.84, 0.96, 1.0))
	label.add_theme_color_override(
		"font_outline_color",
		Color(0.02, 0.04, 0.06, 0.96))
	label.add_theme_constant_override("outline_size", 5)
	layer.add_child(label)


func _check(label: String, ok: bool, detail: String) -> int:
	print("[water-check] %s：%s（%s）" % [
		label,
		"PASS" if ok else "FAIL",
		detail,
	])
	return 0 if ok else 1
