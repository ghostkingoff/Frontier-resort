class_name SpringWorldLighting
extends Node2D
## Main-world bridge for the new 2.5D lighting pipeline.
## Owns ambient light, sun shadows, local light selection and post grading.

const RIG_SCRIPT := preload("res://scripts/lighting_v2/lighting_rig_3d.gd")
const SURFACE_SHADER := preload("res://shaders/lighting_v2/spring_surface.gdshader")
const TILE_SHADER := preload("res://shaders/lighting_v2/spring_tile.gdshader")
const ATMOSPHERE_SHADER := preload(
	"res://shaders/lighting_v2/spring_atmosphere.gdshader")
const FOG_SHADER := preload(
	"res://shaders/lighting_v2/spring_fog.gdshader")
const RAIN_SHADER := preload(
	"res://shaders/lighting_v2/spring_rain.gdshader")
const RAIN_SKY_REFLECTION_SHADER := preload(
	"res://shaders/lighting_v2/rain_sky_reflection.gdshader")
const GOD_RAYS_SHADER := preload(
	"res://shaders/lighting_v2/god_rays.gdshader")
const SEASON_LIGHT_PROFILE_SCRIPT := preload(
	"res://scripts/lighting_v2/season_light_profile.gd")
const MOON_CYCLE_SCRIPT := preload(
	"res://scripts/lighting_v2/moon_cycle.gd")
const SKY_ENVIRONMENT_SCRIPT := preload(
	"res://scripts/lighting_v2/sky_environment.gd")
const LAMP_HEAD_GLOW_SHADER := preload(
	"res://shaders/lighting_v2/lamp_head_glow.gdshader")
const LAMP_GROUND_OVERLAY_SHADER := preload(
	"res://shaders/lighting_v2/lamp_ground_overlay.gdshader")
const WINDOW_EMISSION_SHADER := preload(
	"res://shaders/lighting_v2/spring_window_emission.gdshader")
const CONFIG_PATH := "res://data/lighting_v2/spring_clear.json"
const WEATHER_NOISE_TEXTURE := preload(
	"res://art/generated/lighting_v2/fog_density.png")
const PUDDLE_SHAPE_NOISE_TEXTURE := preload(
	"res://art/generated/water_channel_runtime/puddle_shape_noise.png")
const WATER_WAVE_NOISE_TEXTURE := preload(
	"res://art/generated/water_channel_runtime/water_wave_noise.png")
const WATER_CAUSTIC_TEXTURE := preload(
	"res://art/generated/water_channel_runtime/water_caustic_texture.png")
const WATER_FILL_MASK_TEXTURE := preload(
	"res://art/generated/water_channel_runtime/water_fill_mask_atlas.png")
const WATER_STATIC_ICE_TEXTURE := preload(
	"res://art/generated/water_channel_runtime/ice_surface_cracked.png")
const BUILDABLE_WATER_SURFACE_ALPHA := 1.0
const BUILDABLE_WATER_SURFACE_MAX_ALPHA := 0.8
const BUILDABLE_WATER_RIPPLE_WORLD_PX := 6.0
const BUILDABLE_WATER_RIPPLE_SCALE_PX := Vector2(900.0, 420.0)
const BUILDABLE_WATER_RIPPLE_SPEED := 0.85
const BUILDABLE_WATER_RIPPLE_VERTICAL_RATIO := 0.035
const SKY_REFLECT_WAVE_WORLD_PX := 12.0
const BUILDABLE_WATER_CAUSTIC_SCALE_PX := 220.0
const BUILDABLE_WATER_CAUSTIC_VERTICAL_SCALE := 0.7071067811865476
const BUILDABLE_WATER_CAUSTIC_OFFSET_PX := Vector2(0.0, 8.0)
const BUILDABLE_WATER_CAUSTIC_SPEED_A := Vector2(0.018, 0.011)
const BUILDABLE_WATER_CAUSTIC_SPEED_B := Vector2(0.013, 0.016)
const BUILDABLE_WATER_CAUSTIC_STRENGTH := 1.0
const BUILDABLE_WATER_CAUSTIC_OPACITY_MULTIPLIER := 0.5
const SNOW_COVER_TEXTURE := preload(
	"res://art/generated/lighting_v2/snow_coverage.png")
const WINDOW_TEXTURE_SIZE := 64
const SHADOW_REGION_CELLS := 20
const SHADOW_LIGHTS_PER_REGION := 3
const MAX_SHADOW_LIGHTS := 12
const MAX_LOCAL_LIGHTS := 32
const LAMP_VIEWPORT_CULL_MARGIN_CELLS := 4
const LAMP_CACHE_INVALIDATE_RADIUS_CELLS := 4
const LAMP_REALTIME_SHADOW_MIN := 3
const LAMP_REALTIME_SHADOW_MAX := 10
const LAMP_REALTIME_FADE_SECONDS := 0.28
const LAMP_SHADOW_CACHE_TEXTURE_SIZE := 256
const WORLD_LAMP_LIGHTMAP_STRENGTH := 0.50
const LAMP_CACHED_GROUND_ENERGY_SCALE := 1.0
const LAMP_CACHED_GREEN_MIX := 0.70
const WORLD_LAMP_LIGHTMAP_SCALE := 0.5
const ACTOR_LIGHT_SHADER := preload(
	"res://shaders/lighting_v2/actor_world_light.gdshader")
const ACTOR_NORMAL_ASSET_PATHS := {
	"res://art/characters/customers/guestman1/walk.png": {
		"normal": "res://art/characters/customers/guestman1/walk_n.png",
		"occlusion":
			"res://art/characters/customers/guestman1/walk_o.png",
		"specular":
			"res://art/characters/customers/guestman1/walk_s.png",
	},
	"res://art/characters/customers/guestman1/idle.png": {
		"normal": "res://art/characters/customers/guestman1/idle_n.png",
		"occlusion":
			"res://art/characters/customers/guestman1/idle_o.png",
		"specular":
			"res://art/characters/customers/guestman1/idle_s.png",
	},
	"res://art/characters/player/star2a/walk.png": {
		"normal": "res://art/characters/player/star2a/walk_n.png",
		"occlusion": "res://art/characters/player/star2a/walk_o.png",
		"specular": "res://art/characters/player/star2a/walk_s.png",
	},
	"res://art/characters/player/star2a/idle.png": {
		"normal": "res://art/characters/player/star2a/idle_n.png",
		"occlusion": "res://art/characters/player/star2a/idle_o.png",
		"specular": "res://art/characters/player/star2a/idle_s.png",
	},
}
const ACTOR_NORMAL_STRENGTH := 0.65
const ACTOR_NORMAL_XY_STRENGTH := 0.9
const ACTOR_OCCLUSION_STRENGTH := 0.72
const ACTOR_SPECULAR_STRENGTH := 0.42
const ACTOR_WORLD_LAMP_GAIN := 8.0
const ACTOR_WORLD_LAMP_COLOR_MIX := 0.18
const ACTOR_WORLD_LAMP_GRADIENT_STEP_TEXELS := 2.0
const LAMP_SPATIAL_CELL_PX := 256.0
const LAMP_SPATIAL_QUERY_RADIUS_PX := 180.0
const ACTOR_SUN_PROXY_MIN_BUDGET := 24
const ACTOR_SUN_PROXY_MAX_BUDGET := 160
const ACTOR_SUN_PROXY_NOMINAL_BUDGET := 80
const ACTOR_LAMP_SHADOW_MAX_LIGHTS := 4
const ACTOR_SHADOW_SLOT_CAPACITY := ACTOR_LAMP_SHADOW_MAX_LIGHTS * 2
const ACTOR_SHADOW_TEXTURE_SIZE := 64
const ACTOR_SHADOW_FADE_OUT_SECONDS := 0.5
const ACTOR_SHADOW_FADE_IN_SECONDS := 0.5
const ACTOR_SHADOW_ALPHA_EPSILON := 0.002
const ACTOR_SHADOW_DAY_DEPTH_SCALE := 0.50
const ACTOR_SHADOW_NIGHT_DEPTH_SCALE := 1.45
const ACTOR_SHADOW_DAY_ALPHA_CAP := 0.30
const ACTOR_SHADOW_NIGHT_ALPHA_CAP := 1.0
const ACTOR_SHADOW_AMBIENT_NIGHT_THRESHOLD := 0.02
const ACTOR_SHADOW_AMBIENT_DAY_THRESHOLD := 0.34
const ACTOR_SHADOW_BOUNCE_AMBIENT_WEIGHT := 0.15
const MORNING_BRIGHTEN_DURATION_HOURS := 10.0 / 60.0
const SURFACE_PARAMETER_UPDATE_HZ := 30.0
const SURFACE_PARAMETER_MIN_HZ := 8.0
const SURFACE_PARAMETER_FULL_ZOOM := 1.0
const SURFACE_PARAMETER_LOWEST_ZOOM := 0.7
const SHADOW_REFRESH_MAX_HZ := 60.0
const SHADOW_REFRESH_MIN_HZ := 8.0
const SURFACE_MATERIAL_UPDATE_BUDGET := 160
const RAIN_VIEWPORT_IDLE_HZ := 30.0
const RAIN_VIEWPORT_ACTIVE_HZ := 60.0
const PLAYER_SHADOW_PROXY_PATH := \
	"res://art/characters/player/star2a/shadow_proxy.glb"
const PLAYER_SHADOW_HEIGHT_PX := 44.0
const BUILDING_NORMAL_STRENGTH := 1.15
const WINDOW_HEAD_OPACITY := 0.15
const WINDOW_HEAD_BRIGHTNESS := 0.4
const LAMP_HEAD_OPACITY := 0.12
const LAMP_HEAD_BRIGHTNESS := 0.18
const WINDOW_GROUND_FOOT_FADE_PX := 10.0
const WALL_LAMP_FOOT_FADE_PX := 8.0
const LAMP_PROXY_LAYER_START := 1
const LIGHT_LAYER_ALL_MASK := (1 << 20) - 1

var world: Node2D
var camera: Camera2D
var config: Dictionary = {}
var rig: LightingRig3D
var ground_materials: Array[ShaderMaterial] = []
var surface_materials: Array[ShaderMaterial] = []
var surface_meta: Dictionary = {}
var building_materials: Dictionary = {}
var interior_materials: Dictionary = {}
var portal_entries: Dictionary = {}
var lamp_glows: Dictionary = {}
var lamp_ground_overlays: Dictionary = {}
var lamp_shadow_cache: Dictionary = {}
var _lamp_overlay_root: Node2D
var world_lamp_lightmap_viewport: SubViewport
var world_lamp_lightmap_root: Node2D
var world_lamp_lightmap_sprites: Dictionary = {}
var _world_lamp_lightmap_dirty := true
var _world_lamp_lightmap_color := Color("#8dbb4d")
var _world_lamp_lightmap_energy := 0.0
var _lamp_spatial_candidates: Dictionary = {}
var actor_world_light_material: ShaderMaterial
var actor_world_light_materials: Array[ShaderMaterial] = []
var actor_world_light_normal_materials: Dictionary = {}
var actor_world_light_actor_entries: Dictionary = {}
var _lamp_cache_queue: Array[Building] = []
var _lamp_cache_baking := false
var _lamp_realtime_alpha: Dictionary = {}
var _lamp_selected_realtime: Dictionary = {}
var _lamp_selection_cooldown := 0.0
var _actor_shadow_depth_scale := 1.0
var _actor_shadow_alpha_cap := ACTOR_SHADOW_NIGHT_ALPHA_CAP
var post_material: ShaderMaterial
var god_ray_layer: CanvasLayer
var god_ray_rect: ColorRect
var god_ray_material: ShaderMaterial
var fog_layer: CanvasLayer
var fog_rect: ColorRect
var fog_material: ShaderMaterial
var rain_layer: CanvasLayer
var rain_rect: ColorRect
var rain_material: ShaderMaterial
var rain_particles: CPUParticles2D
var rain_reflection_viewport: SubViewport
var rain_reflection_sky_rect: ColorRect
var rain_reflection_sky_material: ShaderMaterial
var rain_reflection_proxy_root: Node2D
var rain_reflection_entries: Dictionary = {}
var rain_reflection_owner_proxies: Dictionary = {}
var _rain_reflection_refresh_elapsed := 0.0
var _rain_viewport_refresh_elapsed := 0.0
var _rain_camera_origin := Vector2.ZERO
var _rain_camera_zoom := Vector2.ONE
var _rain_camera_valid := false
var snow_layer: CanvasLayer
var snow_particles: GPUParticles2D
var snow_process_material: ParticleProcessMaterial
var snow_canvas_material: CanvasItemMaterial
var snowflake_atlas: ImageTexture
var player_material: ShaderMaterial
var _player_surface_mode := ""
var _player_atlas_frame_uv := Vector4(-1.0, -1.0, 0.0, 0.0)
var player_normal_disabled := false
var player_specular_disabled := false
var player_occlusion_disabled := false
var player_smooth_normal_enabled := false
var player_shared_atlas_uv := true
var region_debug_root: Node2D
var use_sun_screen_override := false
var sun_screen_override := Vector3.ZERO

var neutral_normal: ImageTexture
var neutral_specular: ImageTexture
var neutral_occlusion: ImageTexture
var flat_black: ImageTexture
var radial_texture: ImageTexture
var window_texture: ImageTexture
var actor_shadow_texture: ImageTexture
var analytic_actor_lamp_shadows: Dictionary = {}
var season_light_profile
var moon_cycle
var sky_environment
var _current_sky_state: Dictionary = {}
var _moon_visibility := 0.0
var _moon_dawn_fade_remaining_hours := 0.0
var _moon_dawn_fade_rate := 0.0
var _last_adjusted_light_state: Dictionary = {}
var _morning_fade_from_state: Dictionary = {}
var _morning_brighten_remaining_hours := 0.0
var _moon_weather_blocker := ""
var _moon_last_phase_id := ""
var _moon_sample_day := -1
var _moon_sample_hour := -INF
var moon_phase_override_index := -1
var lighting_tuning: Dictionary = {}
var last_shadow_key := ""
var last_player_foot := Vector2(-INF, -INF)
var debug_mode := 0
var zone_shadow_history: Dictionary = {}
var global_shadow_history: Array[Building] = []
var street_lamp_occlusion_layers: Dictionary = {}
var _street_lamps: Array[Building] = []
var building_batch_active := false
var _fog_time := 0.0
var _rain_time := 0.0
var _water_time := 0.0
var _rain_visual_strength := 0.0
var _rain_wetness := 0.0
var _rain_puddle_strength := 0.0
var _rain_puddle_was_raining := false
var _rain_puddle_linger_remaining_hours := 0.0
var _reflection_effects_were_active := false
var _rain_size_id := ""
var _puddle_size_id := ""
var _rain_size_profile: Dictionary = {}
var _puddle_size_profile: Dictionary = {}
var _rain_particle_amount := -1
var _rain_effects_were_active := false
var _rain_puddle_layout_day := -1
var _rain_puddle_layout_offset := Vector2.ZERO
var _snow_visual_strength := 0.0
var _snow_cover_amount := 0.0
var _snow_slush_amount := 0.0
var _winter_snow_residual := false
var _snow_season_id := "spring"
var _snow_size_id := ""
var _snow_fall_profile: Dictionary = {}
var _snow_ground_profile: Dictionary = {}
var _snow_particle_amount_max_scale := 1.0
var _snow_cover_layout_day := -1
var _snow_cover_layout_offset := Vector2.ZERO
var _weather_size_profiles: Dictionary = {}
var _cloud_shadow_strength := 0.0
var _cloud_shadow_coverage := 0.0
var _cloud_shadow_direct_strength := 0.0
var _cloud_shadow_ambient_strength := 0.0
var _cloud_shadow_tier := ""
var _cloud_shadow_time := 0.0
var _cloud_shadow_layout_day := -1
var _cloud_shadow_layout_offset := Vector2.ZERO
var _cloud_shadow_drift_direction := Vector2.RIGHT
var _cloud_shadow_drift_offset_px := Vector2.ZERO
var _god_ray_visibility := 0.0
var _god_ray_effective_energy := 0.0
var cloud_shadow_tuning: Dictionary = {}
var _grass_noise_shadow_day := -1
var _grass_noise_shadow_time := 0.0
var _grass_noise_shadow_offset := Vector2.ZERO
var _grass_noise_shadow_rotation := 0.0
var _grass_noise_shadow_scale_px := 1800.0
var _grass_noise_shadow_drift := Vector2(1.2, 0.4)
var _profile_lighting := false
var _lighting_profile_frames := 0
var _lighting_profile_totals: Dictionary = {}
var _shader_parameter_cache: Dictionary = {}
var _local_light_array_cache: Dictionary = {}
var _surface_parameter_elapsed := 999.0
var _shadow_refresh_elapsed := 0.0
var _force_surface_material_update := false
var _profile_ground_material_updates := 0
var _profile_surface_material_updates := 0
var _profile_ground_material_total := 0
var _profile_surface_material_total := 0
var _surface_material_update_cursor := 0


func _ready() -> void:
	name = "SpringWorldLighting"
	process_priority = 50
	_profile_lighting = OS.get_cmdline_user_args().has(
		"--profile-lighting")
	get_viewport().use_hdr_2d = true
	world = get_tree().get_first_node_in_group("world")
	if world == null:
		push_error("[SpringWorldLighting] World not found")
		return
	config = _read_json(CONFIG_PATH)
	season_light_profile = SEASON_LIGHT_PROFILE_SCRIPT.new()
	moon_cycle = MOON_CYCLE_SCRIPT.new()
	sky_environment = SKY_ENVIRONMENT_SCRIPT.new()
	_reset_lighting_tuning()
	_reset_cloud_shadow_tuning()
	_make_neutral_textures()
	_create_world_lamp_lightmap()
	_create_actor_world_light_material()
	camera = get_viewport().get_camera_2d()
	if camera == null:
		camera = get_parent().get_node_or_null("Camera") as Camera2D
	_create_shadow_rig()
	_setup_ground_materials()
	_create_fog_layer()
	_create_rain_layer()
	_create_snow_layer()
	_create_atmosphere()
	_create_god_ray_layer()
	_create_lamp_overlay_root()
	_create_region_debug_grid()
	_setup_pines()
	_setup_player_material()
	for building in world.buildings:
		_setup_building(building)
	_configure_rain_reflection_layers()
	world.building_placed.connect(_on_building_placed)
	world.building_removed.connect(_on_building_removed)
	if world.has_signal("building_proxy_geometry_changed"):
		world.building_proxy_geometry_changed.connect(
			_on_building_proxy_geometry_changed)
	world.buildings_batch_started.connect(_on_buildings_batch_started)
	world.buildings_batch_finished.connect(_on_buildings_batch_finished)
	if not GameClock.time_skipped.is_connected(_on_game_time_skipped):
		GameClock.time_skipped.connect(_on_game_time_skipped)
	_refresh_street_lamps()
	_rebuild_proxies()
	set_process(true)


func _process(delta: float) -> void:
	if world == null or rig == null:
		return
	var profile_timings: Dictionary = {}
	var profile_mark := _profile_now()
	var hour := GameClock.hour_of_day()
	_update_rain_visual_strength(delta)
	profile_mark = _profile_record(
		profile_timings,
		"rain_strength",
		profile_mark)
	_refresh_rain_puddle_layout()
	profile_mark = _profile_record(
		profile_timings,
		"puddle_layout",
		profile_mark)
	_refresh_grass_noise_shadow_seed()
	profile_mark = _profile_record(
		profile_timings,
		"grass_shadow_seed",
		profile_mark)
	var base_state := _snow_adjusted_light_state(
		_rain_adjusted_light_state(_sample_light_state(hour)))
	var state := _moon_adjusted_light_state(
		base_state,
		hour,
		delta)
	state = _morning_brighten_adjusted_state(state, delta)
	_last_adjusted_light_state = state.duplicate(true)
	var sun_screen: Vector3 = state.get(
		"direct_screen_direction",
		_sun_to_screen_direction(hour))
	var sun_3d := Vector3(
		sun_screen.x,
		sun_screen.z,
		sun_screen.y).normalized()
	_update_cloud_shadow(delta)
	profile_mark = _profile_record(
		profile_timings,
		"cloud_shadow",
		profile_mark)
	_update_current_sky_state(state, hour)
	rig.set_sun_shadow_softness(lerpf(
		float(state.get("direct_shadow_softness", 0.5)),
		1.0,
		_rain_visual_strength * 0.35))
	var lamp_state := _update_lamp_state(
		hour,
		float(state["sun_energy"]),
		delta,
		state)
	profile_mark = _profile_record(
		profile_timings,
		"lamp_state",
		profile_mark)
	_process_lamp_shadow_cache_queue()
	profile_mark = _profile_record(
		profile_timings,
		"lamp_cache_queue",
		profile_mark)
	_update_world_lamp_lightmap()
	profile_mark = _profile_record(
		profile_timings,
		"world_lightmap",
		profile_mark)
	var player_foot := _player_foot_position()
	var player_shadow_foot := Vector2(
		roundf(player_foot.x),
		roundf(player_foot.y))

	camera = get_viewport().get_camera_2d()
	if camera != null:
		rig.set_camera(camera)
	rig.set_sun(sun_3d)
	var shadow_lights: Array = []
	for shadow_index in range(int(lamp_state.get("shadow_count", 0))):
		var light: Dictionary = lamp_state["lights"][shadow_index]
		shadow_lights.append({
			"position": light["position"],
			"height": float(light["shadow_height"]),
			"range": float(light["shadow_range"]),
			"active": true,
			"cull_mask": int(light.get(
				"lamp_proxy_cull_mask",
				LIGHT_LAYER_ALL_MASK)),
		})
	rig.set_lamps(shadow_lights)
	profile_mark = _profile_record(
		profile_timings,
		"rig_uniforms",
		profile_mark)
	var actor_signature := _sync_actor_proxies()
	_sync_actor_2d_lamp_shadows(delta)
	profile_mark = _profile_record(
		profile_timings,
		"actor_shadows",
		profile_mark)
	if player_shadow_foot != last_player_foot:
		rig.set_player_foot(player_shadow_foot)
		last_player_foot = player_shadow_foot
	var player: Node2D = world.player_avatar as Node2D
	rig.set_player_visible(
		player != null
		and is_instance_valid(player)
		and player.is_visible_in_tree()
		and not bool(player.inside_reception))
	if player != null:
		rig.set_player_facing(int(player.get("_facing")))

	var shadow_key := _shadow_state_key(
		sun_screen,
		lamp_state,
		player_shadow_foot) + "|" + actor_signature
	_shadow_refresh_elapsed += maxf(delta, 0.0)
	if shadow_key != last_shadow_key:
		var shadow_hz := _shadow_refresh_hz_for_zoom()
		if last_shadow_key == "" \
				or _shadow_refresh_elapsed >= 1.0 / maxf(shadow_hz, 1.0):
			rig.refresh_shadow_maps(
				camera == null or camera.zoom.y >= SURFACE_PARAMETER_FULL_ZOOM)
			last_shadow_key = shadow_key
			_shadow_refresh_elapsed = 0.0
	profile_mark = _profile_record(
		profile_timings,
		"refresh_shadows",
		profile_mark)

	_sync_player_surface()
	profile_mark = _profile_record(
		profile_timings,
		"player_surface_sync",
		profile_mark)
	_update_surface_parameters(state, sun_screen, lamp_state, delta, hour)
	profile_mark = _profile_record(
		profile_timings,
		"surface_parameters",
		profile_mark)
	_update_window_effects(state, sun_screen, hour)
	profile_mark = _profile_record(
		profile_timings,
		"window_effects",
		profile_mark)
	_update_fog(hour, delta, state, sun_screen)
	profile_mark = _profile_record(
		profile_timings,
		"fog",
		profile_mark)
	_update_rain(hour, delta, state, sun_screen, lamp_state)
	profile_mark = _profile_record(
		profile_timings,
		"rain",
		profile_mark)
	_update_snow(state, delta)
	profile_mark = _profile_record(
		profile_timings,
		"snow",
		profile_mark)
	_update_god_rays(state, sun_screen, delta)
	profile_mark = _profile_record(
		profile_timings,
		"god_rays",
		profile_mark)
	_flush_lighting_profile(profile_timings)


func _profile_now() -> int:
	return Time.get_ticks_usec() if _profile_lighting else 0


func _profile_record(
		timings: Dictionary,
		label: String,
		start_usec: int) -> int:
	if not _profile_lighting or start_usec <= 0:
		return 0
	timings[label] = float(timings.get(label, 0.0)) \
		+ float(Time.get_ticks_usec() - start_usec)
	return Time.get_ticks_usec()


func _flush_lighting_profile(timings: Dictionary) -> void:
	if not _profile_lighting:
		return
	_lighting_profile_frames += 1
	for key in timings.keys():
		_lighting_profile_totals[key] = float(
			_lighting_profile_totals.get(key, 0.0)) \
			+ float(timings[key])
	if _lighting_profile_frames < 120:
		return
	var parts: Array[String] = []
	for key in _lighting_profile_totals.keys():
		parts.append("%s=%.2fms" % [
			key,
			float(_lighting_profile_totals[key])
				/ float(_lighting_profile_frames) / 1000.0,
		])
	parts.append("materials=ground:%d/%d,surface:%d/%d" % [
		_profile_ground_material_updates,
		_profile_ground_material_total,
		_profile_surface_material_updates,
		_profile_surface_material_total,
	])
	print("[lighting-profile] %s" % ", ".join(parts))
	_lighting_profile_frames = 0
	_lighting_profile_totals.clear()
	_profile_ground_material_updates = 0
	_profile_surface_material_updates = 0
	_profile_ground_material_total = 0
	_profile_surface_material_total = 0


func _set_cached_shader_parameter(
		material: ShaderMaterial,
		parameter: String,
		value: Variant) -> void:
	if material == null:
		return
	var cache: Dictionary = _shader_parameter_cache.get(material, {})
	if cache.has(parameter) and cache[parameter] == value:
		return
	material.set_shader_parameter(parameter, value)
	cache[parameter] = value
	_shader_parameter_cache[material] = cache


func _clear_shader_parameter_cache(material: ShaderMaterial) -> void:
	_shader_parameter_cache.erase(material)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and event.keycode == KEY_F1:
		set_debug_mode((debug_mode + 1) % 17)
		get_viewport().set_input_as_handled()


func set_debug_mode(value: int) -> void:
	debug_mode = clampi(value, 0, 16)
	_apply_debug_mode()


func set_sun_screen_override(value: Vector3) -> void:
	use_sun_screen_override = value.length_squared() > 0.000001
	sun_screen_override = value.normalized() \
		if use_sun_screen_override else Vector3.ZERO
	last_shadow_key = ""


func clear_sun_screen_override() -> void:
	use_sun_screen_override = false
	sun_screen_override = Vector3.ZERO
	last_shadow_key = ""


func _apply_debug_mode() -> void:
	for material in ground_materials:
		material.set_shader_parameter("debug_mode", debug_mode)
	for material in surface_materials:
		material.set_shader_parameter("debug_mode", debug_mode)
	if region_debug_root != null:
		region_debug_root.visible = debug_mode == 11


func _create_region_debug_grid() -> void:
	region_debug_root = Node2D.new()
	region_debug_root.name = "RegionDebugGrid"
	region_debug_root.z_index = 4000
	region_debug_root.visible = false
	add_child(region_debug_root)
	var world_size: Vector2 = world.world_size()
	for x in range(0, int(world_size.x) + 1, SHADOW_REGION_CELLS * 32):
		var line := Line2D.new()
		line.width = 2.0
		line.default_color = Color(0.22, 1.0, 0.42, 0.62)
		line.points = PackedVector2Array([
			Vector2(float(x), 0.0),
			Vector2(float(x), world_size.y),
		])
		region_debug_root.add_child(line)
	for y in range(0, int(world_size.y) + 1, SHADOW_REGION_CELLS * 32):
		var line := Line2D.new()
		line.width = 2.0
		line.default_color = Color(0.22, 1.0, 0.42, 0.62)
		line.points = PackedVector2Array([
			Vector2(0.0, float(y)),
			Vector2(world_size.x, float(y)),
		])
		region_debug_root.add_child(line)


func _create_shadow_rig() -> void:
	rig = RIG_SCRIPT.new()
	rig.name = "LightingRig3D"
	add_child(rig)
	var viewport_size := Vector2i(get_viewport().get_visible_rect().size)
	var scene_size: Vector2 = world.world_size()
	rig.setup(
		viewport_size,
		scene_size * 0.5,
		scene_size + Vector2(4096.0, 4096.0))
	if camera != null:
		rig.set_camera(camera)


func _setup_ground_materials() -> void:
	var grass_field := world.get("grass_field") as GrassField
	var lawn_field = world.get("lawn_field")
	var wasteland_field = world.get("wasteland_field")
	var grass_trimmed := _make_tile_material(
		"res://art/characters/ground/grass_trimmed/normal.png",
		"res://art/characters/ground/grass_trimmed/specular.png",
		"res://art/characters/ground/grass_trimmed/occlusion.png",
		1.10,
		0.28,
		0.84)
	var stone := _make_tile_material(
		"res://art/characters/ground/tiles/stone_normal.png",
		"res://art/characters/ground/tiles/stone_specular.png",
		"res://art/characters/ground/tiles/stone_occlusion.png",
		0.92,
		0.42,
		0.78)
	var fallback := _make_tile_material_from_textures(
		neutral_normal,
		neutral_specular,
		neutral_occlusion,
		0.4,
		0.1,
		0.4)
	var water_bed := _make_tile_material(
		"res://art/characters/ground/grass_trimmed/normal.png",
		"res://art/characters/ground/grass_trimmed/specular.png",
		"res://art/characters/ground/grass_trimmed/occlusion.png",
		1.10,
		0.28,
		0.84)
	var water_surface := _make_tile_material_from_textures(
		neutral_normal,
		neutral_specular,
		neutral_occlusion,
		0.08,
		0.72,
		0.0)
	water_bed.set_meta("buildable_water_bed_caustic", true)
	_set_buildable_water_parameters(water_bed)
	water_surface.set_meta("buildable_water_overlay", true)
	water_surface.set_meta("buildable_water_surface_only", true)
	_set_buildable_water_parameters(water_surface)
	surface_meta[grass_trimmed] = {"snow_layer_kind": "ground"}
	surface_meta[fallback] = {"snow_layer_kind": "ground"}
	surface_meta[stone] = {
		"snow_layer_kind": "stone",
		"snow_surface_top_gate_strength": 1.0,
		"snow_surface_local_uv_mix": 1.0,
		"snow_surface_uv_size_px": 512.0,
	}
	surface_meta[water_bed] = {"snow_layer_kind": "none"}
	surface_meta[water_surface] = {"snow_layer_kind": "none"}
	var grass_shadow_strength := float(config.get(
		"grass_noise_shadow",
		{}).get("strength", 0.20))
	grass_trimmed.set_shader_parameter(
		"grass_noise_shadow_strength",
		grass_shadow_strength)
	stone.set_shader_parameter("grass_noise_shadow_strength", 0.0)
	fallback.set_shader_parameter("grass_noise_shadow_strength", 0.0)
	world.ground_lawn.material = grass_trimmed
	world.ground_path.material = stone
	world.ground_misc.material = fallback
	world.water_overlay.material = water_bed
	world.water_surface_overlay.material = water_surface
	_register_grass_field_materials(grass_field)
	if lawn_field != null:
		var lawn_material: ShaderMaterial = lawn_field.get_field_material()
		if lawn_material != null:
			lawn_material.set_shader_parameter(
				"sun_shadow_texture",
				rig.get_sun_texture())
			lawn_material.set_shader_parameter(
				"detail_sun_shadow_texture",
				rig.get_detail_sun_texture())
			lawn_material.set_shader_parameter(
				"player_sun_shadow_texture",
				rig.get_player_sun_texture())
			lawn_material.set_shader_parameter(
				"grass_noise_shadow_strength",
				grass_shadow_strength)
			surface_meta[lawn_material] = {
				"snow_layer_kind": "ground"}
			ground_materials.append(lawn_material)
	if wasteland_field != null:
		var wasteland_material: ShaderMaterial = \
			wasteland_field.get_field_material()
		if wasteland_material != null:
			wasteland_material.set_shader_parameter(
				"sun_shadow_texture",
				rig.get_sun_texture())
			wasteland_material.set_shader_parameter(
				"detail_sun_shadow_texture",
				rig.get_detail_sun_texture())
			wasteland_material.set_shader_parameter(
				"player_sun_shadow_texture",
				rig.get_player_sun_texture())
			surface_meta[wasteland_material] = {
				"snow_layer_kind": "ground"}
			ground_materials.append(wasteland_material)


func register_dynamic_grass_materials() -> void:
	if world == null:
		return
	_register_grass_field_materials(
		world.get("grass_field") as GrassField)


func _register_grass_field_materials(
		grass_field: GrassField) -> void:
	if grass_field == null:
		return
	var grass_base := grass_field.get_base_material()
	var grass_blades := grass_field.get_blade_material()
	for material in [grass_base, grass_blades]:
		if material == null:
			continue
		material.set_shader_parameter(
			"sun_shadow_texture",
			rig.get_sun_texture())
		material.set_shader_parameter(
			"detail_sun_shadow_texture",
			rig.get_detail_sun_texture())
		material.set_shader_parameter(
			"player_sun_shadow_texture",
			rig.get_player_sun_texture())
		surface_meta[material] = {
			"snow_layer_kind": "ground",
			"use_world_lamp_lightmap": true,
		}
	if grass_base != null and not ground_materials.has(grass_base):
		ground_materials.append(grass_base)
	if grass_blades != null and not surface_materials.has(grass_blades):
		surface_materials.append(grass_blades)


func _make_tile_material(
		normal_path: String,
		specular_path: String,
		occlusion_path: String,
		normal_amount: float,
		specular_amount: float,
		occlusion_amount: float) -> ShaderMaterial:
	return _make_tile_material_from_textures(
		load(normal_path),
		load(specular_path),
		load(occlusion_path),
		normal_amount,
		specular_amount,
		occlusion_amount)


func _make_tile_material_from_textures(
		normal_texture: Texture2D,
		specular_texture: Texture2D,
		occlusion_texture: Texture2D,
		normal_amount: float,
		specular_amount: float,
		occlusion_amount: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = TILE_SHADER
	material.set_shader_parameter("normal_texture", normal_texture)
	material.set_shader_parameter("specular_texture", specular_texture)
	material.set_shader_parameter("occlusion_texture", occlusion_texture)
	material.set_shader_parameter(
		"sun_shadow_texture", rig.get_sun_texture())
	material.set_shader_parameter(
		"detail_sun_shadow_texture", rig.get_detail_sun_texture())
	material.set_shader_parameter(
		"player_sun_shadow_texture", rig.get_player_sun_texture())
	material.set_shader_parameter(
		"lamp_shadow_texture_0", rig.get_lamp_texture(0))
	material.set_shader_parameter(
		"lamp_shadow_texture_1", rig.get_lamp_texture(1))
	material.set_shader_parameter(
		"lamp_shadow_texture_2", rig.get_lamp_texture(2))
	material.set_shader_parameter(
		"lamp_shadow_texture_3", rig.get_lamp_texture(3))
	material.set_shader_parameter("normal_strength", normal_amount)
	material.set_shader_parameter("specular_strength", specular_amount)
	material.set_shader_parameter("occlusion_strength", occlusion_amount)
	_set_buildable_water_parameters(material)
	ground_materials.append(material)
	return material


func _create_atmosphere() -> void:
	var layer := CanvasLayer.new()
	layer.name = "SpringAtmosphere"
	layer.layer = 5
	add_child(layer)
	var rect := ColorRect.new()
	rect.name = "SpringGrade"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_material = ShaderMaterial.new()
	post_material.shader = ATMOSPHERE_SHADER
	rect.material = post_material
	layer.add_child(rect)


func _create_god_ray_layer() -> void:
	god_ray_layer = CanvasLayer.new()
	god_ray_layer.name = "SpringGodRays"
	# Weather particles and atmospheric grading render below this layer.
	# The HUD and the development console stay above it.
	god_ray_layer.layer = 9
	god_ray_layer.visible = false
	add_child(god_ray_layer)
	god_ray_rect = ColorRect.new()
	god_ray_rect.name = "CloudGapRays"
	god_ray_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	god_ray_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	god_ray_material = ShaderMaterial.new()
	god_ray_material.shader = GOD_RAYS_SHADER
	god_ray_material.set_shader_parameter(
		"noise_texture",
		WEATHER_NOISE_TEXTURE)
	god_ray_rect.material = god_ray_material
	god_ray_layer.add_child(god_ray_rect)


func _create_lamp_overlay_root() -> void:
	var parent: Node = world
	_lamp_overlay_root = Node2D.new()
	_lamp_overlay_root.name = "LampGroundOverlays"
	_lamp_overlay_root.set_meta("exclude_rain_reflection", true)
	if parent != null:
		parent.add_child(_lamp_overlay_root)
	_lamp_overlay_root.z_index = 20


func _create_world_lamp_lightmap() -> void:
	if world == null:
		return
	var map_size := Vector2i(
		maxi(roundi(world.world_size().x * WORLD_LAMP_LIGHTMAP_SCALE), 1),
		maxi(roundi(world.world_size().y * WORLD_LAMP_LIGHTMAP_SCALE), 1))
	world_lamp_lightmap_viewport = SubViewport.new()
	world_lamp_lightmap_viewport.name = "WorldLampLightmap"
	world_lamp_lightmap_viewport.size = map_size
	world_lamp_lightmap_viewport.disable_3d = true
	world_lamp_lightmap_viewport.transparent_bg = true
	world_lamp_lightmap_viewport.gui_disable_input = true
	world_lamp_lightmap_viewport.render_target_clear_mode = \
		SubViewport.CLEAR_MODE_ALWAYS
	world_lamp_lightmap_viewport.render_target_update_mode = \
		SubViewport.UPDATE_DISABLED
	add_child(world_lamp_lightmap_viewport)
	world_lamp_lightmap_viewport.use_hdr_2d = true

	world_lamp_lightmap_root = Node2D.new()
	world_lamp_lightmap_root.name = "LampLightmapRoot"
	world_lamp_lightmap_root.scale = Vector2.ONE * WORLD_LAMP_LIGHTMAP_SCALE
	world_lamp_lightmap_viewport.add_child(world_lamp_lightmap_root)


func _create_actor_world_light_material() -> void:
	actor_world_light_materials.clear()
	actor_world_light_normal_materials.clear()
	actor_world_light_material = _make_actor_world_light_material(
		null, null, null)
	actor_world_light_materials.append(actor_world_light_material)
	for base_path_value in ACTOR_NORMAL_ASSET_PATHS.keys():
		var base_path := str(base_path_value)
		var spec: Dictionary = ACTOR_NORMAL_ASSET_PATHS[base_path]
		var normal_path := str(spec.get("normal", ""))
		var occlusion_path := str(spec.get("occlusion", ""))
		var specular_path := str(spec.get("specular", ""))
		var base_texture := load(base_path) as Texture2D
		var normal_texture := load(normal_path) as Texture2D
		if base_texture == null or normal_texture == null \
				or base_texture.get_size() != normal_texture.get_size():
			continue
		var occlusion_texture := load(
			occlusion_path) as Texture2D
		if occlusion_texture == null \
				or occlusion_texture.get_size() != base_texture.get_size():
			occlusion_texture = neutral_occlusion
		var specular_texture := load(
			specular_path) as Texture2D
		if specular_texture == null \
				or specular_texture.get_size() != base_texture.get_size():
			specular_texture = null
		var material := _make_actor_world_light_material(
			normal_texture, occlusion_texture, specular_texture)
		actor_world_light_normal_materials[base_path] = material
		actor_world_light_materials.append(material)


func _make_actor_world_light_material(
		normal_texture: Texture2D,
		occlusion_texture: Texture2D,
		specular_texture: Texture2D) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = ACTOR_LIGHT_SHADER
	material.set_shader_parameter(
		"normal_texture",
		normal_texture if normal_texture != null else neutral_normal)
	material.set_shader_parameter(
		"occlusion_texture",
		occlusion_texture if occlusion_texture != null \
			else neutral_occlusion)
	material.set_shader_parameter(
		"specular_texture",
		specular_texture if specular_texture != null \
			else neutral_specular)
	material.set_shader_parameter(
		"use_normal_map",
		normal_texture != null)
	material.set_shader_parameter(
		"normal_strength", ACTOR_NORMAL_STRENGTH)
	material.set_shader_parameter(
		"normal_xy_strength", ACTOR_NORMAL_XY_STRENGTH)
	material.set_shader_parameter(
		"occlusion_strength", ACTOR_OCCLUSION_STRENGTH)
	material.set_shader_parameter(
		"specular_strength",
		ACTOR_SPECULAR_STRENGTH
			if normal_texture != null and specular_texture != null
			else 0.0)
	material.set_shader_parameter(
		"world_lamp_gain", ACTOR_WORLD_LAMP_GAIN)
	material.set_shader_parameter(
		"world_lamp_color_mix", ACTOR_WORLD_LAMP_COLOR_MIX)
	material.set_shader_parameter(
		"world_lamp_gradient_step_texels",
		ACTOR_WORLD_LAMP_GRADIENT_STEP_TEXELS)
	_apply_world_lamp_lightmap_parameters(material)
	return material


func _actor_world_light_material_for_sprite(
		sprite: Sprite2D) -> ShaderMaterial:
	if sprite == null or sprite.texture == null:
		return actor_world_light_material
	var texture_path := sprite.texture.resource_path
	return actor_world_light_normal_materials.get(
		texture_path,
		actor_world_light_material) as ShaderMaterial


func _is_actor_world_light_material(material: Material) -> bool:
	if not (material is ShaderMaterial):
		return false
	return (material as ShaderMaterial).shader == ACTOR_LIGHT_SHADER


func _copy_actor_world_light_source_parameters(
		target: ShaderMaterial,
		template: ShaderMaterial) -> void:
	if target == null or template == null:
		return
	target.shader = template.shader
	for parameter_name in [
			"normal_texture",
			"occlusion_texture",
			"specular_texture",
			"use_normal_map",
			"normal_strength",
			"normal_xy_strength",
			"occlusion_strength",
			"specular_strength",
			"world_lamp_gain",
			"world_lamp_color_mix",
			"world_lamp_gradient_step_texels",
		]:
		target.set_shader_parameter(
			parameter_name,
			template.get_shader_parameter(parameter_name))


func _ensure_actor_world_light_material(
		actor: Node2D,
		sprite: Sprite2D) -> ShaderMaterial:
	var template := _actor_world_light_material_for_sprite(sprite)
	var entry: Dictionary = actor_world_light_actor_entries.get(
		actor, {})
	if entry.is_empty():
		var material := template.duplicate() as ShaderMaterial
		_copy_actor_world_light_source_parameters(material, template)
		entry = {
			"material": material,
			"template": template,
		}
		actor_world_light_actor_entries[actor] = entry
	var material := entry.get("material") as ShaderMaterial
	if material == null:
		material = template.duplicate() as ShaderMaterial
		_copy_actor_world_light_source_parameters(material, template)
		entry["material"] = material
		entry["template"] = template
	elif entry.get("template") != template:
		_copy_actor_world_light_source_parameters(material, template)
		entry["template"] = template
	material.set_shader_parameter("ignore_self_projected_shadow", true)
	material.set_shader_parameter(
		"self_shadow_world_rect",
		_player_surface_world_rect(sprite))
	return material


func _apply_world_lamp_lightmap_parameters(
		material: ShaderMaterial) -> void:
	if material == null:
		return
	var lightmap_texture: Texture2D = null
	if world_lamp_lightmap_viewport != null:
		lightmap_texture = world_lamp_lightmap_viewport.get_texture()
	var target_lightmap: Texture2D = \
		lightmap_texture if lightmap_texture != null else flat_black
	if material.get_shader_parameter("world_lamp_lightmap") != target_lightmap:
		material.set_shader_parameter(
			"world_lamp_lightmap",
			target_lightmap)
	var world_size: Vector2 = world.world_size() \
		if world != null else Vector2.ONE
	if material.get_shader_parameter("world_lamp_world_size_px") != world_size:
		material.set_shader_parameter(
			"world_lamp_world_size_px",
			world_size)
	_set_cached_shader_parameter(
		material,
		"world_lamp_color",
		_world_lamp_lightmap_color)
	_set_cached_shader_parameter(
		material,
		"world_lamp_energy",
		_world_lamp_lightmap_energy)
	_set_cached_shader_parameter(
		material,
		"world_lamp_strength",
		WORLD_LAMP_LIGHTMAP_STRENGTH)


func _schedule_world_lamp_lightmap_rebuild() -> void:
	_world_lamp_lightmap_dirty = true


func _update_world_lamp_lightmap() -> void:
	if not _world_lamp_lightmap_dirty or _lamp_cache_baking \
			or not _lamp_cache_queue.is_empty():
		return
	_rebuild_world_lamp_lightmap()


func _rebuild_world_lamp_lightmap() -> void:
	if world_lamp_lightmap_root == null or world == null:
		return
	for child in world_lamp_lightmap_root.get_children():
		world_lamp_lightmap_root.remove_child(child)
		child.queue_free()
	world_lamp_lightmap_sprites.clear()
	var falloff_power := float(lighting_tuning.get(
		"lamp_ground_falloff_power", 4.0))
	var ellipse_ratio := clampf(
		float(lighting_tuning.get(
			"lamp_ground_ellipse_height_ratio",
			1.0 / sqrt(2.0))),
		0.05,
		1.0)
	for building in _street_lamps:
		if building == null or not is_instance_valid(building):
			continue
		var lamp_config: Dictionary = building.data.get(
			"street_lamp_lighting", {})
		var lamp_range := maxf(float(lighting_tuning.get(
			"lamp_ground_range_px",
			lamp_config.get("range_px", 64.0))), 1.0)
		var extent := maxf(
			lamp_range
				* float(lighting_tuning.get(
					"lamp_ground_attenuation_multiplier", 2.0))
				* 2.0,
			64.0)
		var center: Vector2 = building.global_position + Vector2(
			building.footprint.x * 32.0 * 0.5,
			building.footprint.y * 32.0 * 0.5)
		var entry: Dictionary = lamp_shadow_cache.get(building, {})
		var shadow_texture := entry.get("texture") as Texture2D
		var sprite := Sprite2D.new()
		sprite.name = "LampLight_%s" % str(building.get_instance_id())
		sprite.texture = radial_texture
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.position = center
		sprite.scale = Vector2(
			extent / 128.0,
			extent * ellipse_ratio / 128.0)
		var material := ShaderMaterial.new()
		material.shader = LAMP_GROUND_OVERLAY_SHADER
		material.set_shader_parameter(
			"static_shadow_mask",
			shadow_texture if shadow_texture != null else neutral_occlusion)
		material.set_shader_parameter(
			"use_static_shadow",
			shadow_texture != null)
		material.set_shader_parameter("lamp_color", Color.WHITE)
		material.set_shader_parameter("ambient_tint", Color.WHITE)
		material.set_shader_parameter("light_energy", 2.6)
		material.set_shader_parameter("realtime_fade", 0.0)
		material.set_shader_parameter("falloff_power", falloff_power)
		material.set_shader_parameter("overlay_strength", 1.0)
		material.set_shader_parameter("shadow_strength", 0.9)
		material.set_shader_parameter("ground_energy_scale", 1.0)
		sprite.material = material
		world_lamp_lightmap_root.add_child(sprite)
		world_lamp_lightmap_sprites[building] = sprite
	world_lamp_lightmap_viewport.render_target_update_mode = \
		SubViewport.UPDATE_ONCE
	_world_lamp_lightmap_dirty = false


func _create_fog_layer() -> void:
	fog_layer = CanvasLayer.new()
	fog_layer.name = "SpringFog"
	fog_layer.layer = 4
	fog_layer.visible = false
	add_child(fog_layer)
	fog_rect = ColorRect.new()
	fog_rect.name = "NoiseDepthFog"
	fog_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog_material = ShaderMaterial.new()
	fog_material.shader = FOG_SHADER
	fog_material.set_shader_parameter(
		"noise_texture",
		load("res://art/generated/lighting_v2/fog_density.png"))
	fog_material.set_shader_parameter(
		"depth_texture",
		load("res://art/generated/lighting_v2/fog_depth.png"))
	fog_rect.material = fog_material
	fog_layer.add_child(fog_rect)


func _create_rain_layer() -> void:
	rain_layer = CanvasLayer.new()
	rain_layer.name = "SpringRain"
	rain_layer.layer = 3
	rain_layer.visible = false
	add_child(rain_layer)
	rain_rect = ColorRect.new()
	rain_rect.name = "WorldRain"
	rain_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rain_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rain_material = ShaderMaterial.new()
	rain_material.shader = RAIN_SHADER
	rain_rect.material = rain_material
	rain_layer.add_child(rain_rect)
	_create_rain_particle_emitter()
	_create_rain_reflection_viewport()


func _create_snow_layer() -> void:
	snow_layer = CanvasLayer.new()
	snow_layer.name = "SpringSnow"
	snow_layer.layer = 3
	snow_layer.follow_viewport_enabled = true
	snow_layer.follow_viewport_scale = 1.0
	snow_layer.visible = false
	add_child(snow_layer)

	snowflake_atlas = _make_snowflake_atlas()
	snow_canvas_material = CanvasItemMaterial.new()
	snow_canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	snow_canvas_material.particles_animation = true
	snow_canvas_material.particles_anim_h_frames = 3
	snow_canvas_material.particles_anim_v_frames = 3
	snow_canvas_material.particles_anim_loop = false

	snow_process_material = ParticleProcessMaterial.new()
	snow_process_material.emission_shape = \
		ParticleProcessMaterial.EMISSION_SHAPE_BOX
	snow_process_material.emission_box_extents = Vector3(1100.0, 620.0, 0.0)
	snow_process_material.direction = Vector3(0.12, 1.0, 0.0).normalized()
	snow_process_material.spread = 16.0
	snow_process_material.initial_velocity_min = 24.0
	snow_process_material.initial_velocity_max = 62.0
	snow_process_material.gravity = Vector3(12.0, 42.0, 0.0)
	snow_process_material.angle_min = 0.0
	snow_process_material.angle_max = 360.0
	snow_process_material.angular_velocity_min = -28.0
	snow_process_material.angular_velocity_max = 28.0
	snow_process_material.scale_min = 0.55
	snow_process_material.scale_max = 1.15
	snow_process_material.anim_offset_min = 0.0
	snow_process_material.anim_offset_max = 1.0
	snow_process_material.anim_speed_min = 0.0
	snow_process_material.anim_speed_max = 0.0
	snow_process_material.lifetime_randomness = 0.25
	var alpha_curve := Curve.new()
	alpha_curve.add_point(Vector2(0.0, 0.0))
	alpha_curve.add_point(Vector2(0.12, 1.0))
	alpha_curve.add_point(Vector2(0.82, 1.0))
	alpha_curve.add_point(Vector2(1.0, 0.0))
	var alpha_texture := CurveTexture.new()
	alpha_texture.width = 128
	alpha_texture.curve = alpha_curve
	snow_process_material.alpha_curve = alpha_texture
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.55))
	scale_curve.add_point(Vector2(0.22, 1.0))
	scale_curve.add_point(Vector2(0.82, 0.92))
	scale_curve.add_point(Vector2(1.0, 0.68))
	var scale_texture := CurveTexture.new()
	scale_texture.width = 128
	scale_texture.curve = scale_curve
	snow_process_material.scale_curve = scale_texture

	snow_particles = GPUParticles2D.new()
	snow_particles.name = "SnowParticles"
	snow_particles.texture = snowflake_atlas
	snow_particles.material = snow_canvas_material
	snow_particles.process_material = snow_process_material
	snow_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var snow_particle_base := int(WorldWeather.config.get(
		"snow_particle_amount",
		320))
	_snow_particle_amount_max_scale = maxf(_weather_size_max_scale(
		"snow_fall",
		"particle_amount_scale"), 0.1)
	snow_particles.amount = maxi(
		int(round(float(snow_particle_base)
			* _snow_particle_amount_max_scale)),
		64)
	snow_particles.lifetime = maxf(
		float(WorldWeather.config.get("snow_particle_lifetime", 8.0)),
		2.0)
	snow_particles.preprocess = snow_particles.lifetime
	snow_particles.randomness = 0.35
	snow_particles.local_coords = false
	snow_particles.fixed_fps = 30
	snow_particles.interpolate = true
	snow_particles.fract_delta = true
	snow_particles.amount_ratio = 0.0
	snow_particles.emitting = false
	snow_layer.add_child(snow_particles)


func _make_snowflake_atlas() -> ImageTexture:
	const CELL_SIZE := 8
	const GRID_SIZE := 3
	var image := Image.create(
		CELL_SIZE * GRID_SIZE,
		CELL_SIZE * GRID_SIZE,
		false,
		Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var patterns := [
		[
			"........",
			"...#....",
			"...#....",
			".#####..",
			"...#....",
			"...#....",
			"........",
			"........",
		],
		[
			"........",
			"..#..#..",
			"...#....",
			"..###...",
			"...#....",
			"..#..#..",
			"........",
			"........",
		],
		[
			"........",
			"...#....",
			"..###...",
			".#####..",
			"..###...",
			"...#....",
			"........",
			"........",
		],
		[
			"........",
			"#......#",
			".#....#.",
			"..####..",
			".#....#.",
			"#......#",
			"........",
			"........",
		],
		[
			"........",
			"...#....",
			"#..#..#.",
			".#####..",
			"#..#..#.",
			"...#....",
			"........",
			"........",
		],
		[
			"........",
			"..#..#..",
			".######.",
			"...##...",
			".######.",
			"..#..#..",
			"........",
			"........",
		],
		[
			"........",
			"...#....",
			"..#.#...",
			"##...##.",
			"..#.#...",
			"...#....",
			"........",
			"........",
		],
		[
			"........",
			".#....#.",
			"..#..#..",
			"########",
			"..#..#..",
			".#....#.",
			"........",
			"........",
		],
		[
			"........",
			"...##...",
			"#..##..#",
			".######.",
			"#..##..#",
			"...##...",
			"........",
			"........",
		],
	]
	for frame_index in range(patterns.size()):
		var frame_pattern: Array = patterns[frame_index]
		var frame_x := (frame_index % GRID_SIZE) * CELL_SIZE
		var frame_y := int(frame_index / GRID_SIZE) * CELL_SIZE
		for y in range(CELL_SIZE):
			var row := str(frame_pattern[y])
			for x in range(CELL_SIZE):
				if row.substr(x, 1) == "#":
					image.set_pixel(
						frame_x + x,
						frame_y + y,
						Color.WHITE)
	return ImageTexture.create_from_image(image)


func _create_rain_particle_emitter() -> void:
	rain_particles = CPUParticles2D.new()
	rain_particles.name = "RainParticles"
	rain_particles.texture = _make_rain_drop_texture()
	rain_particles.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var rain_particle_base := int(WorldWeather.config.get(
		"rain_particle_amount",
		120))
	rain_particles.amount = maxi(
		int(round(float(rain_particle_base)
			* _weather_size_max_scale(
				"rain",
				"particle_amount_scale"))),
		32)
	rain_particles.lifetime = 1.05
	rain_particles.preprocess = 1.2
	rain_particles.randomness = 0.42
	rain_particles.local_coords = false
	rain_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain_particles.emission_rect_extents = Vector2(1100.0, 640.0)
	rain_particles.direction = Vector2(0.12, 1.0).normalized()
	rain_particles.spread = 3.0
	rain_particles.gravity = Vector2(72.0, 420.0)
	rain_particles.initial_velocity_min = 520.0
	rain_particles.initial_velocity_max = 820.0
	rain_particles.angle_min = -7.0
	rain_particles.angle_max = -3.0
	rain_particles.scale_amount_min = 0.72
	rain_particles.scale_amount_max = 1.18
	rain_particles.color = Color(0.78, 0.88, 0.90, 0.72)
	rain_particles.emitting = false
	rain_layer.add_child(rain_particles)


func _create_rain_reflection_viewport() -> void:
	rain_reflection_viewport = SubViewport.new()
	rain_reflection_viewport.name = "RainReflectionViewport"
	rain_reflection_viewport.size = Vector2i(960, 540)
	rain_reflection_viewport.transparent_bg = true
	rain_reflection_viewport.disable_3d = true
	rain_reflection_viewport.gui_disable_input = true
	rain_reflection_viewport.render_target_clear_mode = \
		SubViewport.CLEAR_MODE_ALWAYS
	rain_reflection_viewport.render_target_update_mode = \
		SubViewport.UPDATE_DISABLED
	add_child(rain_reflection_viewport)

	rain_reflection_proxy_root = Node2D.new()
	rain_reflection_proxy_root.name = "ReflectedSceneProxies"
	rain_reflection_proxy_root.y_sort_enabled = true
	rain_reflection_viewport.add_child(rain_reflection_proxy_root)

	var sky_layer := CanvasLayer.new()
	sky_layer.name = "ReflectedSky"
	sky_layer.layer = -100
	rain_reflection_viewport.add_child(sky_layer)
	rain_reflection_sky_rect = ColorRect.new()
	rain_reflection_sky_rect.name = "ReflectedSkySurface"
	rain_reflection_sky_rect.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT)
	rain_reflection_sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rain_reflection_sky_rect.visibility_layer = 1 << 2
	rain_reflection_sky_material = ShaderMaterial.new()
	rain_reflection_sky_material.shader = RAIN_SKY_REFLECTION_SHADER
	rain_reflection_sky_rect.material = rain_reflection_sky_material
	rain_reflection_sky_rect.visible = false
	sky_layer.add_child(rain_reflection_sky_rect)


func _make_rain_drop_texture() -> ImageTexture:
	var image := Image.create(7, 34, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y in range(1, 33):
		var taper := 1.0 - absf(float(y) - 17.0) / 19.0
		var width := 1 if taper < 0.38 else 2
		var half_width := int(width / 2.0)
		var offset := int(round(float(y) * 0.055))
		for x in range(width):
			var alpha := clampf(taper, 0.10, 0.88)
			image.set_pixel(
				clampi(3 + offset + x - half_width, 0, 6),
				y,
				Color(0.78, 0.88, 0.91, alpha))
	return ImageTexture.create_from_image(image)


func _configure_rain_reflection_layers() -> void:
	for layer in [
		world.ground_lawn,
		world.ground_path,
		world.ground_misc,
	]:
		if layer is CanvasItem:
			(layer as CanvasItem).visibility_layer = 1 << 1
	for building in world.buildings:
		_configure_rain_reflection_building(building)


func _configure_rain_reflection_building(building: Building) -> void:
	if building == null or not is_instance_valid(building):
		return
	if building.ground_face is CanvasItem:
		(building.ground_face as CanvasItem).visibility_layer = 1 << 1
	if building.ground_terrain is CanvasItem:
		(building.ground_terrain as CanvasItem).visibility_layer = 1 << 1
	if building.label is CanvasItem:
		(building.label as CanvasItem).visibility_layer = 1 << 1


func _refresh_rain_reflection_sources() -> void:
	if rain_reflection_proxy_root == null or world == null:
		return
	var pivot_map: Dictionary = {}
	for building in world.buildings:
		if building == null or not is_instance_valid(building):
			continue
		var pivot_offset := _rain_reflection_building_pivot_offset(building)
		for root in [building.roof_root, building.roof_light_root]:
			if root is Node2D:
				pivot_map[root] = {
					"owner": building,
					"offset": pivot_offset,
					"generic": false,
					"dynamic": false,
				}
	for pine in get_tree().get_nodes_in_group("lighting_pines"):
		if pine is Node2D:
			var pine_sprite := pine.get_node_or_null("PineSurface") as Sprite2D
			pivot_map[pine] = {
				"owner": pine,
				"offset": _reflection_sprite_bottom_offset(
					pine as Node2D,
					pine_sprite),
				"generic": false,
				"dynamic": false,
			}
	for actor in get_tree().get_nodes_in_group("actors"):
		if actor is Node2D:
			var actor_sprite := actor.get("sprite") as Sprite2D
			pivot_map[actor] = {
				"owner": actor,
				"offset": _reflection_sprite_bottom_offset(
					actor as Node2D,
					actor_sprite),
				"generic": false,
				"dynamic": true,
			}
	var desired: Dictionary = {}
	for candidate in world.find_children("*", "Sprite2D", true, false):
		var source := candidate as Sprite2D
		if source == null or source.texture == null \
				or not source.is_visible_in_tree() \
				or _rain_reflection_excludes(source):
			continue
		var pivot_data := _rain_reflection_pivot_data(source, pivot_map)
		if pivot_data.is_empty():
			continue
		pivot_data["pivot"] = _rain_reflection_pivot_point(
			source,
			pivot_data)
		var owner_value: Variant = pivot_data.get("owner", null)
		pivot_data["owner_key"] = owner_value \
			if owner_value is Node2D else source
		desired[source] = pivot_data
	for source in desired:
		var pivot_data: Dictionary = desired[source]
		var owner_proxy := _ensure_rain_reflection_owner_proxy(
			pivot_data["owner_key"],
			pivot_data["pivot"])
		var entry: Dictionary = rain_reflection_entries.get(source, {})
		if entry.is_empty():
			var clone := Sprite2D.new()
			clone.name = "RainReflectionSprite"
			clone.top_level = false
			owner_proxy.add_child(clone)
			entry = {
				"source": source,
				"clone": clone,
			}
			rain_reflection_entries[source] = entry
		else:
			var existing_clone := entry.get("clone") as Sprite2D
			if existing_clone != null and is_instance_valid(existing_clone) \
					and existing_clone.get_parent() != owner_proxy:
				existing_clone.reparent(owner_proxy, false)
		entry["pivot_owner"] = pivot_data["owner"]
		entry["pivot_offset"] = pivot_data["offset"]
		entry["owner_key"] = pivot_data["owner_key"]
		entry["owner_proxy"] = owner_proxy
		entry["generic_pivot"] = bool(pivot_data["generic"])
		entry["dynamic"] = bool(pivot_data["dynamic"])
	for source in rain_reflection_entries.keys():
		if desired.has(source):
			continue
		var entry: Dictionary = rain_reflection_entries[source]
		var clone := entry.get("clone") as Sprite2D
		if clone != null and is_instance_valid(clone):
			clone.queue_free()
		rain_reflection_entries.erase(source)
	for owner_key in rain_reflection_owner_proxies.keys():
		var owner_proxy := rain_reflection_owner_proxies.get(
			owner_key) as Node2D
		if owner_proxy == null or not is_instance_valid(owner_proxy):
			rain_reflection_owner_proxies.erase(owner_key)
			continue
		if owner_proxy.get_child_count() == 0:
			rain_reflection_owner_proxies.erase(owner_key)
			owner_proxy.queue_free()


func _rain_reflection_building_pivot_offset(building: Building) -> Vector2:
	var pivot_offset := Vector2(
		float(building.footprint.x) * 16.0,
		float(building.footprint.y) * 32.0)
	var layer_cfg: Dictionary = building.data.get("sprite_layers", {})
	if layer_cfg.is_empty():
		return pivot_offset
	pivot_offset.y = building.wall_foot_offset_y()
	return pivot_offset


func _reflection_sprite_bottom_offset(
		owner: Node2D,
		sprite: Sprite2D) -> Vector2:
	if owner == null or sprite == null or not is_instance_valid(sprite):
		return Vector2.ZERO
	var local_rect := sprite.get_rect()
	var bottom_center := Vector2(
		local_rect.get_center().x,
		local_rect.end.y)
	var bottom_world := sprite.to_global(bottom_center)
	return Vector2(0.0, bottom_world.y - owner.global_position.y)


func _rain_reflection_excludes(source: Sprite2D) -> bool:
	var node: Node = source
	while node != null and node != world:
		if node.has_meta("exclude_rain_reflection") \
				and bool(node.get_meta("exclude_rain_reflection")):
			return true
		if node == world.map_layer_root or node == world.ground_sort:
			return true
		node = node.get_parent()
	return false


func _rain_reflection_pivot_data(
		source: Sprite2D,
		pivot_map: Dictionary) -> Dictionary:
	var node: Node = source
	while node != null and node != world:
		if pivot_map.has(node):
			return pivot_map[node]
		node = node.get_parent()
	if node == world.map_layer_root or node == world.ground_sort:
		return {}
	return {
		"owner": null,
		"offset": Vector2.ZERO,
		"generic": true,
		"dynamic": false,
	}


func _rain_reflection_pivot_point(
		source: Sprite2D,
		pivot_data: Dictionary) -> Vector2:
	var owner_value: Variant = pivot_data.get("owner", null)
	if owner_value is Node2D:
		var owner := owner_value as Node2D
		return owner.global_position + (
			pivot_data.get("offset", Vector2.ZERO) as Vector2)
	var local_rect := source.get_rect()
	return source.to_global(Vector2(
		local_rect.get_center().x,
		local_rect.end.y))


func _ensure_rain_reflection_owner_proxy(
		owner_key: Variant,
		pivot: Vector2) -> Node2D:
	var proxy := rain_reflection_owner_proxies.get(owner_key) as Node2D
	if proxy == null or not is_instance_valid(proxy):
		proxy = Node2D.new()
		proxy.name = "ReflectionOwner_%s" % (
			str((owner_key as Node).get_instance_id())
				if owner_key is Node else str(rain_reflection_owner_proxies.size()))
		proxy.z_as_relative = true
		proxy.z_index = 0
		rain_reflection_proxy_root.add_child(proxy)
		rain_reflection_owner_proxies[owner_key] = proxy
	proxy.global_position = Vector2(0.0, pivot.y)
	return proxy


func _sync_rain_reflection_proxies(full_sync: bool = false) -> void:
	for source in rain_reflection_entries.keys():
		if source == null or not is_instance_valid(source):
			var stale: Dictionary = rain_reflection_entries[source]
			var stale_clone := stale.get("clone") as Sprite2D
			if stale_clone != null and is_instance_valid(stale_clone):
				stale_clone.queue_free()
			rain_reflection_entries.erase(source)
			continue
		var sprite := source as Sprite2D
		var entry: Dictionary = rain_reflection_entries[source]
		var clone := entry.get("clone") as Sprite2D
		if sprite == null or clone == null or not is_instance_valid(clone):
			continue
		if not full_sync and not bool(entry.get("dynamic", false)):
			continue
		clone.texture = sprite.texture
		clone.hframes = sprite.hframes
		clone.vframes = sprite.vframes
		clone.frame = sprite.frame
		clone.region_enabled = sprite.region_enabled
		clone.region_rect = sprite.region_rect
		clone.centered = sprite.centered
		clone.offset = sprite.offset
		clone.flip_h = sprite.flip_h
		clone.flip_v = sprite.flip_v
		clone.texture_filter = sprite.texture_filter
		clone.texture_repeat = sprite.texture_repeat
		clone.modulate = sprite.modulate
		clone.self_modulate = sprite.self_modulate
		clone.material = sprite.material
		clone.visible = sprite.is_visible_in_tree()
		clone.z_index = sprite.z_index
		clone.z_as_relative = true
		var pivot: Vector2
		if bool(entry.get("generic_pivot", false)):
			var local_rect := sprite.get_rect()
			pivot = sprite.to_global(Vector2(
				local_rect.get_center().x,
				local_rect.end.y))
		else:
			var pivot_owner := entry.get("pivot_owner") as Node2D
			if pivot_owner == null or not is_instance_valid(pivot_owner):
				continue
			pivot = pivot_owner.global_position \
				+ (entry.get("pivot_offset", Vector2.ZERO) as Vector2)
		var owner_key: Variant = entry.get("owner_key", source)
		var owner_proxy := _ensure_rain_reflection_owner_proxy(
			owner_key,
			pivot)
		if clone.get_parent() != owner_proxy:
			clone.reparent(owner_proxy, false)
		var mirror := Transform2D(
			Vector2(1.0, 0.0),
			Vector2(0.0, -1.0),
			Vector2(0.0, pivot.y * 2.0))
		clone.global_transform = mirror * sprite.global_transform


func _setup_pines() -> void:
	for node in get_tree().get_nodes_in_group("lighting_pines"):
		var root := node as Node2D
		if root == null:
			continue
		var sprite := root.get_node_or_null("PineSurface") as Sprite2D
		if sprite == null:
			continue
		var pine_material := _make_surface_material(
			"res://art/characters/trees/pine/normal.png",
			"res://art/characters/trees/pine/specular.png",
			"res://art/characters/trees/pine/occlusion.png",
			true,
			false,
			1.0,
			128.0,
			0.86,
			0.2,
			0.78)
		sprite.material = pine_material
		surface_meta[pine_material] = {
			"render_canvas": sprite,
			"surface_kind": "wall",
			"snow_layer_kind": "wall",
			"snow_surface_scale": 1.0,
			"snow_surface_top_gate_strength": 1.0,
			"snow_surface_local_uv_mix": 1.0,
			"snow_surface_uv_size_px": 512.0,
		}


func _setup_player_material() -> void:
	var player = world.get("player_avatar")
	if player == null or player.sprite == null:
		return
	player_material = _make_surface_material(
		"res://art/characters/player/star2a/idle_n.png",
		"res://art/characters/player/star2a/idle_s.png",
		"res://art/characters/player/star2a/idle_o.png",
		true,
		false,
		1.0,
		144.0,
		0.9,
		0.42,
		0.72)
	player.surface_material = player_material
	player.sprite.material = player_material
	player_material.set_shader_parameter("use_nearest_surface", true)
	player_material.set_shader_parameter(
		"apply_character_facing_gate",
		true)
	player_material.set_shader_parameter(
		"character_shadow_transition_px",
		48.0)
	player_material.set_shader_parameter(
		"character_sun_transition",
		0.08)
	player_material.set_shader_parameter(
		"ignore_self_projected_shadow",
		true)
	_sync_player_surface()


func _sync_player_surface() -> void:
	var player = world.get("player_avatar")
	if player == null or player.sprite == null or player_material == null:
		return
	var use_walk := bool(player.get("_using_walk_surface"))
	var prefix := "walk" if use_walk else "idle"
	var base := "res://art/characters/player/star2a/"
	if _player_surface_mode != prefix:
		_player_surface_mode = prefix
		var normal_path := base + prefix + (
			"_n_smooth.png" if player_smooth_normal_enabled else "_n.png")
		if not ResourceLoader.exists(normal_path):
			normal_path = base + prefix + "_n.png"
		var normal_map: Texture2D = neutral_normal if player_normal_disabled \
			else load(normal_path) as Texture2D
		var specular_map: Texture2D = flat_black if player_specular_disabled \
			else load(base + prefix + "_s.png") as Texture2D
		var occlusion_map: Texture2D = neutral_occlusion if player_occlusion_disabled \
			else load(base + prefix + "_o.png") as Texture2D
		player_material.set_shader_parameter(
			"normal_texture", normal_map)
		player_material.set_shader_parameter(
			"specular_texture", specular_map)
		player_material.set_shader_parameter(
			"occlusion_texture", occlusion_map)
		player_material.set_shader_parameter(
			"normal_texture_nearest", normal_map)
		player_material.set_shader_parameter(
			"specular_texture_nearest", specular_map)
		player_material.set_shader_parameter(
			"occlusion_texture_nearest", occlusion_map)
	var columns := maxi(player.sprite.hframes, 1)
	var rows := maxi(player.sprite.vframes, 1)
	var column: int = player.sprite.frame % columns
	var row := int(player.sprite.frame / columns)
	var frame_uv := Vector4(
		float(column) / float(columns),
		float(row) / float(rows),
		1.0 / float(columns),
		1.0 / float(rows))
	if frame_uv != _player_atlas_frame_uv:
		_player_atlas_frame_uv = frame_uv
		player_material.set_shader_parameter("atlas_frame_uv", frame_uv)
	player_material.set_shader_parameter(
		"use_shared_atlas_uv",
		player_shared_atlas_uv)
	var foot := _player_foot_position()
	player_material.set_shader_parameter(
		"character_facing_anchor_world",
		foot)
	player_material.set_shader_parameter(
		"self_shadow_world_rect",
		_player_surface_world_rect(player.sprite))


func set_player_surface_map_disabled(map_kind: String, disabled: bool) -> void:
	match map_kind:
		"normal":
			player_normal_disabled = disabled
		"specular":
			player_specular_disabled = disabled
		"occlusion":
			player_occlusion_disabled = disabled
		_:
			push_warning("[SpringWorldLighting] 未知角色材质开关：%s" % map_kind)
			return
	_player_surface_mode = ""
	_sync_player_surface()


func is_player_surface_map_disabled(map_kind: String) -> bool:
	match map_kind:
		"normal":
			return player_normal_disabled
		"specular":
			return player_specular_disabled
		"occlusion":
			return player_occlusion_disabled
	return false


func set_player_smooth_normal_enabled(enabled: bool) -> void:
	player_smooth_normal_enabled = enabled
	_player_surface_mode = ""
	_sync_player_surface()


func set_player_shared_atlas_uv(enabled: bool) -> void:
	player_shared_atlas_uv = enabled
	if player_material != null:
		player_material.set_shader_parameter(
			"use_shared_atlas_uv",
			player_shared_atlas_uv)


func reset_player_surface_map_disables() -> void:
	player_normal_disabled = false
	player_specular_disabled = false
	player_occlusion_disabled = false
	player_smooth_normal_enabled = false
	player_shared_atlas_uv = true
	_player_surface_mode = ""
	_sync_player_surface()


func player_surface_disables_snapshot() -> Dictionary:
	return {
		"normal_disabled": player_normal_disabled,
		"specular_disabled": player_specular_disabled,
		"occlusion_disabled": player_occlusion_disabled,
		"smooth_normal_enabled": player_smooth_normal_enabled,
		"shared_atlas_uv": player_shared_atlas_uv,
	}


func _setup_building(building: Building) -> void:
	if building == null or not is_instance_valid(building):
		return
	var materials: Array[ShaderMaterial] = []
	var layers: Dictionary = building.data.get("sprite_layers", {})
	if building.wall_texture != null:
		var lighting_kind := str(building.data.get("lighting_kind", ""))
		var is_pine := lighting_kind == "pine"
		var wall_material := _make_building_surface_material(
			building,
			layers,
			"wall",
			not is_pine)
		if is_pine:
			wall_material.set_shader_parameter("normal_strength", 0.86)
			wall_material.set_shader_parameter("specular_strength", 0.2)
			wall_material.set_shader_parameter("occlusion_strength", 0.78)
			surface_meta[wall_material] = {
				"building": building,
				"render_canvas": building.wall_texture,
				"is_building_surface": true,
				"is_wall": false,
				"surface_kind": "wall",
				"snow_layer_kind": "wall",
				"snow_surface_scale": 1.0,
				"snow_surface_top_gate_strength": 1.0,
				"snow_surface_local_uv_mix": 1.0,
				"snow_surface_uv_size_px": 512.0,
			}
		building.wall_texture.material = wall_material
		materials.append(wall_material)
	if building.roof_texture != null and building.roof_texture.texture != null:
		var roof_material := _make_building_surface_material(
			building,
			layers,
			"roof",
			false)
		if str(building.data.get("lighting_kind", "")) == "pine":
			var roof_meta: Dictionary = surface_meta.get(
				roof_material,
				{})
			roof_meta["surface_kind"] = "wall"
			roof_meta["snow_layer_kind"] = "wall"
			surface_meta[roof_material] = roof_meta
		building.roof_texture.material = roof_material
		materials.append(roof_material)
	if building.ground_face != null and building.ground_face.texture != null:
		var ground_material := _make_building_ground_face_material(
			building,
			layers)
		building.ground_face.material = ground_material
		materials.append(ground_material)

	if layers.is_empty():
		for node in [
			building.exterior,
			building.front_face,
			building.side_face,
			building.roof_face,
		]:
			if node is Sprite2D and node.material == null:
				var fallback := _make_fallback_surface_material()
				(node as Sprite2D).material = fallback
				materials.append(fallback)
				surface_meta[fallback] = {
					"building": building,
					"render_canvas": node,
				}

	if building.interior_texture != null \
			and building.interior_texture.texture != null:
		var interior := _make_fallback_surface_material()
		building.interior_texture.material = interior
		materials.append(interior)
		interior_materials[building] = interior
		surface_meta[interior] = {
			"building": building,
			"render_canvas": building.interior_texture,
		}
	if building.ground_terrain != null:
		var terrain_material := _make_terrain_ground_material(building, layers)
		building.ground_terrain.material = terrain_material
		ground_materials.append(terrain_material)
		materials.append(terrain_material)

	building_materials[building] = materials
	_ensure_lamp_glow(building)
	_setup_window_effects(building, layers)


func _make_building_ground_face_material(
		building: Building,
		layers: Dictionary) -> ShaderMaterial:
	var material: ShaderMaterial
	if building.ground_face.has_meta("building_footprint_fill"):
		material = _make_tile_material_from_textures(
			neutral_normal,
			neutral_specular,
			neutral_occlusion,
			0.0,
			0.12,
			0.76)
	else:
		var normal_path := str(layers.get("ground_normal", ""))
		var specular_path := str(layers.get("ground_specular", ""))
		var occlusion_path := str(layers.get("ground_occlusion", ""))
		material = _make_tile_material_from_textures(
			load(normal_path) if normal_path != "" \
				and ResourceLoader.exists(normal_path) else neutral_normal,
			load(specular_path) if specular_path != "" \
				and ResourceLoader.exists(specular_path) else neutral_specular,
			load(occlusion_path) if occlusion_path != "" \
				and ResourceLoader.exists(occlusion_path) else neutral_occlusion,
			BUILDING_NORMAL_STRENGTH,
			0.28,
			0.84)
	surface_meta[material] = {
		"building": building,
		"render_canvas": building.ground_face,
		"is_building_surface": true,
		"surface_kind": "ground_face",
		"snow_layer_kind": "ground",
	}
	return material


func _make_terrain_ground_material(
		building: Building,
		layers: Dictionary) -> ShaderMaterial:
	var normal_path := str(layers.get("ground_normal", ""))
	var specular_path := str(layers.get("ground_specular", ""))
	var occlusion_path := str(layers.get("ground_occlusion", ""))
	var material := _make_tile_material_from_textures(
		load(normal_path) if normal_path != "" \
			and ResourceLoader.exists(normal_path) else neutral_normal,
		load(specular_path) if specular_path != "" \
			and ResourceLoader.exists(specular_path) else neutral_specular,
		load(occlusion_path) if occlusion_path != "" \
			and ResourceLoader.exists(occlusion_path) else neutral_occlusion,
		BUILDING_NORMAL_STRENGTH,
		0.28,
		0.84)
	surface_meta[material] = {
		"building": building,
		"render_canvas": building.ground_terrain,
		"is_building_surface": true,
		"surface_kind": "ground_terrain",
		"snow_layer_kind": "ground",
	}
	return material


func _make_building_surface_material(
		building: Building,
		layers: Dictionary,
		prefix: String,
		receives_projection: bool) -> ShaderMaterial:
	var normal_path := str(layers.get(prefix + "_normal", ""))
	var specular_path := str(layers.get(prefix + "_specular", ""))
	var occlusion_path := str(layers.get(prefix + "_occlusion", ""))
	if normal_path == "":
		var fallback := _make_fallback_surface_material()
		var fallback_is_wall := prefix == "wall" and receives_projection
		surface_meta[fallback] = {
			"building": building,
			"render_canvas": building.wall_texture \
				if prefix == "wall" else building.roof_texture,
			"is_building_surface": true,
			"is_wall": fallback_is_wall,
			"apply_wall_facing_gate": false,
			"surface_kind": prefix,
			"snow_surface_scale": 1.0 if prefix == "roof" else (
				1.0 if fallback_is_wall else 0.0),
			"snow_surface_top_gate_strength": (
				1.0 if fallback_is_wall else 0.0),
			"snow_surface_local_uv_mix": 1.0 if (
				prefix == "roof" or fallback_is_wall) else 0.0,
			"snow_surface_uv_size_px": 1024.0 if prefix == "roof" else (
				512.0 if fallback_is_wall else 0.0),
		}
		return fallback
	var canvas: Array = layers.get("canvas", [256, 256])
	var source_canvas_height := float(canvas[1])
	var render_canvas_height := source_canvas_height \
		* building.sprite_layer_scale()
	var origin: Array = layers.get("origin", [0, 0])
	var fallback_foot_y := float(origin[1]) \
		+ float(building.footprint.y) * 32.0 - 6.0
	var foot_y := float(layers.get(
		"wall_foot_y_px",
		fallback_foot_y))
	var wall_region: Array = layers.get("wall_region_px", [])
	if prefix == "wall" and wall_region.size() >= 4:
		foot_y = float(wall_region[1]) + float(wall_region[3])
	var material := _make_surface_material(
		normal_path,
		specular_path,
		occlusion_path,
		true,
		receives_projection,
		foot_y / maxf(source_canvas_height, 1.0),
		render_canvas_height,
		BUILDING_NORMAL_STRENGTH,
		0.3,
		0.72)
	var facing_array: Array = layers.get("wall_facing_normal", [0.0, 1.0])
	var facing_normal := Vector2(
		float(facing_array[0]) if facing_array.size() > 0 else 0.0,
		float(facing_array[1]) if facing_array.size() > 1 else 1.0)
	var is_wall := prefix == "wall" and receives_projection
	var apply_gate := is_wall \
		and str(building.data.get("lighting_kind", "")) != "street_lamp"
	material.set_shader_parameter("wall_facing_normal", facing_normal)
	material.set_shader_parameter("apply_wall_facing_gate", apply_gate)
	var wall_softness := float(layers.get(
		"wall_facing_softness",
		config.get("sun", {}).get("wall_facing_softness", 0.08)))
	material.set_shader_parameter(
		"wall_facing_softness",
		clampf(wall_softness, 0.001, 0.25))
	material.set_shader_parameter("apply_wall_shadow_projection", is_wall)
	var wall_foot_world_y := building.global_position.y \
		+ _rain_reflection_building_pivot_offset(building).y
	material.set_shader_parameter(
		"wall_foot_world_y",
		wall_foot_world_y)
	material.set_shader_parameter(
		"wall_lamp_foot_fade_px",
		WALL_LAMP_FOOT_FADE_PX)
	material.set_shader_parameter(
		"apply_wall_lamp_front_gate",
		is_wall)
	material.set_shader_parameter(
		"surface_receive_local_lights",
		prefix != "roof")
	material.set_shader_parameter(
		"surface_building_token",
		float(building.get_instance_id()))
	material.set_shader_parameter(
		"wall_shadow_rect_uv",
		Vector4(0.0, 0.0, 1.0, 1.0))
	material.set_shader_parameter("apply_player_sun_shadow", is_wall)
	material.set_shader_parameter(
		"player_wall_shadow_height_px",
		PLAYER_SHADOW_HEIGHT_PX)
	surface_meta[material] = {
		"building": building,
		"render_canvas": building.wall_texture \
			if prefix == "wall" else building.roof_texture,
		"is_building_surface": true,
		"is_wall": is_wall,
		"apply_wall_facing_gate": apply_gate,
		"surface_kind": prefix,
		"snow_surface_scale": 1.0 if prefix == "roof" else (
			1.0 if is_wall else 0.0),
		"snow_surface_top_gate_strength": 1.0 if is_wall else 0.0,
		"snow_surface_local_uv_mix": 1.0 if (
			prefix == "roof" or is_wall) else 0.0,
		"snow_surface_uv_size_px": 1024.0 if prefix == "roof" else (
			512.0 if is_wall else 0.0),
	}
	if prefix == "roof" \
			and str(building.data.get("lighting_kind", "")) == "pine":
		_configure_foliage_wind_material(material, building, layers)
		surface_meta[material]["foliage_wind"] = true
		surface_meta[material]["foliage_wind_base_strength_px"] = float(
			material.get_meta("foliage_wind_base_strength_px", 4.4))
	return material


func _configure_foliage_wind_material(
		material: ShaderMaterial,
		building: Building,
		layers: Dictionary) -> void:
	if material == null or building == null:
		return
	var pivot_array: Array = layers.get(
		"foliage_wind_pivot_uv", [0.5, 0.64453125])
	var texture_size: Array = layers.get("canvas", [64, 256])
	var base_strength := float(layers.get(
		"foliage_wind_strength_px",
		4.4))
	material.set_meta(
		"foliage_wind_base_strength_px",
		base_strength)
	material.set_shader_parameter("foliage_wind_enabled", true)
	material.set_shader_parameter(
		"foliage_wind_direction",
		WindField.direction.normalized())
	material.set_shader_parameter("foliage_wind_speed", WindField.speed)
	material.set_shader_parameter(
		"foliage_wind_gust_speed",
		WindField.gust_speed)
	material.set_shader_parameter(
		"foliage_wind_wavelength_px",
		WindField.wavelength_px)
	material.set_shader_parameter(
		"foliage_wind_strength_px",
		base_strength * WindField.effective_multiplier())
	material.set_shader_parameter(
		"foliage_wind_stiffness",
		float(layers.get("foliage_wind_stiffness", 1.7)))
	material.set_shader_parameter(
		"foliage_wind_pivot_uv",
		Vector2(
			float(pivot_array[0]) if pivot_array.size() > 0 else 0.5,
			float(pivot_array[1]) if pivot_array.size() > 1 else 0.64453125))
	material.set_shader_parameter(
		"foliage_wind_texture_size_px",
		Vector2(
			float(texture_size[0]) if texture_size.size() > 0 else 64.0,
			float(texture_size[1]) if texture_size.size() > 1 else 256.0))
	material.set_shader_parameter(
		"foliage_wind_time",
		WindField.wind_time_seconds())


func _make_surface_material(
		normal_path: String,
		specular_path: String,
		occlusion_path: String,
		clip_normal_alpha: bool,
		receives_projection: bool,
		foot_uv_y: float,
		canvas_height: float,
		normal_amount: float,
		specular_amount: float,
		occlusion_amount: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE_SHADER
	var normal_map: Texture2D = load(normal_path)
	var specular_map: Texture2D = load(specular_path)
	var occlusion_map: Texture2D = load(occlusion_path)
	material.set_shader_parameter("normal_texture", normal_map)
	material.set_shader_parameter("specular_texture", specular_map)
	material.set_shader_parameter("occlusion_texture", occlusion_map)
	material.set_shader_parameter("normal_texture_nearest", normal_map)
	material.set_shader_parameter("specular_texture_nearest", specular_map)
	material.set_shader_parameter("occlusion_texture_nearest", occlusion_map)
	material.set_shader_parameter(
		"sun_shadow_texture", rig.get_sun_texture())
	material.set_shader_parameter(
		"detail_sun_shadow_texture", rig.get_detail_sun_texture())
	material.set_shader_parameter(
		"building_sun_shadow_texture", rig.get_building_sun_texture())
	material.set_shader_parameter(
		"player_sun_shadow_texture", rig.get_player_sun_texture())
	material.set_shader_parameter("apply_player_sun_shadow", false)
	material.set_shader_parameter(
		"lamp_shadow_texture_0", rig.get_lamp_texture(0))
	material.set_shader_parameter(
		"lamp_shadow_texture_1", rig.get_lamp_texture(1))
	material.set_shader_parameter(
		"lamp_shadow_texture_2", rig.get_lamp_texture(2))
	material.set_shader_parameter(
		"lamp_shadow_texture_3", rig.get_lamp_texture(3))
	material.set_shader_parameter("clip_to_normal_alpha", clip_normal_alpha)
	material.set_shader_parameter(
		"receive_projected_shadow", receives_projection)
	material.set_shader_parameter("surface_foot_uv_y", foot_uv_y)
	material.set_shader_parameter("canvas_height_px", canvas_height)
	material.set_shader_parameter("normal_strength", normal_amount)
	material.set_shader_parameter("specular_strength", specular_amount)
	material.set_shader_parameter("occlusion_strength", occlusion_amount)
	surface_materials.append(material)
	return material


func _make_fallback_surface_material() -> ShaderMaterial:
	return _make_surface_material_from_textures(
		neutral_normal,
		neutral_specular,
		neutral_occlusion,
		false,
		false,
		1.0,
		256.0,
		0.2,
		0.05,
		0.35)


func _make_surface_material_from_textures(
		normal_texture: Texture2D,
		specular_texture: Texture2D,
		occlusion_texture: Texture2D,
		clip_normal_alpha: bool,
		receives_projection: bool,
		foot_uv_y: float,
		canvas_height: float,
		normal_amount: float,
		specular_amount: float,
		occlusion_amount: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SURFACE_SHADER
	material.set_shader_parameter("normal_texture", normal_texture)
	material.set_shader_parameter("specular_texture", specular_texture)
	material.set_shader_parameter("occlusion_texture", occlusion_texture)
	material.set_shader_parameter("normal_texture_nearest", normal_texture)
	material.set_shader_parameter("specular_texture_nearest", specular_texture)
	material.set_shader_parameter("occlusion_texture_nearest", occlusion_texture)
	material.set_shader_parameter(
		"sun_shadow_texture", rig.get_sun_texture())
	material.set_shader_parameter(
		"detail_sun_shadow_texture", rig.get_detail_sun_texture())
	material.set_shader_parameter(
		"building_sun_shadow_texture", rig.get_building_sun_texture())
	material.set_shader_parameter(
		"player_sun_shadow_texture", rig.get_player_sun_texture())
	material.set_shader_parameter("apply_player_sun_shadow", false)
	material.set_shader_parameter(
		"lamp_shadow_texture_0", rig.get_lamp_texture(0))
	material.set_shader_parameter(
		"lamp_shadow_texture_1", rig.get_lamp_texture(1))
	material.set_shader_parameter(
		"lamp_shadow_texture_2", rig.get_lamp_texture(2))
	material.set_shader_parameter(
		"lamp_shadow_texture_3", rig.get_lamp_texture(3))
	material.set_shader_parameter("clip_to_normal_alpha", clip_normal_alpha)
	material.set_shader_parameter(
		"receive_projected_shadow", receives_projection)
	material.set_shader_parameter("surface_foot_uv_y", foot_uv_y)
	material.set_shader_parameter("canvas_height_px", canvas_height)
	material.set_shader_parameter("normal_strength", normal_amount)
	material.set_shader_parameter("specular_strength", specular_amount)
	material.set_shader_parameter("occlusion_strength", occlusion_amount)
	surface_materials.append(material)
	return material


func _ensure_lamp_glow(building: Building) -> void:
	if building == null or not is_instance_valid(building):
		return
	if str(building.data.get("lighting_kind", "")) != "street_lamp":
		return
	if lamp_glows.has(building):
		return
	if building.roof_root == null and building.roof_light_root == null:
		return
	var lamp_config: Dictionary = building.data.get(
		"street_lamp_lighting", {})
	var glow := Sprite2D.new()
	glow.name = "NewLightingLampGlow"
	glow.set_meta("exclude_rain_reflection", true)
	glow.texture = radial_texture
	var head: Array = lamp_config.get("head_local", [15.5, -25.5])
	glow.position = Vector2(float(head[0]), float(head[1]))
	var radius := float(lamp_config.get("glow_radius_px", 12.0))
	glow.scale = Vector2.ONE * maxf(radius * 2.0 / 128.0, 0.05)
	glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var glow_material := ShaderMaterial.new()
	glow_material.shader = LAMP_HEAD_GLOW_SHADER
	glow_material.set_shader_parameter(
		"glow_color",
		Color.from_string(
			str(lamp_config.get("color", "#ffd36a")),
			Color("#ffd36a")))
	glow_material.set_shader_parameter("opacity", 0.0)
	glow_material.set_shader_parameter(
		"brightness",
		LAMP_HEAD_BRIGHTNESS)
	glow.material = glow_material
	glow.modulate = Color.WHITE
	glow.z_index = 2
	var display_parent := building.roof_root \
		if building.roof_root != null else building.roof_light_root
	display_parent.add_child(glow)
	if building.roof_root != null and building.roof_texture != null:
		building.roof_root.move_child(
			glow,
			building.roof_texture.get_index())
	lamp_glows[building] = glow


func _ensure_lamp_ground_overlay(building: Building) -> Sprite2D:
	if building == null or not is_instance_valid(building):
		return null
	if lamp_ground_overlays.has(building):
		return lamp_ground_overlays[building] as Sprite2D
	if _lamp_overlay_root == null:
		return null
	var overlay := Sprite2D.new()
	overlay.name = "CachedLampGroundLight"
	overlay.set_meta("exclude_rain_reflection", true)
	overlay.texture = radial_texture
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	overlay.z_index = 0
	var material := ShaderMaterial.new()
	material.shader = LAMP_GROUND_OVERLAY_SHADER
	material.set_shader_parameter(
		"static_shadow_mask",
		neutral_occlusion)
	material.set_shader_parameter("use_static_shadow", false)
	material.set_shader_parameter(
		"overlay_strength",
		WORLD_LAMP_LIGHTMAP_STRENGTH)
	overlay.material = material
	_lamp_overlay_root.add_child(overlay)
	lamp_ground_overlays[building] = overlay
	return overlay


func _ensure_lamp_shadow_cache_entry(
		building: Building,
		candidate: Dictionary) -> Dictionary:
	var entry: Dictionary = lamp_shadow_cache.get(building, {})
	if entry.is_empty():
		entry = {
			"texture": null,
			"dirty": true,
			"baking": false,
			"generation": 0,
			"extent_px": 0.0,
		}
		lamp_shadow_cache[building] = entry
	entry["center"] = candidate.get("position", Vector2.ZERO)
	entry["height_px"] = float(candidate.get("shadow_height", 180.0))
	entry["range_px"] = maxf(
		float(candidate.get("attenuation_range", 520.0)),
		32.0)
	entry["extent_px"] = maxf(float(entry["range_px"]) * 2.0, 64.0)
	if bool(entry.get("dirty", false)):
		_queue_lamp_shadow_cache_rebuild(building)
	return entry


func _prime_lamp_shadow_cache(building: Building) -> void:
	if building == null or not is_instance_valid(building):
		return
	if str(building.data.get("lighting_kind", "")) != "street_lamp":
		return
	var lamp_config: Dictionary = building.data.get(
		"street_lamp_lighting", {})
	var default_lamp: Dictionary = config.get("lamp", {})
	var center: Vector2 = building.global_position \
		+ building.layer_visual_center_local()
	var proxy_scale: float = float(building.sprite_layer_scale())
	var range_px := maxf(float(lamp_config.get(
		"range_px",
		default_lamp.get("range_px", 260.0))), 1.0)
	_ensure_lamp_shadow_cache_entry(building, {
		"position": center,
		"shadow_height": float(lamp_config.get(
			"shadow_light_height_px",
			default_lamp.get("shadow_light_height_px", 180.0))),
		"shadow_range": float(lamp_config.get(
			"shadow_range_px",
			default_lamp.get("shadow_range_px", 360.0))),
		"attenuation_range": range_px * 2.0,
	})


func _queue_lamp_shadow_cache_rebuild(building: Building) -> void:
	if building == null or not is_instance_valid(building):
		return
	if _lamp_cache_queue.has(building):
		return
	var entry: Dictionary = lamp_shadow_cache.get(building, {})
	if entry.is_empty():
		return
	entry["dirty"] = true
	lamp_shadow_cache[building] = entry
	_lamp_cache_queue.append(building)
	_schedule_world_lamp_lightmap_rebuild()


func _invalidate_lamp_shadow_caches_near(
		world_position: Vector2,
		radius_cells: float = LAMP_CACHE_INVALIDATE_RADIUS_CELLS) -> void:
	var radius_px := radius_cells * float(World.CELL)
	for building_value in lamp_shadow_cache.keys():
		var lamp := building_value as Building
		if lamp == null or not is_instance_valid(lamp):
			lamp_shadow_cache.erase(building_value)
			continue
		var entry: Dictionary = lamp_shadow_cache[building_value]
		var center: Vector2 = entry.get("center", lamp.global_position)
		if center.distance_to(world_position) > radius_px:
			continue
		entry["generation"] = int(entry.get("generation", 0)) + 1
		entry["dirty"] = true
		lamp_shadow_cache[lamp] = entry
		_queue_lamp_shadow_cache_rebuild(lamp)


func _process_lamp_shadow_cache_queue() -> void:
	if _lamp_cache_baking or _lamp_cache_queue.is_empty():
		return
	if DisplayServer.get_name() == "headless":
		while not _lamp_cache_queue.is_empty():
			var skipped := _lamp_cache_queue.pop_front() as Building
			var skipped_entry: Dictionary = lamp_shadow_cache.get(skipped, {})
			if not skipped_entry.is_empty():
				skipped_entry["dirty"] = false
				lamp_shadow_cache[skipped] = skipped_entry
		return
	_lamp_cache_baking = true
	_bake_next_lamp_shadow_cache()


func _bake_next_lamp_shadow_cache() -> void:
	while not _lamp_cache_queue.is_empty():
		var building := _lamp_cache_queue.pop_front() as Building
		if building == null or not is_instance_valid(building):
			continue
		if str(building.data.get("lighting_kind", "")) != "street_lamp":
			continue
		var entry: Dictionary = lamp_shadow_cache.get(building, {})
		if entry.is_empty() or not bool(entry.get("dirty", false)):
			continue
		var generation := int(entry.get("generation", 0))
		entry["baking"] = true
		lamp_shadow_cache[building] = entry
		var texture: ImageTexture = await rig.bake_static_lamp_mask(
			entry.get("center", Vector2.ZERO),
			float(entry.get("height_px", 180.0)),
			float(entry.get("range_px", 360.0)),
			LAMP_SHADOW_CACHE_TEXTURE_SIZE,
			building)
		if not is_instance_valid(building) \
				or not lamp_shadow_cache.has(building):
			_lamp_cache_baking = false
			return
		entry = lamp_shadow_cache[building]
		entry["baking"] = false
		if int(entry.get("generation", 0)) == generation:
			entry["dirty"] = false
			if texture != null:
				entry["texture"] = texture
			_schedule_world_lamp_lightmap_rebuild()
		else:
			entry["dirty"] = true
			_lamp_cache_queue.append(building)
		lamp_shadow_cache[building] = entry
		_lamp_cache_baking = false
		return
	_lamp_cache_baking = false


func _on_building_proxy_geometry_changed(building: Building) -> void:
	if building == null or not is_instance_valid(building):
		return
	_rebuild_proxies()
	_invalidate_lamp_shadow_caches_near(
		building.global_position + Vector2(building.footprint) * 16.0)


func _remove_lamp_cached_resources(building: Building) -> void:
	var overlay := lamp_ground_overlays.get(building) as Sprite2D
	if overlay != null and is_instance_valid(overlay):
		overlay.queue_free()
	lamp_ground_overlays.erase(building)
	lamp_shadow_cache.erase(building)
	_schedule_world_lamp_lightmap_rebuild()
	_lamp_realtime_alpha.erase(building)
	_lamp_selected_realtime.erase(building)
	var queue_index := _lamp_cache_queue.find(building)
	if queue_index >= 0:
		_lamp_cache_queue.remove_at(queue_index)


func _window_lamp_light_style() -> Dictionary:
	var lamp_data: Dictionary = DataRegistry.get_building("street_lamp")
	var lamp_config: Dictionary = lamp_data.get("street_lamp_lighting", {})
	return {
		"color": Color.from_string(
			str(lamp_config.get("color", "#ffd36a")),
			Color("#ffd36a")),
		"head_energy": float(lamp_config.get("glow_energy", 1.0))
			* float(lighting_tuning.get(
				"window_head_opacity",
				WINDOW_HEAD_OPACITY))
			* float(lighting_tuning.get(
				"window_head_brightness",
				WINDOW_HEAD_BRIGHTNESS)),
		"spill_range_px": maxf(
			float(lighting_tuning.get(
				"window_ground_range_px",
				34.0)),
			1.0),
		"spill_energy": float(lamp_config.get("player_energy", 2.6))
			* float(lighting_tuning.get(
				"window_ground_energy_ratio",
				0.02)),
		"spill_height_px": float(lamp_config.get("height_px", 44.0)),
	}


func _reset_cloud_shadow_tuning() -> void:
	var settings: Dictionary = WorldWeather.config.get("cloud_shadow", {})
	var ray_settings: Dictionary = WorldWeather.config.get("god_rays", {})
	var base_direct := float(settings.get("direct_strength", 0.82))
	var base_ambient := float(settings.get("ambient_strength", 0.42))
	cloud_shadow_tuning = {}
	for tier in ["small", "medium", "large"]:
		var spec := WorldWeather.weather_event_spec("cloud", tier)
		cloud_shadow_tuning["%s_coverage" % tier] = clampf(
			float(spec.get("cloud_coverage", 0.0)),
			0.0,
			1.0)
		cloud_shadow_tuning["%s_direct_strength" % tier] = clampf(
			base_direct * float(spec.get(
				"cloud_shadow_direct_scale",
				1.0)),
			0.0,
			1.0)
		cloud_shadow_tuning["%s_ambient_strength" % tier] = clampf(
			base_ambient * float(spec.get(
				"cloud_shadow_ambient_scale",
				1.0)),
			0.0,
			1.0)
	cloud_shadow_tuning["large_hole_size"] = maxf(
		float(settings.get("large_hole_size", 3.0)),
		0.25)
	cloud_shadow_tuning["large_hole_amount"] = clampf(
		float(settings.get("large_hole_amount", 1.0)),
		0.0,
		1.0)
	cloud_shadow_tuning["god_ray_energy"] = clampf(
		float(ray_settings.get("energy", 1.0)),
		0.0,
		2.0)


func set_cloud_shadow_tuning(key: String, value: float) -> void:
	if not cloud_shadow_tuning.has(key):
		push_warning("[SpringWorldLighting] 未知云影调参项：%s" % key)
		return
	var maximum := 3.0 if key == "large_hole_size" else (
		2.0 if key == "god_ray_energy" else 1.0)
	cloud_shadow_tuning[key] = clampf(value, 0.0, maximum)


func get_cloud_shadow_tuning() -> Dictionary:
	return cloud_shadow_tuning.duplicate(true)


func cloud_shadow_tuning_snapshot() -> Dictionary:
	return {
		"captured_at": Time.get_datetime_string_from_system(),
		"game_day": GameState.day,
		"game_time": GameClock.time_text(),
		"active_cloud_event": WorldWeather.get_active_weather_event("cloud"),
		"settings": get_cloud_shadow_tuning(),
		"effective": {
			"coverage": _cloud_shadow_coverage,
			"direct_strength": _cloud_shadow_direct_strength,
			"ambient_strength": _cloud_shadow_ambient_strength,
			"visual_strength": _cloud_shadow_strength,
			"god_ray_visibility": _god_ray_visibility,
			"god_ray_energy": _god_ray_effective_energy,
		},
	}


func _reset_lighting_tuning() -> void:
	var lamp_config: Dictionary = DataRegistry.get_building(
		"street_lamp").get("street_lamp_lighting", {})
	var lamp_range := maxf(float(lamp_config.get("range_px", 64.0)), 1.0)
	var defaults := {
		"window_head_opacity": WINDOW_HEAD_OPACITY,
		"window_head_brightness": WINDOW_HEAD_BRIGHTNESS,
		"window_ground_energy_ratio": 0.02,
		"window_ground_range_px": 34.0,
		"window_ground_attenuation_multiplier": 2.0,
		"window_ground_attenuation_curve": 2.0,
		"lamp_head_opacity": LAMP_HEAD_OPACITY,
		"lamp_head_brightness": LAMP_HEAD_BRIGHTNESS,
		"lamp_ground_energy_scale": 0.99,
		"lamp_ground_range_px": lamp_range,
		"lamp_ground_attenuation_multiplier": 2.0,
		"lamp_ground_falloff_power": 4.0,
		"lamp_ground_ellipse_height_ratio": 0.72,
	}
	var configured: Dictionary = config.get("lighting_tuning", {})
	for key in defaults.keys():
		if configured.has(key):
			defaults[key] = float(configured[key])
	lighting_tuning = defaults
	last_shadow_key = ""


func set_lighting_tuning(key: String, value: float) -> void:
	if not lighting_tuning.has(key):
		push_warning("[SpringWorldLighting] 未知光照调参项：%s" % key)
		return
	lighting_tuning[key] = maxf(value, 0.0)
	last_shadow_key = ""


func get_lighting_tuning() -> Dictionary:
	return lighting_tuning.duplicate(true)


func lighting_tuning_snapshot() -> Dictionary:
	var tuning := get_lighting_tuning()
	var lamp_config: Dictionary = DataRegistry.get_building(
		"street_lamp").get("street_lamp_lighting", {})
	var lamp_local_energy := float(lamp_config.get("player_energy", 2.6))
	return {
		"build_marker": "LIGHTING BUILD 2026-11-13-RGB-FOG-SUN-V3",
		"captured_at": Time.get_datetime_string_from_system(),
		"game_day": GameState.day,
		"game_time": GameClock.time_text(),
		"player_surface_disables": player_surface_disables_snapshot(),
		"moon": moon_visual_state_snapshot(),
		"settings": tuning,
		"derived": {
			"window_ground_energy": lamp_local_energy * float(
				tuning["window_ground_energy_ratio"]),
			"window_attenuation_range_px": float(
				tuning["window_ground_range_px"])
				* float(tuning["window_ground_attenuation_multiplier"]),
			"lamp_attenuation_range_px": float(
				tuning["lamp_ground_range_px"])
				* float(tuning["lamp_ground_attenuation_multiplier"]),
			"lamp_ellipse_width_height_ratio": 1.0 / maxf(
				float(tuning["lamp_ground_ellipse_height_ratio"]),
				0.001),
		},
	}


func _collect_window_light_candidates(
		hour: float,
		sun_energy: float,
		reference: Vector2) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var night_factor := 1.0 - smoothstep(0.03, 0.35, sun_energy)
	if night_factor <= 0.001:
		return result
	var window_light := _window_lamp_light_style()
	var light_color: Color = window_light["color"]
	var light_range := float(window_light["spill_range_px"])
	var light_height := float(window_light["spill_height_px"])
	var light_energy := float(window_light["spill_energy"])
	for building_key in portal_entries.keys():
		var building := building_key as Building
		if building == null or not is_instance_valid(building) \
				or not building.is_open_at(hour) \
				or not building.render_chunk_visible():
			continue
		var entry: Dictionary = portal_entries.get(building, {})
		var sprites: Array = entry.get("emission_sprites", [])
		var portals: Array = entry.get("emission_portals", [])
		for index in range(mini(sprites.size(), portals.size())):
			var window_sprite := sprites[index] as Sprite2D
			if window_sprite == null:
				continue
			var portal: Dictionary = portals[index]
			var leak_strength := maxf(
				float(portal.get("leak_strength", 1.0)),
				0.0)
			if leak_strength <= 0.001:
				continue
			var position := window_sprite.global_position
			var wall_foot_y := building.global_position.y \
				+ _rain_reflection_building_pivot_offset(building).y
			var camera_distance := reference.distance_to(position)
			result.append({
				"building": building,
				"distance": camera_distance,
				"camera_score": light_energy * leak_strength \
					/ (1.0 + camera_distance / 1800.0),
				"position": position,
				"height": light_height,
				"range": light_range,
				"attenuation_range": light_range * float(
					lighting_tuning.get(
						"window_ground_attenuation_multiplier",
						2.0)),
				"attenuation_power": 4.0,
				"attenuation_curve": float(lighting_tuning.get(
					"window_ground_attenuation_curve",
					2.0)),
				"ground_ellipse_aspect": 1.0,
				"color": light_color,
				"energy": night_factor * leak_strength * light_energy,
				"window_light": true,
				"window_owner_token": float(building.get_instance_id()),
				"window_cutoff_y": wall_foot_y,
				"window_cutoff_fade_px": WINDOW_GROUND_FOOT_FADE_PX,
			})
	return result


func _setup_window_effects(building: Building, layers: Dictionary) -> void:
	if portal_entries.has(building):
		return
	var portal_path := str(layers.get("portal_config", ""))
	if portal_path == "" or not FileAccess.file_exists(portal_path):
		return
	var document: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(portal_path))
	if document is not Dictionary:
		return
	var groups: Dictionary = document.get("interior_light_groups", {})
	var source_portals: Array = []
	for portal in document.get("portals", []):
		if str(portal.get("type", "")) not in ["window", "glass_door"]:
			continue
		if not groups.has(str(portal.get("interior_light_group", ""))):
			continue
		source_portals.append(portal)
	if source_portals.is_empty():
		return

	var emission_sprites: Array[Sprite2D] = []
	var emission_materials: Array[ShaderMaterial] = []
	var emission_portals: Array[Dictionary] = []
	var window_light := _window_lamp_light_style()
	var window_color: Color = window_light["color"]
	var window_energy_coefficient := float(window_light["head_energy"])
	if building.window_leak_root != null:
		for portal in source_portals:
			var strength := float(portal.get("leak_strength", 0.0))
			if strength <= 0.001:
				continue
			var sprite := Sprite2D.new()
			sprite.name = "WindowEmission_%s" % str(portal.get("id", "window"))
			sprite.texture = window_texture
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var center: Array = portal.get("marker_center_local", [0.0, 0.0])
			sprite.position = Vector2(float(center[0]), float(center[1]))
			var width := maxf(float(portal.get("width_px", 1.0)), 1.0)
			var height := maxf(float(portal.get("height_px", width)), 1.0)
			sprite.scale = Vector2(
				width / float(window_texture.get_width()),
				height / float(window_texture.get_height()))
			var material := ShaderMaterial.new()
			material.shader = WINDOW_EMISSION_SHADER
			material.set_shader_parameter(
				"emission_color", window_color)
			material.set_shader_parameter("emission_energy", 0.0)
			material.set_shader_parameter("edge_strength", 1.25)
			sprite.material = material
			sprite.visible = false
			building.window_leak_root.add_child(sprite)

			emission_sprites.append(sprite)
			emission_materials.append(material)
			emission_portals.append(portal)

	portal_entries[building] = {
		"portals": source_portals,
		"origin": layers.get("origin", [0, 0]),
		"emission_sprites": emission_sprites,
		"emission_materials": emission_materials,
		"emission_portals": emission_portals,
		"window_light_energy": window_energy_coefficient,
	}


func _update_window_effects(
		state: Dictionary,
		sun_screen: Vector3,
		hour: float) -> void:
	var sun_energy := float(state["sun_energy"])
	var night_factor := 1.0 - smoothstep(0.03, 0.35, sun_energy)
	var window_light_energy := float(
		_window_lamp_light_style()["head_energy"])
	for building_key in portal_entries.keys():
		var building := building_key as Building
		var entry: Dictionary = portal_entries.get(building, {})
		if building == null or not is_instance_valid(building) or entry.is_empty():
			continue
		if not building.render_chunk_visible():
			continue
		var is_open := building.is_open_at(hour)
		var emission_strength := night_factor * (1.0 if is_open else 0.0)
		var sprites: Array = entry.get("emission_sprites", [])
		var materials: Array = entry.get("emission_materials", [])
		var emission_portals: Array = entry.get("emission_portals", [])
		for index in range(mini(sprites.size(), materials.size())):
			var sprite := sprites[index] as Sprite2D
			var material := materials[index] as ShaderMaterial
			if sprite == null or material == null:
				continue
			var portal: Dictionary = emission_portals[index]
			var energy := emission_strength * float(
				portal.get("leak_strength", 1.0))
			material.set_shader_parameter(
				"emission_energy", energy * window_light_energy)
			sprite.visible = energy > 0.005



func _update_lamp_state(
		hour: float,
		sun_energy: float = -1.0,
		delta: float = -1.0,
		light_state: Dictionary = {}) -> Dictionary:
	var state := light_state if not light_state.is_empty() \
		else _sample_light_state(hour)
	if sun_energy < 0.0:
		sun_energy = float(state.get("sun_energy", 0.0))
	var actor_shadow_daylight := _actor_shadow_daylight_for_state(state)
	_actor_shadow_depth_scale = lerpf(
		ACTOR_SHADOW_NIGHT_DEPTH_SCALE,
		ACTOR_SHADOW_DAY_DEPTH_SCALE,
		actor_shadow_daylight)
	_actor_shadow_alpha_cap = lerpf(
		ACTOR_SHADOW_NIGHT_ALPHA_CAP,
		ACTOR_SHADOW_DAY_ALPHA_CAP,
		actor_shadow_daylight)
	var default_lamp: Dictionary = config.get("lamp", {})
	var reference: Vector2 = camera.get_screen_center_position() \
		if camera != null \
		else world.player_avatar.global_position
	var viewport_rect := _lamp_viewport_world_rect()
	var candidates: Array[Dictionary] = []
	_lamp_spatial_candidates.clear()
	var static_lamp_energy := 0.0
	var static_lamp_color := Color.from_string(
		str(default_lamp.get("color", "#ffd072")),
		Color(1.0, 0.82, 0.42))
	var visible_lamp_buildings: Dictionary = {}
	for building in _street_lamps:
		if building == null or not is_instance_valid(building):
			continue
		_ensure_lamp_glow(building)
		var lamp_config: Dictionary = building.data.get(
			"street_lamp_lighting", {})
		var energy := float(building.lamp_energy_at(hour))
		if energy > static_lamp_energy:
			static_lamp_energy = energy
			static_lamp_color = Color.from_string(
				str(lamp_config.get("color", "#ffd36a")),
				Color(1.0, 0.82, 0.42))
		var center: Vector2 = building.global_position + Vector2(
			building.footprint.x * 32.0 * 0.5,
			building.footprint.y * 32.0 * 0.5)
		var glow := lamp_glows.get(building) as Sprite2D
		if glow != null:
			var glow_color := Color.from_string(
				str(lamp_config.get("color", "#ffd36a")),
				Color(1.0, 0.82, 0.42))
			var glow_material := glow.material as ShaderMaterial
			if glow_material != null:
				glow_material.set_shader_parameter(
					"glow_color", glow_color)
				glow_material.set_shader_parameter(
					"opacity",
					energy
						* float(lamp_config.get("glow_energy", 0.8))
						* float(lighting_tuning.get(
							"lamp_head_opacity",
							LAMP_HEAD_OPACITY)))
				glow_material.set_shader_parameter(
					"brightness",
					float(lighting_tuning.get(
						"lamp_head_brightness",
						LAMP_HEAD_BRIGHTNESS)))
		var in_range := viewport_rect.has_point(center)
		if glow != null:
			glow.visible = in_range and energy > 0.002
		var overlay := lamp_ground_overlays.get(building) as Sprite2D
		if overlay != null:
			overlay.visible = false
		if not in_range or energy <= 0.002:
			_lamp_realtime_alpha.erase(building)
			continue
		visible_lamp_buildings[building] = true
		var light_color := Color.from_string(
			str(lamp_config.get("color", "#ffd36a")),
			Color(1.0, 0.82, 0.42))
		var light_range := maxf(float(lighting_tuning.get(
			"lamp_ground_range_px",
			lamp_config.get(
				"range_px",
				default_lamp.get("range_px", 260.0)))), 1.0)
		var attenuation_range := light_range * float(lighting_tuning.get(
			"lamp_ground_attenuation_multiplier", 2.0))
		var shadow_range := float(lamp_config.get(
			"shadow_range_px",
			default_lamp.get("shadow_range_px", 360.0)))
		var camera_distance := reference.distance_to(center)
		var lamp_cull_mask := LIGHT_LAYER_ALL_MASK
		var candidate := {
			"building": building,
			"distance": camera_distance,
			"camera_score": energy / (1.0 + camera_distance / 1200.0),
			"position": center,
			"height": float(lamp_config.get(
				"height_px",
				default_lamp.get("head_height_px", 58.0))),
			"range": light_range,
			"attenuation_range": attenuation_range,
			"attenuation_power": float(lighting_tuning.get(
				"lamp_ground_falloff_power", 4.0)),
			"attenuation_curve": 0.0,
			"ground_ellipse_aspect": 1.0 / maxf(
				float(lighting_tuning.get(
					"lamp_ground_ellipse_height_ratio",
					1.0 / sqrt(2.0))),
				0.05),
			"color": light_color,
			"energy": energy
				* float(lamp_config.get("player_energy", 2.6))
				* float(lighting_tuning.get(
					"lamp_ground_energy_scale", 1.0)),
			"lamp_energy": energy,
			"shadow_height": float(lamp_config.get(
				"shadow_light_height_px",
				default_lamp.get("shadow_light_height_px", 180.0))),
			"shadow_range": shadow_range,
			"lamp_proxy_cull_mask": lamp_cull_mask,
			# Match the visible real-time ground pool. Shadow range only
			# controls occluder bake coverage, not the additive light footprint.
			"overlay_extent_px": maxf(
				attenuation_range * 2.0,
				64.0),
		}
		candidates.append(candidate)
		var spatial_cell := Vector2i(
			floori(center.x / LAMP_SPATIAL_CELL_PX),
			floori(center.y / LAMP_SPATIAL_CELL_PX))
		var spatial_lights: Array = _lamp_spatial_candidates.get(
			spatial_cell,
			[])
		spatial_lights.append(candidate)
		_lamp_spatial_candidates[spatial_cell] = spatial_lights
		var cache_entry := _ensure_lamp_shadow_cache_entry(
			building,
			candidate)
	_world_lamp_lightmap_color = static_lamp_color.lerp(
		Color("#4fa83c"),
		LAMP_CACHED_GREEN_MIX)
	_world_lamp_lightmap_energy = static_lamp_energy
	for building_key in _lamp_realtime_alpha.keys():
		if not visible_lamp_buildings.has(building_key):
			_lamp_realtime_alpha.erase(building_key)
	_lamp_selected_realtime.clear()
	_lamp_realtime_alpha.clear()
	var player_avatar = world.get("player_avatar")
	var player_controlled := player_avatar != null \
		and is_instance_valid(player_avatar) \
		and bool(player_avatar.get("controlled"))
	var player_foot := _player_foot_position() if player_controlled \
		else Vector2.ZERO
	if player_controlled:
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			var a_position: Vector2 = a["position"]
			var b_position: Vector2 = b["position"]
			return player_foot.distance_squared_to(a_position) \
				< player_foot.distance_squared_to(b_position))
	else:
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["camera_score"]) > float(b["camera_score"]))
	if sun_energy < 0.0:
		sun_energy = float(state.get("sun_energy", 0.0))
	var window_candidates := _collect_window_light_candidates(
		hour,
		sun_energy,
		reference)
	window_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["distance"]) < float(b["distance"]))
	var ground_lights: Array[Dictionary] = []
	for window_candidate in window_candidates:
		if ground_lights.size() >= mini(16, MAX_LOCAL_LIGHTS):
			break
		if not viewport_rect.has_point(window_candidate["position"]):
			continue
		ground_lights.append(window_candidate)
	var street_budget := maxi(0, MAX_LOCAL_LIGHTS - ground_lights.size())
	var street_count := mini(candidates.size(), street_budget)
	var surface_lights: Array[Dictionary] = []
	for index in range(street_count):
		surface_lights.append(candidates[index])
	surface_lights.append_array(ground_lights)
	var shadow_limit := _lamp_realtime_shadow_limit()
	var shadow_count := mini(street_count, shadow_limit)
	if surface_lights.is_empty():
		return {
			"active": static_lamp_energy > 0.002 or not candidates.is_empty(),
			"lights": [],
			"ground_lights": [],
			"shadow_count": 0,
			"position": Vector2.ZERO,
			"energy": 0.0,
			"color": static_lamp_color,
			"height": float(default_lamp.get("head_height_px", 58.0)),
			"range": float(default_lamp.get("range_px", 260.0)),
			"shadow_height": float(
				default_lamp.get("shadow_light_height_px", 180.0)),
			"shadow_range": float(
				default_lamp.get("shadow_range_px", 360.0)),
			"shadow_strength": float(
				default_lamp.get("shadow_strength", 0.88)),
			"shadow_limit": 0,
			"static_lamp_energy": static_lamp_energy,
			"static_lamp_color": static_lamp_color,
			"lamp_candidate_count": candidates.size(),
			"player_shadow_priority": player_controlled,
		}
	var primary: Dictionary = surface_lights[0]
	return {
		"active": true,
		"lights": surface_lights,
		"ground_lights": ground_lights,
		"shadow_count": shadow_count,
		"position": primary["position"],
		"energy": primary["energy"],
		"color": primary["color"],
		"height": primary["height"],
		"range": primary["range"],
		"shadow_height": float(primary.get(
			"shadow_height",
			default_lamp.get("shadow_light_height_px", 180.0))),
		"shadow_range": float(primary.get(
			"shadow_range", default_lamp.get("shadow_range_px", 360.0))),
		"shadow_strength": float(
			default_lamp.get("shadow_strength", 0.88)),
		"shadow_limit": shadow_limit,
		"static_lamp_energy": static_lamp_energy,
		"static_lamp_color": static_lamp_color,
		"lamp_candidate_count": candidates.size(),
		"player_shadow_priority": player_controlled,
	}


func _lamp_viewport_world_rect() -> Rect2:
	if camera == null:
		return Rect2(Vector2(-INF, -INF), Vector2(INF, INF))
	var viewport_size := Vector2(get_viewport().get_visible_rect().size)
	var visible_size := viewport_size / Vector2(
		maxf(camera.zoom.x, 0.001),
		maxf(camera.zoom.y, 0.001))
	var center := camera.get_screen_center_position()
	return Rect2(
		center - visible_size * 0.5,
		visible_size).grow(
			float(LAMP_VIEWPORT_CULL_MARGIN_CELLS * World.CELL))


func _lamp_realtime_shadow_limit() -> int:
	if camera == null:
		return LAMP_REALTIME_SHADOW_MIN
	var minimum_zoom := float(camera.get("min_zoom"))
	var maximum_zoom := float(camera.get("max_zoom"))
	if maximum_zoom <= minimum_zoom:
		return LAMP_REALTIME_SHADOW_MAX
	var zoom_t := clampf(
		(camera.zoom.x - minimum_zoom)
			/ (maximum_zoom - minimum_zoom),
		0.0,
		1.0)
	return roundi(lerpf(
		float(LAMP_REALTIME_SHADOW_MAX),
		float(LAMP_REALTIME_SHADOW_MIN),
		zoom_t))


func _lamp_overlay_ambient_tint(state: Dictionary) -> Color:
	var sky: Color = state.get("sky_color", Color.WHITE)
	var bounce: Color = state.get("bounce_color", Color.WHITE)
	var sun: Color = state.get("sun_color", Color.WHITE)
	var tint := Color.WHITE.lerp(
		sky.lerp(bounce, 0.42),
		0.12).lerp(sun, 0.05)
	var energy := clampf(
		0.82
			+ float(state.get("sky_energy", 0.0)) * 0.12
			+ float(state.get("sun_energy", 0.0)) * 0.06,
		0.80,
		1.0)
	return Color(tint.r * energy, tint.g * energy, tint.b * energy, 1.0)


func _update_lamp_ground_overlay(
		building: Building,
		candidate: Dictionary,
		cache_entry: Dictionary,
		ambient_tint: Color,
		realtime_fade: float) -> void:
	var overlay := _ensure_lamp_ground_overlay(building)
	if overlay == null:
		return
	var extent := maxf(float(candidate.get("overlay_extent_px", 512.0)), 64.0)
	var ellipse_ratio := 1.0 / maxf(
		float(candidate.get("ground_ellipse_aspect", 1.0)),
		0.05)
	overlay.position = candidate.get("position", Vector2.ZERO)
	overlay.scale = Vector2(
		extent / 128.0,
		extent * ellipse_ratio / 128.0)
	overlay.visible = true
	var material := overlay.material as ShaderMaterial
	if material == null:
		return
	var mask_texture := cache_entry.get("texture") as Texture2D
	material.set_shader_parameter(
		"static_shadow_mask",
		mask_texture if mask_texture != null else neutral_occlusion)
	material.set_shader_parameter(
		"use_static_shadow",
		mask_texture != null)
	material.set_shader_parameter(
		"lamp_color",
		(candidate.get("color", Color.WHITE) as Color).lerp(
			Color("#4fa83c"), LAMP_CACHED_GREEN_MIX))
	material.set_shader_parameter("ambient_tint", ambient_tint)
	material.set_shader_parameter(
		"light_energy",
		float(candidate.get("energy", 0.0)))
	material.set_shader_parameter("realtime_fade", realtime_fade)
	material.set_shader_parameter(
		"falloff_power",
		float(candidate.get("attenuation_power", 4.0)))
	material.set_shader_parameter(
		"overlay_strength",
		float(lighting_tuning.get(
			"lamp_cached_overlay_strength",
			WORLD_LAMP_LIGHTMAP_STRENGTH)))
	material.set_shader_parameter(
		"shadow_strength",
		float(lighting_tuning.get(
			"lamp_cached_shadow_strength", 0.9)))
	material.set_shader_parameter(
		"ground_energy_scale",
		float(lighting_tuning.get(
			"lamp_cached_ground_energy_scale",
			LAMP_CACHED_GROUND_ENERGY_SCALE)))


func _update_lamp_state_legacy(
		hour: float,
		sun_energy: float = -1.0) -> Dictionary:
	var candidates: Array[Dictionary] = []
	var default_lamp: Dictionary = config.get("lamp", {})
	var reference: Vector2 = camera.global_position if camera != null \
		else world.player_avatar.global_position
	if sun_energy < 0.0:
		sun_energy = float(_sample_light_state(hour)["sun_energy"])
	for building in world.buildings:
		if building == null or not is_instance_valid(building):
			continue
		if str(building.data.get("lighting_kind", "")) != "street_lamp":
			continue
		_ensure_lamp_glow(building)
		var lamp_config: Dictionary = building.data.get(
			"street_lamp_lighting", {})
		var energy := float(building.lamp_energy_at(hour))
		var glow := lamp_glows.get(building) as Sprite2D
		if glow != null:
			var color := Color.from_string(
				str(lamp_config.get("color", "#ffd36a")),
				Color(1.0, 0.82, 0.42))
			var glow_material := glow.material as ShaderMaterial
			if glow_material != null:
				glow_material.set_shader_parameter("glow_color", color)
				glow_material.set_shader_parameter(
					"opacity",
					energy
						* float(lamp_config.get("glow_energy", 0.8))
						* float(lighting_tuning.get(
							"lamp_head_opacity",
							LAMP_HEAD_OPACITY)))
				glow_material.set_shader_parameter(
					"brightness",
					float(lighting_tuning.get(
						"lamp_head_brightness",
						LAMP_HEAD_BRIGHTNESS)))
			glow.visible = energy > 0.002
		if energy <= 0.002:
			continue
		var center: Vector2 = building.global_position + Vector2(
			building.footprint.x * 32.0 * 0.5,
			building.footprint.y * 32.0 * 0.5)
		var light_color := Color.from_string(
			str(lamp_config.get("color", "#ffd36a")),
			Color(1.0, 0.82, 0.42))
		var light_range := float(lamp_config.get(
			"range_px", default_lamp.get("range_px", 260.0)))
		light_range = maxf(float(lighting_tuning.get(
			"lamp_ground_range_px",
			light_range)), 1.0)
		var camera_distance := sqrt(reference.distance_squared_to(center))
		var lamp_cull_mask := LIGHT_LAYER_ALL_MASK
		candidates.append({
			"building": building,
			"distance": camera_distance,
			"camera_score": energy / (1.0 + camera_distance / 1800.0),
			"position": center,
			"height": float(lamp_config.get(
				"height_px",
				default_lamp.get("head_height_px", 58.0))),
			"range": light_range,
			"attenuation_range": light_range * float(
				lighting_tuning.get(
					"lamp_ground_attenuation_multiplier",
					2.0)),
			"attenuation_power": float(lighting_tuning.get(
				"lamp_ground_falloff_power",
				4.0)),
			"attenuation_curve": 0.0,
			"ground_ellipse_aspect": 1.0 / maxf(
				float(lighting_tuning.get(
					"lamp_ground_ellipse_height_ratio",
					1.0 / sqrt(2.0))),
				0.05),
			"color": light_color,
			"energy": energy
				* float(lamp_config.get("player_energy", 2.6))
				* float(lighting_tuning.get(
					"lamp_ground_energy_scale",
					1.0)),
			"shadow_height": float(lamp_config.get(
				"shadow_light_height_px",
				default_lamp.get("shadow_light_height_px", 180.0))),
			"shadow_range": float(lamp_config.get(
				"shadow_range_px",
				default_lamp.get("shadow_range_px", 360.0))),
			"lamp_proxy_cull_mask": lamp_cull_mask,
		})
	candidates.append_array(_collect_window_light_candidates(
		hour,
		sun_energy,
		reference))
	var local_candidates := candidates.duplicate()
	local_candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["distance"]) < float(b["distance"]))
	if local_candidates.is_empty():
		zone_shadow_history.clear()
		global_shadow_history.clear()
		return {
			"active": false,
			"lights": [],
			"shadow_count": 0,
			"position": Vector2.ZERO,
			"energy": 0.0,
			"color": Color.from_string(
				str(default_lamp.get("color", "#ffd072")),
				Color(1.0, 0.82, 0.42)),
			"height": float(default_lamp.get("head_height_px", 58.0)),
			"range": float(default_lamp.get("range_px", 260.0)),
			"shadow_height": float(
				default_lamp.get("shadow_light_height_px", 180.0)),
			"shadow_range": float(
				default_lamp.get("shadow_range_px", 360.0)),
			"shadow_strength": float(
				default_lamp.get("shadow_strength", 0.88)),
		}
	var zone_candidates: Dictionary = {}
	var zone_pixels := float(SHADOW_REGION_CELLS * 32)
	for candidate in candidates:
		if bool(candidate.get("window_light", false)):
			continue
		var position: Vector2 = candidate["position"]
		var radius := float(candidate["range"])
		var min_zone := Vector2i(
			floori((position.x - radius) / zone_pixels),
			floori((position.y - radius) / zone_pixels))
		var max_zone := Vector2i(
			floori((position.x + radius) / zone_pixels),
			floori((position.y + radius) / zone_pixels))
		for zone_y in range(min_zone.y, max_zone.y + 1):
			for zone_x in range(min_zone.x, max_zone.x + 1):
				var zone := Vector2i(zone_x, zone_y)
				var zone_rect := Rect2(
					Vector2(zone) * zone_pixels,
					Vector2(zone_pixels, zone_pixels))
				var nearest := Vector2(
					clampf(position.x, zone_rect.position.x, zone_rect.end.x),
					clampf(position.y, zone_rect.position.y, zone_rect.end.y))
				var zone_distance := position.distance_to(nearest)
				if zone_distance > radius:
					continue
				var zone_light: Dictionary = candidate.duplicate()
				zone_light["zone"] = zone
				zone_light["zone_score"] = (
					float(candidate["energy"])
					* pow(1.0 - zone_distance / maxf(radius, 1.0), 1.4)
					* (1.0 / (1.0 + float(candidate["distance"]) / 1800.0)))
				if not zone_candidates.has(zone):
					zone_candidates[zone] = []
				(zone_candidates[zone] as Array).append(zone_light)
	var shadow_eligible: Array[Dictionary] = []
	var unique_eligible: Dictionary = {}
	for zone in zone_candidates.keys():
		var zone_lights: Array = zone_candidates[zone]
		zone_lights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["zone_score"]) > float(b["zone_score"]))
		var selected: Array[Dictionary] = []
		for index in range(mini(
				zone_lights.size(),
				SHADOW_LIGHTS_PER_REGION)):
			selected.append(zone_lights[index])
		# Keep an incumbent unless a new light is at least 20% stronger.
		var previous: Array = zone_shadow_history.get(zone, [])
		for previous_building in previous:
			if previous_building == null or not is_instance_valid(previous_building):
				continue
			var previous_light: Dictionary = {}
			for light in zone_lights:
				if light["building"] == previous_building:
					previous_light = light
					break
			if previous_light.is_empty():
				continue
			var already_selected := false
			var weakest_index := -1
			var weakest_score := INF
			for index in range(selected.size()):
				if selected[index]["building"] == previous_building:
					already_selected = true
					break
				var score := float(selected[index]["zone_score"])
				if score < weakest_score:
					weakest_score = score
					weakest_index = index
			if already_selected or weakest_index < 0:
				continue
			if float(previous_light["zone_score"]) >= weakest_score * 0.8:
				selected[weakest_index] = previous_light
		selected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["zone_score"]) > float(b["zone_score"]))
		var selected_buildings: Array[Building] = []
		for light in selected:
			var building := light["building"] as Building
			selected_buildings.append(building)
			if not unique_eligible.has(building) \
					or float(light["zone_score"]) > float(
						(unique_eligible[building] as Dictionary)["zone_score"]):
				unique_eligible[building] = light
		zone_shadow_history[zone] = selected_buildings
	for eligible_light in unique_eligible.values():
		shadow_eligible.append(eligible_light)
	shadow_eligible.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["camera_score"]) > float(b["camera_score"]))
	var shadow_lights: Array[Dictionary] = []
	for index in range(mini(shadow_eligible.size(), MAX_SHADOW_LIGHTS)):
		shadow_lights.append(shadow_eligible[index])
	for previous_building in global_shadow_history:
		if previous_building == null or not is_instance_valid(previous_building):
			continue
		var previous_index := -1
		var previous_light: Dictionary = {}
		for index in range(shadow_eligible.size()):
			if shadow_eligible[index]["building"] == previous_building:
				previous_index = index
				previous_light = shadow_eligible[index]
				break
		if previous_light.is_empty():
			continue
		var already_selected := false
		var weakest_index := -1
		var weakest_score := INF
		for index in range(shadow_lights.size()):
			if shadow_lights[index]["building"] == previous_building:
				already_selected = true
				break
			var score := float(shadow_lights[index]["camera_score"])
			if score < weakest_score:
				weakest_score = score
				weakest_index = index
		if already_selected or weakest_index < 0:
			continue
		if float(previous_light["camera_score"]) >= weakest_score * 0.85:
			shadow_lights[weakest_index] = previous_light
	shadow_lights.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["camera_score"]) > float(b["camera_score"]))
	global_shadow_history.clear()
	for light in shadow_lights:
		global_shadow_history.append(light["building"])
	var shadow_buildings: Dictionary = {}
	for light in shadow_lights:
		shadow_buildings[light["building"]] = true
	var active_lights: Array[Dictionary] = shadow_lights.duplicate()
	for candidate in local_candidates:
		if active_lights.size() >= MAX_LOCAL_LIGHTS:
			break
		if shadow_buildings.has(candidate["building"]):
			continue
		active_lights.append(candidate)
	if active_lights.is_empty():
		return {
			"active": false,
			"lights": active_lights,
			"shadow_count": 0,
			"position": Vector2.ZERO,
			"energy": 0.0,
			"color": Color.from_string(
				str(default_lamp.get("color", "#ffd072")),
				Color(1.0, 0.82, 0.42)),
			"height": float(default_lamp.get("head_height_px", 58.0)),
			"range": float(default_lamp.get("range_px", 260.0)),
			"shadow_height": float(
				default_lamp.get("shadow_light_height_px", 180.0)),
			"shadow_range": float(
				default_lamp.get("shadow_range_px", 360.0)),
			"shadow_strength": float(
				default_lamp.get("shadow_strength", 0.88)),
		}
	var primary: Dictionary = active_lights[0]
	return {
		"active": true,
		"lights": active_lights,
		"shadow_count": shadow_lights.size(),
		"position": primary["position"],
		"energy": primary["energy"],
		"color": primary["color"],
		"height": primary["height"],
		"range": primary["range"],
		"shadow_height": float(primary.get(
			"shadow_height",
			default_lamp.get("shadow_light_height_px", 180.0))),
		"shadow_range": float(primary.get(
			"shadow_range",
			default_lamp.get("shadow_range_px", 360.0))),
		"shadow_strength": float(
			default_lamp.get("shadow_strength", 0.88)),
	}


func _update_surface_parameters(
		state: Dictionary,
		sun_screen: Vector3,
		lamp_state: Dictionary,
		delta: float,
		hour: float,
		force: bool = false) -> void:
	_surface_parameter_elapsed += maxf(delta, 0.0)
	var update_hz := _surface_update_hz_for_zoom()
	var update_interval := 1.0 / maxf(update_hz, 1.0)
	if not force and _surface_parameter_elapsed < update_interval:
		return
	var accumulated_delta := _surface_parameter_elapsed
	_surface_parameter_elapsed = 0.0
	_force_surface_material_update = force
	_grass_noise_shadow_time += _fog_time_delta(accumulated_delta)
	_water_time += _fog_time_delta(accumulated_delta)
	var viewport_size := Vector2(get_viewport().get_visible_rect().size)
	for material in ground_materials:
		if material == null or not is_instance_valid(material):
			continue
		_profile_ground_material_total += 1
		if not _should_update_surface_material(material):
			continue
		_profile_ground_material_updates += 1
		_set_material_parameters(
			material,
			state,
			sun_screen,
			lamp_state,
			viewport_size,
			hour,
			true)
		_set_rain_material_parameters(material)
		_set_buildable_water_parameters(material)
	var surface_candidates: Array[ShaderMaterial] = []
	for material in surface_materials:
		if material == null or not is_instance_valid(material):
			continue
		_profile_surface_material_total += 1
		if not _should_update_surface_material(material):
			continue
		surface_candidates.append(material)
	var update_count := surface_candidates.size()
	if not force and update_count > SURFACE_MATERIAL_UPDATE_BUDGET:
		update_count = SURFACE_MATERIAL_UPDATE_BUDGET
	if update_count > 0:
		var start_index := _surface_material_update_cursor \
			% surface_candidates.size()
		for offset in range(update_count):
			var candidate_index := (
				start_index + offset) % surface_candidates.size()
			var material := surface_candidates[candidate_index]
			_profile_surface_material_updates += 1
			_update_surface_material_parameters(
				material,
				state,
				sun_screen,
				lamp_state,
				viewport_size,
				hour)
		_surface_material_update_cursor = (
			start_index + update_count) % surface_candidates.size()
	for actor_material in actor_world_light_materials:
		if actor_material == null:
			continue
		_update_actor_world_light_parameters(
			actor_material, state, sun_screen)
	for actor_entry_value in actor_world_light_actor_entries.values():
		var actor_entry: Dictionary = actor_entry_value
		var actor_material := actor_entry.get(
			"material") as ShaderMaterial
		if actor_material == null:
			continue
		_update_actor_world_light_parameters(
			actor_material, state, sun_screen)
	_update_interior_lighting(state)
	_update_season_grade(state)
	_force_surface_material_update = false


func _update_actor_world_light_parameters(
		material: ShaderMaterial,
		state: Dictionary,
		sun_screen: Vector3) -> void:
	# 与 spring_surface 玩家材质使用同一套环境光参数。
	_set_cached_shader_parameter(
		material,
		"sun_shadow_texture",
		rig.get_sun_texture() if rig != null else flat_black)
	_set_cached_shader_parameter(
		material,
		"detail_sun_shadow_texture",
		rig.get_detail_sun_texture() if rig != null else flat_black)
	_set_cached_shader_parameter(
		material,
		"shadow_alpha",
		float(state.get(
			"direct_shadow_alpha",
			state.get("shadow_alpha", 1.0))))
	_apply_cloud_shadow_parameters(material)
	_set_cached_shader_parameter(material, "sun_direction", sun_screen)
	_set_cached_shader_parameter(
		material,
		"sun_color",
		state.get("direct_color", state["sun_color"]))
	_set_cached_shader_parameter(
		material,
		"sun_energy",
		float(state.get("direct_energy", state["sun_energy"])))
	_set_cached_shader_parameter(
		material,
		"sky_color",
		state.get("sky_color", Color.WHITE))
	_set_cached_shader_parameter(
		material,
		"sky_energy",
		float(state.get("sky_energy", 0.0)))
	_set_cached_shader_parameter(
		material,
		"bounce_color",
		state.get("bounce_color", Color("#57C49A")))
	_set_cached_shader_parameter(
		material,
		"bounce_energy",
		float(state.get("bounce_energy", 0.16)))
	_set_cached_shader_parameter(
		material,
		"exposure",
		float(state.get("exposure", 1.0)))
	_apply_world_lamp_lightmap_parameters(material)


func _surface_update_hz_for_zoom() -> float:
	if camera == null:
		return SURFACE_PARAMETER_UPDATE_HZ
	var zoom_t := clampf(
		(SURFACE_PARAMETER_FULL_ZOOM - camera.zoom.y)
			/ maxf(
				SURFACE_PARAMETER_FULL_ZOOM
					- SURFACE_PARAMETER_LOWEST_ZOOM,
				0.001),
		0.0,
		1.0)
	return lerpf(
		SURFACE_PARAMETER_UPDATE_HZ,
		SURFACE_PARAMETER_MIN_HZ,
		zoom_t)


func _shadow_refresh_hz_for_zoom() -> float:
	if camera == null:
		return SHADOW_REFRESH_MAX_HZ
	var zoom_t := clampf(
		(SURFACE_PARAMETER_FULL_ZOOM - camera.zoom.y)
			/ maxf(
				SURFACE_PARAMETER_FULL_ZOOM
					- SURFACE_PARAMETER_LOWEST_ZOOM,
				0.001),
		0.0,
		1.0)
	return lerpf(
		SHADOW_REFRESH_MAX_HZ,
		SHADOW_REFRESH_MIN_HZ,
		zoom_t)


func _update_surface_material_parameters(
		material: ShaderMaterial,
		state: Dictionary,
		sun_screen: Vector3,
		lamp_state: Dictionary,
		viewport_size: Vector2,
		hour: float) -> void:
	var material_meta: Dictionary = surface_meta.get(material, {})
	var world_lamp_only := bool(material_meta.get(
		"use_world_lamp_lightmap",
		false))
	_set_material_parameters(
		material,
		state,
		sun_screen,
		lamp_state,
		viewport_size,
		hour,
		world_lamp_only)
	_set_cached_shader_parameter(
		material,
		"sun_screen_direction",
		sun_screen)
	_set_cached_shader_parameter(
		material,
		"camera_zoom",
		camera.zoom if camera != null else Vector2.ONE)
	_set_cached_shader_parameter(
		material,
		"viewport_size_px",
		viewport_size)
	_update_wall_shadow_parameters(material)
	if bool(material_meta.get("foliage_wind", false)):
		var wind_base_strength := float(material_meta.get(
			"foliage_wind_base_strength_px",
			4.4))
		_set_cached_shader_parameter(
			material,
			"foliage_wind_strength_px",
			wind_base_strength * WindField.effective_multiplier())
		_set_cached_shader_parameter(
			material,
			"foliage_wind_direction",
			WindField.direction.normalized())
		_set_cached_shader_parameter(
			material,
			"foliage_wind_speed",
			WindField.speed)
		_set_cached_shader_parameter(
			material,
			"foliage_wind_gust_speed",
			WindField.gust_speed)
		_set_cached_shader_parameter(
			material,
			"foliage_wind_wavelength_px",
			WindField.wavelength_px)
		_set_cached_shader_parameter(
			material,
			"foliage_wind_time",
			WindField.wind_time_seconds())


func _should_update_surface_material(material: ShaderMaterial) -> bool:
	if _force_surface_material_update:
		return true
	var meta: Dictionary = surface_meta.get(material, {})
	var building_value: Variant = meta.get("building", null)
	if building_value is Building:
		var building := building_value as Building
		if is_instance_valid(building) \
				and not building.render_chunk_visible():
			return false
	var canvas := meta.get("render_canvas") as CanvasItem
	if canvas != null and is_instance_valid(canvas) \
			and not canvas.is_visible_in_tree():
		return false
	return true


func _update_season_grade(state: Dictionary) -> void:
	if post_material == null:
		return
	var sky_color: Color = state.get("sky_color", Color.WHITE)
	var sun_color: Color = state.get("sun_color", Color.WHITE)
	var bounce_color: Color = state.get("bounce_color", Color.WHITE)
	var sky_energy := clampf(float(state.get("sky_energy", 0.0)), 0.0, 1.0)
	var sun_energy := clampf(float(state.get("sun_energy", 0.0)), 0.0, 1.0)
	var bounce_energy := clampf(
		float(state.get("bounce_energy", 0.0)),
		0.0,
		1.0)
	var daylight := smoothstep(0.02, 0.18, sky_energy)
	var grade_color := sky_color.lerp(bounce_color, 0.60).lerp(
		sun_color,
		0.18)
	var grade_strength := clampf(
		sky_energy * 0.35 + bounce_energy * 0.25,
		0.12,
		0.45) * daylight
	var tint := Color.WHITE.lerp(grade_color, grade_strength)
	tint.a = 1.0
	var sun_response := smoothstep(0.02, 0.98, sun_energy)
	var season_saturation := clampf(
		float(state.get("grade_saturation", 1.0)),
		0.0,
		1.5)
	post_material.set_shader_parameter("tint", tint)
	post_material.set_shader_parameter(
		"contrast",
		0.98 + daylight * (
			0.05 + sun_response * 0.12 + sky_energy * 0.035))
	post_material.set_shader_parameter(
		"saturation",
		(0.98 + daylight * (
			0.08 + sun_response * 0.14 + bounce_energy * 0.10))
			* season_saturation)


func _update_wall_shadow_parameters(material: ShaderMaterial) -> void:
	var meta: Dictionary = surface_meta.get(material, {})
	if meta.is_empty():
		return
	var building_variant: Variant = meta.get("building")
	if not is_instance_valid(building_variant):
		return
	var building := building_variant as Building
	if building == null:
		return
	var is_building_surface := bool(
		meta.get("is_building_surface", false))
	_set_cached_shader_parameter(
		material,
		"ignore_self_projected_shadow",
		is_building_surface)
	_set_cached_shader_parameter(
		material,
		"apply_wall_facing_gate",
		bool(meta.get("apply_wall_facing_gate", false)))
	var is_wall := bool(meta.get("is_wall", false))
	_set_cached_shader_parameter(
		material,
		"apply_wall_shadow_projection",
		is_wall)
	if is_wall and building.wall_texture != null:
		_set_cached_shader_parameter(
			material,
			"wall_shadow_rect_uv",
			_wall_shadow_rect_uv(building))
	if is_building_surface:
		_set_cached_shader_parameter(
			material,
			"self_shadow_world_rect",
			_building_shadow_world_rect(building))


func _wall_shadow_rect_uv(building: Building) -> Vector4:
	var layers: Dictionary = building.data.get("sprite_layers", {})
	var canvas_array: Array = layers.get("canvas", [256.0, 256.0])
	var canvas := Vector2(
		float(canvas_array[0]) if canvas_array.size() > 0 else 256.0,
		float(canvas_array[1]) if canvas_array.size() > 1 else 256.0)
	var region_array: Array = layers.get(
		"wall_region_px",
		[0.0, 0.0, canvas.x, canvas.y])
	var region := Rect2(
		float(region_array[0]) if region_array.size() > 0 else 0.0,
		float(region_array[1]) if region_array.size() > 1 else 0.0,
		float(region_array[2]) if region_array.size() > 2 else canvas.x,
		float(region_array[3]) if region_array.size() > 3 else canvas.y)
	var canvas_transform := get_viewport().get_canvas_transform()
	var top_left := canvas_transform * building.wall_texture.to_global(
		region.position)
	var bottom_right := canvas_transform * building.wall_texture.to_global(
		region.end)
	var viewport_size := Vector2(get_viewport().get_visible_rect().size)
	var top_left_uv := top_left / viewport_size
	var bottom_right_uv := bottom_right / viewport_size
	return Vector4(
		minf(top_left_uv.x, bottom_right_uv.x),
		minf(top_left_uv.y, bottom_right_uv.y),
		maxf(top_left_uv.x, bottom_right_uv.x),
		maxf(top_left_uv.y, bottom_right_uv.y))


func _building_shadow_world_rect(building: Building) -> Vector4:
	var footprint_size := Vector2(
		float(building.footprint.x) * 32.0,
		float(building.footprint.y) * 32.0)
	var corners := [
		building.to_global(Vector2.ZERO),
		building.to_global(Vector2(footprint_size.x, 0.0)),
		building.to_global(Vector2(0.0, footprint_size.y)),
		building.to_global(footprint_size),
	]
	var minimum: Vector2 = corners[0]
	var maximum: Vector2 = corners[0]
	for corner in corners:
		var point: Vector2 = corner
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	var wall_sprite := building.wall_texture
	if wall_sprite != null and wall_sprite.texture != null:
		var sprite_rect := wall_sprite.get_rect()
		var sprite_corners := [
			wall_sprite.to_global(sprite_rect.position),
			wall_sprite.to_global(Vector2(sprite_rect.end.x, sprite_rect.position.y)),
			wall_sprite.to_global(Vector2(sprite_rect.position.x, sprite_rect.end.y)),
			wall_sprite.to_global(sprite_rect.end),
		]
		for corner in sprite_corners:
			var point: Vector2 = corner
			minimum.x = minf(minimum.x, point.x)
			minimum.y = minf(minimum.y, point.y)
			maximum.x = maxf(maximum.x, point.x)
			maximum.y = maxf(maximum.y, point.y)
	minimum -= Vector2(8.0, 8.0)
	maximum += Vector2(8.0, 8.0)
	return Vector4(minimum.x, minimum.y, maximum.x, maximum.y)


func _moon_adjusted_light_state(
		source: Dictionary,
		at_hour: float,
		delta: float) -> Dictionary:
	var state := source.duplicate()
	var sun_energy := float(source.get("sun_energy", 0.0))
	var sun_screen := _sun_to_screen_direction(at_hour)
	var season_profile: Dictionary = season_light_profile.current_profile() \
		if season_light_profile != null else {}
	var solar_noon := float(season_profile.get("solar_noon_hour", 12.0))
	var moon_state: Dictionary = moon_cycle.sample(
		GameState.day,
		at_hour,
		solar_noon,
		_snow_cover_amount > 0.02,
		moon_phase_override_index) if moon_cycle != null else {}
	var blocker := _active_moon_weather_blocker()
	_moon_weather_blocker = blocker
	var cloud_light_factor := _moon_cloud_light_factor()
	var hard_blocker := blocker in ["rain", "snow", "fog"]
	var moon_above_horizon := bool(moon_state.get(
		"night_moon_available",
		false))
	var sun_is_off := sun_energy <= 0.0001
	var moon_active := sun_is_off and moon_above_horizon
	var target_visibility := 1.0 \
		if moon_active and not hard_blocker \
		else 0.0
	var hour_jump := _moon_sample_day != GameState.day \
		or not is_finite(_moon_sample_hour) \
		or absf(fposmod(
			at_hour - _moon_sample_hour + 12.0,
			24.0) - 12.0) > 0.5
	_moon_sample_day = GameState.day
	_moon_sample_hour = at_hour
	if hour_jump:
		_moon_visibility = target_visibility
		_moon_dawn_fade_remaining_hours = 0.0
		_moon_dawn_fade_rate = 0.0
	elif moon_active:
		_moon_dawn_fade_remaining_hours = 0.0
		_moon_dawn_fade_rate = 0.0
		var transition_hours := 0.875 if target_visibility > 0.5 \
			else _moon_fade_out_hours(blocker)
		_moon_visibility = move_toward(
			_moon_visibility,
			target_visibility,
			_game_hours_delta(delta)
				/ maxf(transition_hours, 0.001))
	elif _moon_visibility > 0.0001:
		# 日出或月落时固定用 10 游戏分钟淡出月光，让曝光与天空色
		# 从夜间状态平滑回到晨间状态，而不是单帧跳亮。
		if _moon_dawn_fade_remaining_hours <= 0.0:
			_moon_dawn_fade_remaining_hours = \
				MORNING_BRIGHTEN_DURATION_HOURS
			_moon_dawn_fade_rate = _moon_visibility \
				/ MORNING_BRIGHTEN_DURATION_HOURS
		var hours_delta := _game_hours_delta(delta)
		_moon_dawn_fade_remaining_hours = maxf(
			_moon_dawn_fade_remaining_hours - hours_delta,
			0.0)
		_moon_visibility = maxf(
			_moon_visibility - _moon_dawn_fade_rate * hours_delta,
			0.0)
		if _moon_dawn_fade_remaining_hours <= 0.0:
			_moon_visibility = 0.0
			_moon_dawn_fade_rate = 0.0
	else:
		_moon_visibility = 0.0
		_moon_dawn_fade_remaining_hours = 0.0
		_moon_dawn_fade_rate = 0.0
	_moon_visibility = clampf(_moon_visibility, 0.0, 1.0)
	var phase_id := str(moon_state.get("moon_phase_id", ""))
	if phase_id != "":
		_moon_last_phase_id = phase_id
	state["night_moon_enabled"] = moon_active \
		and not hard_blocker \
		and _moon_visibility > 0.0001
	state["moon_visibility"] = _moon_visibility * cloud_light_factor
	state["moon_weather_blocker"] = blocker
	state["moon_cloud_light_factor"] = cloud_light_factor
	for key in [
		"moon_phase_id",
		"moon_phase",
		"moon_phase_name",
		"moon_phase_index",
		"moon_phase_progress",
		"moon_illumination",
		"moon_base_energy",
		"moon_altitude_deg",
		"moon_color",
		"moon_color_low",
		"moon_color_high",
		"moonrise_hour",
		"moonset_hour",
		"visible_start_hour",
		"visible_end_hour",
		"moon_transit_hour",
		"moon_direction",
	]:
		if moon_state.has(key):
			state[key] = moon_state[key]
	var moon_effective_energy := float(moon_state.get("moon_energy", 0.0)) \
		* _moon_visibility * cloud_light_factor
	state["moon_energy"] = moon_effective_energy
	state["wind_speed_mps"] = WindField.speed
	state["effective_wind_force"] = WindField.effective_force()

	var moon_mix := _moon_visibility * cloud_light_factor
	state["direct_color"] = source.get("sun_color", Color.BLACK)
	state["direct_energy"] = sun_energy
	state["direct_shadow_alpha"] = float(source.get("shadow_alpha", 0.0))
	state["direct_shadow_softness"] = float(source.get(
		"shadow_softness",
		0.5))
	state["direct_screen_direction"] = sun_screen
	state["direct_kind"] = "sun"
	if moon_mix <= 0.0001 or moon_state.is_empty():
		return state

	var base_direct_color: Color = state["direct_color"]
	var base_direct_energy := float(state["direct_energy"])
	var base_direct_shadow_alpha := float(state["direct_shadow_alpha"])
	var base_direct_shadow_softness := float(state["direct_shadow_softness"])
	var base_direct_direction: Vector3 = state["direct_screen_direction"]
	var moon_sky_color: Color = moon_state.get("sky_color", Color.BLACK)
	var moon_bounce_color: Color = moon_state.get(
		"bounce_color",
		Color("#243549"))
	var moon_color: Color = moon_state.get("moon_color", Color.BLACK)
	var moon_direction: Vector3 = moon_state.get(
		"moon_direction", sun_screen)
	state["sky_color"] = (source.get(
		"sky_color",
		Color.BLACK) as Color).lerp(moon_sky_color, moon_mix)
	state["sky_energy"] = lerpf(
		float(source.get("sky_energy", 0.0)),
		float(moon_state.get("sky_energy", 0.0)),
		moon_mix)
	state["exposure"] = lerpf(
		float(source.get("exposure", 1.0)),
		float(moon_state.get("exposure", 0.08)),
		moon_mix)
	state["bounce_color"] = (source.get(
		"bounce_color",
		Color("#243549")) as Color).lerp(
			moon_bounce_color,
			moon_mix)
	state["bounce_energy"] = lerpf(
		float(source.get("bounce_energy", 0.002)),
		float(moon_state.get("bounce_energy", 0.01)),
		moon_mix)
	state["direct_color"] = base_direct_color.lerp(
		moon_color, moon_mix)
	state["direct_energy"] = lerpf(
		base_direct_energy,
		float(moon_state.get("moon_energy", 0.0)),
		moon_mix)
	state["direct_shadow_alpha"] = lerpf(
		base_direct_shadow_alpha,
		float(moon_state.get("shadow_alpha", 0.0)),
		moon_mix)
	state["direct_shadow_softness"] = lerpf(
		base_direct_shadow_softness,
		float(moon_state.get("shadow_softness", 1.0)),
		moon_mix)
	var blended_direction := base_direct_direction.lerp(
		moon_direction, moon_mix)
	state["direct_screen_direction"] = blended_direction.normalized() \
		if blended_direction.length_squared() > 0.0001 \
		else base_direct_direction
	state["direct_kind"] = "moon" if moon_mix >= 0.5 else "sun"
	return state


func _active_moon_weather_blocker() -> String:
	for type_id in ["rain", "snow", "fog", "cloud"]:
		if not WorldWeather.get_active_weather_event(type_id).is_empty():
			return type_id
	return ""


func _moon_cloud_light_factor() -> float:
	var event := WorldWeather.get_active_weather_event("cloud")
	if event.is_empty():
		return 1.0
	var visual_strength := clampf(
		WorldWeather.weather_event_visual_strength("cloud"),
		0.0,
		1.0)
	var minimum_factor := 0.30
	match str(event.get("size", "medium")):
		"small":
			minimum_factor = 0.82
		"medium":
			minimum_factor = 0.58
		_:
			minimum_factor = 0.30
	return lerpf(1.0, minimum_factor, visual_strength)


func _moon_fade_out_hours(blocker: String) -> float:
	match blocker:
		"rain", "snow":
			return 0.5
		"fog":
			return 0.625
		"cloud":
			return 0.875
		_:
			return 0.875


func set_moon_phase_override(phase_index: int) -> void:
	moon_phase_override_index = clampi(
		phase_index,
		-1,
		maxi((moon_cycle.phases.size() if moon_cycle != null else 1) - 1, -1))
	_moon_sample_day = -1
	_moon_sample_hour = -INF
	_moon_visibility = 0.0
	_moon_dawn_fade_remaining_hours = 0.0
	_moon_dawn_fade_rate = 0.0
	last_shadow_key = ""


func current_moon_phase_index() -> int:
	if moon_phase_override_index >= 0:
		return moon_phase_override_index
	if moon_cycle == null:
		return 0
	return int(moon_cycle.phase_for_day(GameState.day).get(
		"phase_index",
		0))


func moon_preview_hour_for_phase_index(phase_index: int) -> float:
	if moon_cycle == null or season_light_profile == null:
		return 1.0
	var profile: Dictionary = season_light_profile.current_profile()
	if profile.is_empty():
		return 1.0
	var solar_noon := float(profile.get("solar_noon_hour", 12.0))
	var schedule: Dictionary = moon_cycle.schedule_for_phase_index(
		phase_index,
		solar_noon)
	if schedule.is_empty():
		return 1.0
	var rise := float(schedule.get("moonrise_hour", 0.0))
	var set := float(schedule.get("moonset_hour", 0.0))
	var up_duration := fposmod(set - rise + 24.0, 24.0)
	if up_duration <= 0.001:
		return 0.0
	var night_start := float(profile.get("sunset_hour", 18.0)) + 0.5
	var night_end := float(profile.get("sunrise_hour", 6.0)) + 23.5
	var best_start := INF
	var best_end := -INF
	var best_duration := 0.0
	for day_offset_value in [-24.0, 0.0, 24.0]:
		var day_offset := float(day_offset_value)
		var candidate_rise: float = rise + day_offset
		var candidate_set: float = candidate_rise + up_duration
		var overlap_start := maxf(night_start, candidate_rise)
		var overlap_end := minf(night_end, candidate_set)
		var overlap_duration := overlap_end - overlap_start
		if overlap_duration <= best_duration:
			continue
		best_duration = overlap_duration
		best_start = overlap_start
		best_end = overlap_end
	if best_duration <= 0.001:
		return 0.0
	return fposmod((best_start + best_end) * 0.5, 24.0)


func moon_visual_state_snapshot() -> Dictionary:
	var hour := GameClock.hour_of_day()
	var season_profile: Dictionary = season_light_profile.current_profile() \
		if season_light_profile != null else {}
	var sampled: Dictionary = moon_cycle.sample(
		GameState.day,
		hour,
		float(season_profile.get("solar_noon_hour", 12.0)),
		_snow_cover_amount > 0.02,
		moon_phase_override_index) if moon_cycle != null else {}
	if sampled.is_empty() and _moon_last_phase_id != "":
		sampled["moon_phase_id"] = _moon_last_phase_id
	sampled["moon_visibility"] = _moon_visibility
	sampled["moon_weather_blocker"] = _active_moon_weather_blocker()
	sampled["moon_phase_override_index"] = moon_phase_override_index
	if sampled.has("moon_energy"):
		sampled["moon_energy"] = float(sampled["moon_energy"]) \
			* _moon_visibility
	sampled["sun_energy"] = float(_sample_light_state(hour).get(
		"sun_energy",
		0.0))
	return sampled


func _update_current_sky_state(
		light_state: Dictionary,
		hour: float) -> void:
	if sky_environment == null:
		return
	var profile: Dictionary = season_light_profile.current_profile() \
		if season_light_profile != null else {}
	var season_id := str(light_state.get(
		"season_id",
		profile.get("season_id", "spring")))
	_current_sky_state = sky_environment.sample(
		light_state,
		light_state,
		_weather_sky_state(),
		hour,
		season_id,
		float(profile.get("sunrise_hour", 6.0)))


func _weather_sky_state() -> Dictionary:
	var result: Dictionary = {}
	for type_id in ["cloud", "fog", "rain", "snow"]:
		var event := WorldWeather.get_active_weather_event(type_id)
		if event.is_empty():
			continue
		var strength := WorldWeather.weather_event_visual_strength(type_id)
		if strength <= 0.0001:
			continue
		var spec: Dictionary = event.get("spec", {})
		result[type_id] = {
			"strength": strength,
			"envelope": WorldWeather.weather_event_envelope(type_id),
			"size": str(event.get("size", "medium")),
			"coverage": float(spec.get(
				"cloud_coverage",
				spec.get("fog_density", 0.0))),
		}
	return result


func _set_sky_reflection_parameters(material: ShaderMaterial) -> void:
	if material == null or not _material_supports_sky_reflection(material):
		return
	var state := _current_sky_state
	if state.is_empty():
		return
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_texture",
		WEATHER_NOISE_TEXTURE)
	_set_cached_shader_parameter(
		material,
		"sky_reflect_ripple_texture",
		WATER_WAVE_NOISE_TEXTURE)
	_set_cached_shader_parameter(
		material,
		"sky_reflect_ripple_scale_px",
		BUILDABLE_WATER_RIPPLE_SCALE_PX)
	_set_cached_shader_parameter(
		material,
		"sky_reflect_ripple_speed",
		BUILDABLE_WATER_RIPPLE_SPEED)
	_set_cached_shader_parameter(
		material,
		"sky_reflect_ripple_vertical_ratio",
		BUILDABLE_WATER_RIPPLE_VERTICAL_RATIO)
	_set_cached_shader_parameter(
		material,
		"sky_reflect_zenith_color",
		state.get("zenith_color", Color("#6CA4C8")))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_upper_color",
		state.get("upper_sky_color", Color("#93BED3")))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_horizon_color",
		state.get("horizon_color", Color("#C5D7DC")))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_lower_haze_color",
		state.get("lower_haze_color", Color("#D0D9D8")))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_celestial_color",
		state.get("celestial_color", Color.WHITE))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_celestial_direction",
		state.get("celestial_direction", Vector2.ZERO))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_moon_color",
		state.get("moon_disc_color", Color("#E8EFFA")))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_moon_position",
		state.get("moon_disc_position", Vector2(0.5, 0.2)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_moon_visibility",
		float(state.get("moon_disc_visibility", 0.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_celestial_glow",
		float(state.get("celestial_glow_strength", 0.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_star_visibility",
		float(state.get("star_visibility", 0.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_night_factor",
		float(state.get("night_factor", 0.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_moon_reflection",
		float(state.get("moon_water_reflection", 0.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_strength",
		float(state.get("reflection_strength", 0.5)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_contrast",
		float(state.get("reflection_contrast", 0.6)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_blur",
		float(state.get("reflection_blur", 0.35)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_wave_world_px",
		SKY_REFLECT_WAVE_WORLD_PX)
	_set_cached_shader_parameter(
		material,
		"sky_reflect_wave_screen_scale",
		_water_ripple_screen_scale())
	_set_cached_shader_parameter(
		material,
		"sky_reflect_horizon_boost",
		float(state.get("horizon_reflection_boost", 0.12)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_time_seconds",
		_water_time)
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_offset_px",
		_cloud_shadow_offset_world_px())
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_scale_px",
		float(WorldWeather.config.get(
			"cloud_shadow",
			{}).get("noise_scale_px", 1200.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_y_compression",
		float(WorldWeather.config.get(
			"cloud_shadow",
			{}).get("y_compression", 1.414214)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_coverage",
		float(state.get("cloud_shape_coverage", 0.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_strength",
		float(state.get("cloud_shape_strength", 0.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_softness",
		float(state.get("cloud_shape_softness", 0.12)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_rim_strength",
		float(state.get("cloud_shape_rim_strength", 0.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_cloud_scale_factor",
		float(state.get("cloud_shape_scale", 1.0)))
	_set_cached_shader_parameter(
		material,
		"sky_reflect_view_reflection_mix",
		0.92 if _scene_reflection_should_composite() else 0.0)
	_set_water_type_parameters(material, "channel", "flowing_channel")
	_set_water_type_parameters(material, "deep", "deep_puddle")
	_set_water_type_parameters(material, "shallow", "shallow_puddle")
	_set_water_type_parameters(material, "snowmelt", "snowmelt_wet")


func _set_water_type_parameters(
		material: ShaderMaterial,
		uniform_suffix: String,
		water_type_id: String) -> void:
	var profile: Dictionary = sky_environment.water_type(water_type_id)
	_set_cached_shader_parameter(
		material,
		"sky_water_%s_strength" % uniform_suffix,
		float(profile.get("strength_scale", 1.0)))
	_set_cached_shader_parameter(
		material,
		"sky_water_%s_blur" % uniform_suffix,
		float(profile.get("blur_scale", 1.0)))
	_set_cached_shader_parameter(
		material,
		"sky_water_%s_contrast" % uniform_suffix,
		float(profile.get("contrast_scale", 1.0)))
	_set_cached_shader_parameter(
		material,
		"sky_water_%s_wave" % uniform_suffix,
		float(profile.get("wave_scale", 1.0)))
	_set_cached_shader_parameter(
		material,
		"sky_water_%s_tint" % uniform_suffix,
		profile.get("tint", Color("#6F8588")))


func _material_supports_sky_reflection(material: ShaderMaterial) -> bool:
	if material.shader == null:
		return false
	var file := material.shader.resource_path.get_file()
	return file in [
		"spring_tile.gdshader",
		"grass_field_base.gdshader",
		"lawn_field.gdshader",
		"wasteland_field.gdshader",
		"rain_sky_reflection.gdshader",
	]


func _scene_reflection_should_composite() -> bool:
	if _rain_puddle_strength > 0.02 or _rain_visual_strength > 0.02:
		return true
	if world == null:
		return false
	var winter_ice_active := world.has_method("is_winter_ice_enabled") \
		and bool(world.call("is_winter_ice_enabled"))
	return int(world.get("water_cell_count")) > 0 \
		and not winter_ice_active


func _update_interior_lighting(
		state: Dictionary,
		force: bool = false) -> void:
	var continuous_hour := GameClock.current_hour()
	for building_key in interior_materials.keys().duplicate():
		if not is_instance_valid(building_key):
			interior_materials.erase(building_key)
			continue
		var building := building_key as Building
		var material := interior_materials.get(building) as ShaderMaterial
		if building == null or material == null \
				or not is_instance_valid(material) \
				or not (force or building.interior_visible()):
			continue
		var center := building.global_position + Vector2(
			building.footprint.x * 32.0 * 0.5,
			building.footprint.y * 32.0 * 0.5)
		var light_enabled := building.interior_light_enabled(continuous_hour)
		var open_energy := 0.95 if light_enabled else 0.0
		material.set_shader_parameter(
			"sun_energy",
			float(state["sun_energy"]) * (0.08 if light_enabled else 0.015))
		material.set_shader_parameter(
			"sky_energy",
			float(state["sky_energy"]) * (0.42 if light_enabled else 0.10))
		material.set_shader_parameter(
			"interior_light_color", Color("#ffd39a"))
		material.set_shader_parameter(
			"interior_light_energy",
			0.58 if light_enabled else 0.0)
		_set_local_light_arrays(material, [{
			"position": center,
			"height": 34.0,
			"range": maxf(
				float(maxi(building.footprint.x, building.footprint.y)) * 42.0,
				96.0),
			"color": Color("#ffd39a"),
			"energy": open_energy * 0.45,
		}], 0)
		material.set_shader_parameter("lamp_shadow_strength", 0.0)


func _apply_cloud_shadow_parameters(material: ShaderMaterial) -> void:
	var cloud_settings: Dictionary = WorldWeather.config.get(
		"cloud_shadow",
		{})
	_set_cached_shader_parameter(
		material,
		"cloud_shadow_noise_texture",
		WEATHER_NOISE_TEXTURE)
	_set_cached_shader_parameter(
		material,
		"cloud_shadow_direct_strength",
		_cloud_shadow_direct_strength * _cloud_shadow_strength)
	_set_cached_shader_parameter(
		material,
		"cloud_shadow_ambient_strength",
		_cloud_shadow_ambient_strength * _cloud_shadow_strength)
	_set_cached_shader_parameter(
		material,
		"cloud_shadow_coverage",
		_cloud_shadow_coverage)
	_set_cached_shader_parameter(
		material,
		"cloud_shadow_softness",
		float(cloud_settings.get("softness", 0.14)))
	_set_cached_shader_parameter(
		material,
		"cloud_shadow_world_scale",
		float(cloud_settings.get("noise_scale_px", 1200.0)))
	_set_cached_shader_parameter(
		material,
		"cloud_shadow_y_compression",
		float(cloud_settings.get("y_compression", 1.414214)))
	_set_cached_shader_parameter(
		material,
		"cloud_shadow_offset_px",
		_cloud_shadow_offset_world_px())
	_set_cached_shader_parameter(
		material,
		"cloud_hole_size",
		float(cloud_shadow_tuning.get("large_hole_size", 3.0)))
	_set_cached_shader_parameter(
		material,
		"cloud_hole_amount",
		float(cloud_shadow_tuning.get("large_hole_amount", 1.0)))


func _set_material_parameters(
		material: ShaderMaterial,
		state: Dictionary,
		sun_screen: Vector3,
		lamp_state: Dictionary,
		_viewport_size: Vector2,
		hour: float,
		world_lamp_only: bool = false) -> void:
	_apply_cloud_shadow_parameters(material)
	_set_sky_reflection_parameters(material)
	_set_cached_shader_parameter(material, "sun_direction", sun_screen)
	_set_cached_shader_parameter(
		material,
		"sun_screen_direction",
		sun_screen)
	_set_cached_shader_parameter(
		material,
		"sun_color",
		state.get("direct_color", state["sun_color"]))
	_set_cached_shader_parameter(
		material,
		"sun_energy",
		float(state.get("direct_energy", state["sun_energy"])))
	_set_cached_shader_parameter(
		material,
		"sky_color",
		state["sky_color"])
	_set_cached_shader_parameter(
		material,
		"sky_energy",
		float(state["sky_energy"]))
	_set_cached_shader_parameter(
		material,
		"bounce_color",
		state.get("bounce_color", Color("#57C49A")))
	_set_cached_shader_parameter(
		material,
		"bounce_energy",
		float(state.get("bounce_energy", 0.16)))
	_set_cached_shader_parameter(
		material,
		"shadow_alpha",
		float(state.get(
			"direct_shadow_alpha",
			state.get("shadow_alpha", 1.0))))
	_set_cached_shader_parameter(
		material,
		"exposure",
		float(state["exposure"]))
	var material_lights: Array = lamp_state.get(
		"ground_lights" if world_lamp_only else "lights",
		[])
	var material_shadow_count := 0 if world_lamp_only \
		else int(lamp_state.get("shadow_count", 0))
	_set_local_light_arrays(
		material,
		material_lights,
		material_shadow_count)
	_apply_world_lamp_lightmap_parameters(material)
	_set_cached_shader_parameter(
		material,
		"surface_use_world_lamp_lightmap",
		world_lamp_only)
	_set_cached_shader_parameter(
		material,
		"lamp_shadow_strength",
		float(lamp_state["shadow_strength"]))
	var grass_shadow: Dictionary = config.get("grass_noise_shadow", {})
	_set_cached_shader_parameter(
		material,
		"grass_noise_shadow_texture",
		WEATHER_NOISE_TEXTURE)
	_set_cached_shader_parameter(
		material,
		"grass_noise_shadow_time",
		_grass_noise_shadow_time)
	_set_cached_shader_parameter(
		material,
		"grass_noise_shadow_offset_px",
		_grass_noise_shadow_offset)
	_set_cached_shader_parameter(
		material,
		"grass_noise_shadow_rotation",
		_grass_noise_shadow_rotation)
	_set_cached_shader_parameter(
		material,
		"grass_noise_shadow_scale_px",
		_grass_noise_shadow_scale_px)
	_set_cached_shader_parameter(
		material,
		"grass_noise_shadow_drift_px",
		_grass_noise_shadow_drift)
	_set_cached_shader_parameter(
		material,
		"grass_noise_shadow_threshold",
		float(grass_shadow.get("threshold", 0.40)))
	_set_cached_shader_parameter(
		material,
		"grass_noise_shadow_softness",
		float(grass_shadow.get("softness", 0.28)))
	var snow_meta: Dictionary = surface_meta.get(material, {})
	var snow_layer_kind := str(snow_meta.get("snow_layer_kind", ""))
	var surface_kind := str(snow_meta.get("surface_kind", ""))
	var is_ground_snow := snow_layer_kind == "ground"
	var is_stone_snow := snow_layer_kind == "stone"
	var is_roof_snow := surface_kind == "roof"
	var is_wall_snow := surface_kind == "wall"
	var uses_ground_profile := is_ground_snow or is_roof_snow
	var profile_full_coverage := bool(_snow_ground_profile.get(
		"full_coverage",
		false))
	var profile_normal_shading := float(_snow_ground_profile.get(
		"normal_shading_strength",
		0.0))
	var profile_stone_coverage := float(_snow_ground_profile.get(
		"stone_coverage",
		0.0))
	var profile_wall_threshold := float(_snow_ground_profile.get(
		"wall_up_threshold",
		0.04))
	var snow_surface_scale := float(snow_meta.get(
		"snow_surface_scale",
		0.0))
	if uses_ground_profile or is_stone_snow:
		snow_surface_scale = 1.0
	else:
		snow_surface_scale *= float(WorldWeather.config.get(
			"snow_object_coverage_scale",
			0.82)) * _weather_profile_value(
				_snow_ground_profile,
				"surface_coverage_scale")
	_set_cached_shader_parameter(
		material,
		"snow_cover_noise_texture",
		SNOW_COVER_TEXTURE)
	_set_cached_shader_parameter(
		material,
		"snow_cover_enabled",
		0.0 if snow_layer_kind == "none" else 1.0)
	_set_cached_shader_parameter(
		material,
		"snow_cover_amount",
		_snow_cover_amount)
	_set_cached_shader_parameter(
		material,
		"snow_cover_full_coverage",
		1.0 if uses_ground_profile and profile_full_coverage else 0.0)
	_set_cached_shader_parameter(
		material,
		"snow_cover_threshold",
		float(WorldWeather.config.get(
			"snow_cover_threshold",
			0.50)) + _weather_profile_value(
				_snow_ground_profile,
				"threshold_offset",
				0.0))
	_set_cached_shader_parameter(
		material,
		"snow_cover_softness",
		float(WorldWeather.config.get(
			"snow_cover_softness",
			0.006)))
	_set_cached_shader_parameter(
		material,
		"snow_cover_scale_px",
		float(WorldWeather.config.get(
			"snow_cover_scale_px",
			1800.0)) * _weather_profile_value(
				_snow_ground_profile,
				"cover_scale_factor"))
	_set_cached_shader_parameter(
		material,
		"snow_cover_offset_px",
		_snow_cover_layout_offset)
	_set_cached_shader_parameter(
		material,
		"snow_cover_pixel_size_px",
		float(WorldWeather.config.get(
			"snow_cover_pixel_size_px",
			4.0)))
	_set_cached_shader_parameter(
		material,
		"snow_cover_y_compression",
		float(WorldWeather.config.get(
			"snow_cover_y_compression",
			1.414214)))
	_set_cached_shader_parameter(
		material,
		"snow_cover_color",
		Color.from_string(
			str(WorldWeather.config.get(
				"snow_cover_color",
				"#dbe9f1")),
			Color("#dbe9f1")))
	_set_cached_shader_parameter(
		material,
		"snow_slush_color",
		Color.from_string(
			str(WorldWeather.config.get(
				"snow_slush_color",
				"#a9b4b3")),
			Color("#a9b4b3")))
	_set_cached_shader_parameter(
		material,
		"snow_slush_amount",
		clampf(_snow_slush_amount, 0.0, 1.0))
	_set_cached_shader_parameter(
		material,
		"snow_surface_scale",
		snow_surface_scale)
	_set_cached_shader_parameter(
		material,
		"snow_surface_top_gate_strength",
		float(snow_meta.get(
			"snow_surface_top_gate_strength",
			0.0)))
	_set_cached_shader_parameter(
		material,
		"snow_surface_local_uv_mix",
		float(snow_meta.get(
			"snow_surface_local_uv_mix",
			0.0)))
	_set_cached_shader_parameter(
		material,
		"snow_surface_uv_size_px",
		float(snow_meta.get(
			"snow_surface_uv_size_px",
			1024.0)))
	_set_cached_shader_parameter(
		material,
		"snow_surface_object_coverage",
		profile_stone_coverage if is_stone_snow else -1.0)
	_set_cached_shader_parameter(
		material,
		"snow_normal_shading_strength",
		profile_normal_shading if uses_ground_profile else 0.0)
	_set_cached_shader_parameter(
		material,
		"snow_wall_hard_mask",
		1.0 if is_wall_snow else 0.0)
	_set_cached_shader_parameter(
		material,
		"snow_wall_up_threshold",
		profile_wall_threshold)
	_set_cached_shader_parameter(material, "debug_mode", debug_mode)


func _set_local_light_arrays(
		material: ShaderMaterial,
		lights: Array,
		shadow_count: int) -> void:
	var positions: Array[Vector4] = []
	var colors: Array[Vector4] = []
	var falloff_powers: Array[float] = []
	var ground_ellipse_aspects: Array[float] = []
	var attenuation_curves: Array[float] = []
	var window_cutoff_ys: Array[float] = []
	var window_cutoff_fades: Array[float] = []
	var window_flags: Array[float] = []
	var window_owner_tokens: Array[float] = []
	for index in range(32):
		if index < lights.size():
			var light: Dictionary = lights[index]
			var position: Vector2 = light["position"]
			var color: Color = light["color"]
			positions.append(Vector4(
				position.x,
				position.y,
				float(light["height"]),
				float(light.get(
					"attenuation_range",
					light["range"]))))
			colors.append(Vector4(
				color.r,
				color.g,
				color.b,
				float(light["energy"])))
			falloff_powers.append(float(light.get(
				"attenuation_power",
				2.0)))
			ground_ellipse_aspects.append(float(light.get(
				"ground_ellipse_aspect",
				1.0)))
			attenuation_curves.append(float(light.get(
				"attenuation_curve",
				0.0)))
			window_cutoff_ys.append(float(light.get(
				"window_cutoff_y",
				0.0)))
			window_cutoff_fades.append(float(light.get(
				"window_cutoff_fade_px",
				1.0)))
			window_flags.append(1.0 if bool(light.get(
				"window_light",
				false)) else 0.0)
			window_owner_tokens.append(float(light.get(
				"window_owner_token",
				0.0)))
		else:
			positions.append(Vector4.ZERO)
			colors.append(Vector4.ZERO)
			falloff_powers.append(2.0)
			ground_ellipse_aspects.append(1.0)
			attenuation_curves.append(0.0)
			window_cutoff_ys.append(0.0)
			window_cutoff_fades.append(1.0)
			window_flags.append(0.0)
			window_owner_tokens.append(0.0)
	var packed_positions := PackedVector4Array(positions)
	var packed_colors := PackedVector4Array(colors)
	var packed_falloff := PackedFloat32Array(falloff_powers)
	var packed_ellipse := PackedFloat32Array(ground_ellipse_aspects)
	var packed_curves := PackedFloat32Array(attenuation_curves)
	var packed_cutoff_ys := PackedFloat32Array(window_cutoff_ys)
	var packed_cutoff_fades := PackedFloat32Array(window_cutoff_fades)
	var packed_flags := PackedFloat32Array(window_flags)
	var packed_owner_tokens := PackedFloat32Array(window_owner_tokens)
	var signature := [
		mini(lights.size(), MAX_LOCAL_LIGHTS),
		clampi(shadow_count, 0, MAX_SHADOW_LIGHTS),
		packed_positions,
		packed_colors,
		packed_falloff,
		packed_ellipse,
		packed_curves,
		packed_cutoff_ys,
		packed_cutoff_fades,
		packed_flags,
		packed_owner_tokens,
	]
	if _local_light_array_cache.get(material, []) == signature:
		return
	material.set_shader_parameter(
		"local_light_count",
		signature[0])
	material.set_shader_parameter(
		"shadowed_light_count",
		signature[1])
	material.set_shader_parameter("local_light_positions", packed_positions)
	material.set_shader_parameter("local_light_colors", packed_colors)
	material.set_shader_parameter(
		"local_light_falloff_powers",
		packed_falloff)
	material.set_shader_parameter(
		"local_light_ground_ellipse_aspects",
		packed_ellipse)
	material.set_shader_parameter(
		"local_light_attenuation_curves",
		packed_curves)
	material.set_shader_parameter(
		"local_light_window_cutoff_ys",
		packed_cutoff_ys)
	material.set_shader_parameter(
		"local_light_window_cutoff_fades",
		packed_cutoff_fades)
	material.set_shader_parameter(
		"local_light_window_flags",
		packed_flags)
	material.set_shader_parameter(
		"local_light_window_owner_tokens",
		packed_owner_tokens)
	_local_light_array_cache[material] = signature


func _update_fog(
		hour: float,
		delta: float,
		state: Dictionary = {},
		sun_screen: Vector3 = Vector3.ZERO) -> void:
	_fog_time += _fog_time_delta(delta)
	if fog_layer == null or fog_material == null:
		return
	if state.is_empty():
		state = _sample_light_state(hour)
	if sun_screen.length_squared() < 0.000001:
		sun_screen = _sun_to_screen_direction(hour)
	var fog_profile := _active_weather_size_profile("fog")
	var intensity := clampf(
		WorldWeather.fog_strength(hour)
			* _weather_profile_value(fog_profile, "density_scale"),
		0.0,
		1.0)
	fog_layer.visible = intensity > 0.0001
	if not fog_layer.visible:
		return
	var weather_config: Dictionary = WorldWeather.config
	var camera_origin: Vector2 = camera.get_screen_center_position() \
		if camera != null else Vector2.ZERO
	var zoom: Vector2 = camera.zoom if camera != null else Vector2.ONE
	var viewport_size := Vector2(get_viewport().get_visible_rect().size)
	var drift_array: Array = weather_config.get(
		"fog_drift_speed",
		[0.006, 0.003])
	var drift := Vector2(
		float(drift_array[0]) if drift_array.size() > 0 else 0.006,
		float(drift_array[1]) if drift_array.size() > 1 else 0.003) \
		* _weather_profile_value(
			fog_profile,
			"drift_speed_factor") \
		* WindField.fog_drift_multiplier()
	fog_material.set_shader_parameter("fog_intensity", intensity)
	fog_material.set_shader_parameter("fog_time", _fog_time)
	fog_material.set_shader_parameter(
		"motion_speed",
		float(weather_config.get("fog_motion_speed", 2.0))
			* _weather_profile_value(
				fog_profile,
				"motion_speed_factor"))
	fog_material.set_shader_parameter(
		"fog_color",
		Color.from_string(
			str(weather_config.get("fog_color", "#c2cecd")),
			Color(0.76, 0.82, 0.82)))
	fog_material.set_shader_parameter(
		"fog_max_alpha",
		float(weather_config.get("fog_max_alpha", 0.52))
			* _weather_profile_value(
				fog_profile,
				"max_alpha_scale"))
	fog_material.set_shader_parameter(
		"noise_scale_px",
		float(weather_config.get("fog_noise_scale_px", 620.0))
			* _weather_profile_value(
				fog_profile,
				"noise_scale_factor"))
	fog_material.set_shader_parameter(
		"depth_scale_px",
		float(weather_config.get("fog_depth_scale_px", 940.0))
			* _weather_profile_value(
				fog_profile,
				"depth_scale_factor"))
	fog_material.set_shader_parameter("drift_speed", drift)
	fog_material.set_shader_parameter(
		"depth_drift_scale",
		float(weather_config.get("fog_depth_drift_scale", -0.067)))
	fog_material.set_shader_parameter(
		"turbulence_strength",
		float(weather_config.get("fog_turbulence_strength", 0.24))
			* _weather_profile_value(
				fog_profile,
				"turbulence_scale"))
	fog_material.set_shader_parameter(
		"pulse_strength",
		float(weather_config.get("fog_pulse_strength", 0.16))
			* _weather_profile_value(
				fog_profile,
				"pulse_scale"))
	fog_material.set_shader_parameter("camera_origin_px", camera_origin)
	fog_material.set_shader_parameter("camera_zoom", zoom)
	fog_material.set_shader_parameter("viewport_size_px", viewport_size)
	fog_material.set_shader_parameter("sun_color", state["sun_color"])
	fog_material.set_shader_parameter(
		"sun_energy",
		float(state["sun_energy"]))
	fog_material.set_shader_parameter(
		"sun_screen_direction",
		sun_screen)
	fog_material.set_shader_parameter(
		"sun_response",
		float(weather_config.get("fog_sun_response", 0.46))
			* _weather_profile_value(
				fog_profile,
				"light_response_scale"))
	fog_material.set_shader_parameter(
		"evaporation",
		float(weather_config.get("fog_evaporation", 0.10))
			* _weather_profile_value(
				fog_profile,
				"evaporation_scale")
			* WindField.fog_evaporation_multiplier())
	fog_material.set_shader_parameter(
		"scatter_strength",
		float(weather_config.get("fog_scatter_strength", 0.09)))
	fog_material.set_shader_parameter(
		"light_brightness",
		_fog_light_brightness(state, hour))
	fog_material.set_shader_parameter(
		"no_light_brightness",
		float(weather_config.get("fog_no_light_brightness", 0.09)))
	fog_material.set_shader_parameter(
		"sun_transition",
		_fog_sunrise_transition(hour))


func _fog_light_brightness(
		state: Dictionary,
		hour: float = -1.0) -> float:
	var sun_transition := 1.0 if hour < 0.0 \
		else _fog_sunrise_transition(hour)
	var direct_light := clampf(
		float(state.get("sun_energy", 0.0)) * 1.2 * sun_transition,
		0.0,
		1.0)
	return smoothstep(0.02, 0.58, direct_light)


func _fog_sunrise_transition(hour: float) -> float:
	if season_light_profile != null:
		var profile: Dictionary = season_light_profile.current_profile()
		if not profile.is_empty():
			var sunrise_window := maxf(float(
				WorldWeather.config.get(
					"fog_sunrise_transition_hours",
					0.5)), 0.001)
			return season_light_profile.sunrise_transition(
				hour,
				profile,
				sunrise_window)
	var sun_config: Dictionary = config.get("sun", {})
	var sunrise := float(sun_config.get(
		"sunrise_hour",
		6.0 + 25.0 / 60.0))
	var transition_hours := maxf(float(
		WorldWeather.config.get(
			"fog_sunrise_transition_hours",
			0.5)), 0.001)
	return smoothstep(
		sunrise,
		sunrise + transition_hours,
		hour)


func _fog_time_delta(delta: float) -> float:
	if GameClock.paused \
			or GameClock.phase != GameClock.Phase.RUNNING:
		return 0.0
	return delta * GameClock.time_scale()


func _game_hours_delta(delta: float) -> float:
	if GameClock.paused \
			or GameClock.phase != GameClock.Phase.RUNNING:
		return 0.0
	return delta * GameClock.time_scale() * 24.0 \
		/ maxf(GameClock.cycle_length_seconds, 0.001)


func _morning_brighten_adjusted_state(
		state: Dictionary,
		delta: float) -> Dictionary:
	if _morning_brighten_remaining_hours <= 0.0 \
			or _morning_fade_from_state.is_empty() \
			or state.is_empty():
		return state
	_morning_brighten_remaining_hours = maxf(
		_morning_brighten_remaining_hours - _game_hours_delta(delta),
		0.0)
	var duration := maxf(MORNING_BRIGHTEN_DURATION_HOURS, 0.001)
	var progress := clampf(
		1.0 - _morning_brighten_remaining_hours / duration,
		0.0,
		1.0)
	var blend := smoothstep(0.0, 1.0, progress)
	var from_state := _morning_fade_from_state
	var blended := state.duplicate()
	for key in [
			"sky_color",
			"sun_color",
			"bounce_color",
			"direct_color",
		]:
		if from_state.has(key) and state.has(key):
			blended[key] = (from_state[key] as Color).lerp(
				state[key] as Color, blend)
	for key in [
			"sky_energy",
			"sun_energy",
			"exposure",
			"bounce_energy",
			"shadow_alpha",
			"shadow_softness",
			"direct_energy",
			"direct_shadow_alpha",
			"direct_shadow_softness",
			"moon_visibility",
			"moon_energy",
		]:
		if from_state.has(key) and state.has(key):
			blended[key] = lerpf(
				float(from_state[key]),
				float(state[key]),
				blend)
	if from_state.has("direct_screen_direction") \
			and state.has("direct_screen_direction"):
		var from_direction: Vector3 = from_state["direct_screen_direction"]
		var target_direction: Vector3 = state["direct_screen_direction"]
		var direction := from_direction.lerp(target_direction, blend)
		blended["direct_screen_direction"] = direction.normalized() \
			if direction.length_squared() > 0.0001 else target_direction
	blended["direct_kind"] = str(
		from_state.get("direct_kind", "sun")
		if blend < 0.5 else state.get("direct_kind", "sun"))
	if _morning_brighten_remaining_hours <= 0.0:
		_morning_fade_from_state.clear()
	return blended


func _on_game_time_skipped(game_hours: float) -> void:
	var hours := maxf(game_hours, 0.0)
	if hours <= 0.0:
		return
	if GameClock.settle_24_done \
			and GameClock.current_hour() >= 24.0 \
			and not _last_adjusted_light_state.is_empty():
		_morning_fade_from_state = _last_adjusted_light_state.duplicate(
			true)
		_morning_brighten_remaining_hours = \
			MORNING_BRIGHTEN_DURATION_HOURS
	else:
		_morning_fade_from_state.clear()
		_morning_brighten_remaining_hours = 0.0
	# Moon visibility is a short temporal mix, not a physical phase value.
	# Rebuild it after skipped time instead of carrying a stale full-brightness
	# state into a later night.
	_moon_visibility = 0.0
	_moon_dawn_fade_remaining_hours = 0.0
	_moon_dawn_fade_rate = 0.0
	var equivalent_seconds := hours * GameClock.cycle_length_seconds / 24.0
	_rain_time += equivalent_seconds
	_fog_time += equivalent_seconds
	_advance_cloud_shadow_drift(equivalent_seconds)
	var rain_target := WorldWeather.weather_event_visual_strength("rain")
	if rain_target > 0.001:
		_rain_wetness = move_toward(
			_rain_wetness,
			clampf(rain_target, 0.0, 1.0),
			hours / 0.4)
	else:
		_rain_wetness = move_toward(
			_rain_wetness,
			0.0,
			hours / maxf(
				0.75 / maxf(WindField.wet_dry_multiplier(), 0.01),
				0.05))
	_update_rain_puddle_strength(hours)
	_advance_snow_cover_hours(hours)


func _advance_snow_cover_hours(game_hours: float) -> void:
	var snow_target := WorldWeather.weather_event_visual_strength("snow")
	var target_profile := _weather_size_profile(
		"snow_ground",
		str(WorldWeather.get_active_weather_event(
			"snow").get("size", "medium")))
	if target_profile.is_empty():
		target_profile = _weather_size_profile("snow_ground", "small")
	var winter_base := 0.0
	if SeasonCalendar.current_season_id() == "winter":
		winter_base = _weather_profile_value(
			_weather_size_profile("snow_ground", "small"),
			"visual_intensity_scale",
			1.0)
	var cover_target := maxf(
		snow_target * _weather_profile_value(
			target_profile,
			"visual_intensity_scale"),
		winter_base)
	var equivalent_seconds := game_hours \
		* GameClock.cycle_length_seconds / 24.0
	var cover_speed := _snow_cover_rate_per_second(
		cover_target > _snow_cover_amount,
		str(WorldWeather.get_active_weather_event(
			"snow").get("size", _snow_size_id if _snow_size_id != "" else "small")))
	if cover_target < _snow_cover_amount \
			and WorldWeather.weather_event_visual_strength("rain") > 0.001:
		cover_speed *= 6.0
	var was_melting := cover_target < _snow_cover_amount
	_snow_cover_amount = move_toward(
		_snow_cover_amount,
		clampf(cover_target, 0.0, 1.0),
		equivalent_seconds * maxf(cover_speed, 0.0))
	_update_snow_slush(game_hours, was_melting)


func _update_snow_slush(game_hours: float, melting: bool) -> void:
	if _snow_cover_amount <= 0.001:
		_snow_slush_amount = 0.0
		return
	var hours := maxf(game_hours, 0.0)
	if hours <= 0.0:
		return
	var target := 0.0
	var transition_hours := maxf(float(WorldWeather.config.get(
		"snow_slush_dry_rate_hours",
		0.60)), 0.001)
	var rain_strength := WorldWeather.weather_event_visual_strength("rain")
	if rain_strength > 0.001:
		target = clampf(maxf(rain_strength, 0.45), 0.0, 1.0)
		transition_hours = maxf(float(WorldWeather.config.get(
			"snow_slush_wet_rate_hours",
			0.30)), 0.001)
	elif melting:
		target = smoothstep(0.70, 0.08, _snow_cover_amount)
		transition_hours = maxf(float(WorldWeather.config.get(
			"snow_slush_melt_rate_hours",
			0.75)), 0.001)
	_snow_slush_amount = move_toward(
		clampf(_snow_slush_amount, 0.0, 1.0),
		target,
		hours / transition_hours)


func _snow_cover_rate_per_second(
		growing: bool,
		size_id: String) -> float:
	var duration_hours: float
	if growing:
		duration_hours = float({
			"small": 3.0,
			"medium": 6.0,
			"large": 12.0,
		}.get(size_id, 6.0))
	elif SeasonCalendar.current_season_id() == "winter":
		duration_hours = float({
			"small": 3.0,
			"medium": 6.0,
			"large": 12.0,
		}.get(size_id, 6.0))
	else:
		if _winter_snow_residual:
			duration_hours = 6.0 * 24.0
		else:
			duration_hours = float({
				"small": 9.0,
				"medium": 18.0,
				"large": 30.0,
			}.get(size_id, 18.0))
	var seconds_per_game_hour := maxf(
		GameClock.cycle_length_seconds / 24.0,
		0.001)
	var rate := 1.0 / maxf(
		duration_hours * seconds_per_game_hour,
		0.001)
	if not growing:
		rate *= WindField.snow_melt_multiplier()
	return rate


func _weather_size_profile(
		type_id: String,
		size_id: String) -> Dictionary:
	var cache_key := "%s:%s" % [type_id, size_id]
	if _weather_size_profiles.has(cache_key):
		return _weather_size_profiles[cache_key] as Dictionary
	var profiles: Dictionary = WorldWeather.config.get(
		"size_visual_profiles",
		{})
	var type_profiles: Dictionary = profiles.get(type_id, {})
	var profile := (type_profiles.get(
		size_id,
		{}) as Dictionary).duplicate(true)
	_weather_size_profiles[cache_key] = profile
	return profile


func _active_weather_size_profile(type_id: String) -> Dictionary:
	var event := WorldWeather.get_active_weather_event(type_id)
	if event.is_empty():
		return {}
	return _weather_size_profile(
		type_id,
		str(event.get("size", "medium")))


func _active_visual_size_profile(
		event_type: String,
		profile_type: String) -> Dictionary:
	var event := WorldWeather.get_active_weather_event(event_type)
	if event.is_empty():
		return {}
	return _weather_size_profile(
		profile_type,
		str(event.get("size", "medium")))


func _weather_profile_value(
		profile: Dictionary,
		key: String,
		fallback: float = 1.0) -> float:
	return float(profile.get(key, fallback))


func _weather_size_max_scale(type_id: String, key: String) -> float:
	var profiles: Dictionary = WorldWeather.config.get(
		"size_visual_profiles",
		{})
	var type_profiles: Dictionary = profiles.get(type_id, {})
	var maximum := 1.0
	for size_value in type_profiles.values():
		if size_value is Dictionary:
			maximum = maxf(
				maximum,
				float((size_value as Dictionary).get(key, 1.0)))
	return maximum


func _update_cloud_shadow(delta: float) -> void:
	var settings: Dictionary = WorldWeather.config.get("cloud_shadow", {})
	var event := WorldWeather.get_active_weather_event("cloud")
	var active_event := not event.is_empty()
	var coverage := 0.0
	_cloud_shadow_tier = ""
	_cloud_shadow_direct_strength = 0.0
	_cloud_shadow_ambient_strength = 0.0
	if active_event:
		var spec: Dictionary = event.get("spec", {})
		var tier := str(spec.get("size", "small"))
		_cloud_shadow_tier = tier
		coverage = clampf(
			float(cloud_shadow_tuning.get(
				"%s_coverage" % tier,
				spec.get("cloud_coverage", 0.0))),
			0.0,
			1.0)
		_cloud_shadow_direct_strength = clampf(
			float(cloud_shadow_tuning.get(
				"%s_direct_strength" % tier,
				0.0)),
			0.0,
			1.0)
		_cloud_shadow_ambient_strength = clampf(
			float(cloud_shadow_tuning.get(
				"%s_ambient_strength" % tier,
				0.0)),
			0.0,
			1.0)
	_cloud_shadow_coverage = coverage
	var target := 0.0
	if active_event and coverage > 0.001:
		target = WorldWeather.weather_event_envelope("cloud")
	_cloud_shadow_strength = move_toward(
		_cloud_shadow_strength,
		target,
		maxf(delta, 0.0) * float(settings.get("fade_speed", 1.8)))
	_advance_cloud_shadow_drift(_fog_time_delta(delta))
	_refresh_cloud_shadow_layout()


func _cloud_shadow_offset_world_px() -> Vector2:
	return _cloud_shadow_layout_offset + _cloud_shadow_drift_offset_px


func _advance_cloud_shadow_drift(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var settings: Dictionary = WorldWeather.config.get("cloud_shadow", {})
	_cloud_shadow_time += seconds
	_cloud_shadow_drift_offset_px += _cloud_shadow_drift_direction \
		* float(settings.get("speed_px_per_second", 12.0)) \
		* WindField.cloud_motion_multiplier() * seconds


func _update_god_rays(
		state: Dictionary,
		sun_screen: Vector3,
		delta: float) -> void:
	if god_ray_layer == null or god_ray_material == null:
		return
	var ray_settings: Dictionary = WorldWeather.config.get("god_rays", {})
	var fade_speed := maxf(float(ray_settings.get(
		"fade_speed",
		2.4)), 0.0)
	var target_visibility := 1.0 if _cloud_shadow_tier == "large" else 0.0
	_god_ray_visibility = move_toward(
		_god_ray_visibility,
		target_visibility,
		maxf(delta, 0.0) * fade_speed)
	var spot_energy := _god_ray_spot_energy_scale(state)
	_god_ray_effective_energy = spot_energy * _god_ray_visibility
	god_ray_layer.visible = _god_ray_visibility > 0.001 \
		and spot_energy > 0.001
	if not god_ray_layer.visible:
		return

	var viewport_size := Vector2(get_viewport().get_visible_rect().size)
	var camera_origin := Vector2.ZERO
	var camera_zoom := Vector2.ONE
	if camera != null:
		camera_origin = camera.get_screen_center_position()
		camera_zoom = camera.zoom
	var visible_world_size := viewport_size / Vector2(
		maxf(camera_zoom.x, 0.001),
		maxf(camera_zoom.y, 0.001))
	var cloud_settings: Dictionary = WorldWeather.config.get(
		"cloud_shadow",
		{})
	var sun_color: Color = state.get("sun_color", Color.WHITE)
	var beam_color := sun_color.lerp(
		Color.from_string(
			str(ray_settings.get("gold_tint_color", "#ffd36a")),
			Color("#ffd36a")),
		clampf(float(ray_settings.get("gold_tint_mix", 0.20)), 0.0, 1.0))
	var ray_energy := clampf(
		float(cloud_shadow_tuning.get("god_ray_energy", 1.0)),
		0.0,
		2.0)
	var layer_alpha := clampf(
		float(ray_settings.get("layer_alpha", 0.055)) * ray_energy,
		0.0,
		0.2)
	god_ray_material.set_shader_parameter(
		"noise_texture",
		WEATHER_NOISE_TEXTURE)
	god_ray_material.set_shader_parameter(
		"camera_origin_px",
		camera_origin)
	god_ray_material.set_shader_parameter(
		"visible_world_size_px",
		visible_world_size)
	god_ray_material.set_shader_parameter(
		"cloud_shadow_offset_px",
		_cloud_shadow_offset_world_px())
	god_ray_material.set_shader_parameter(
		"cloud_shadow_world_scale",
		float(cloud_settings.get("noise_scale_px", 1200.0)))
	god_ray_material.set_shader_parameter(
		"cloud_shadow_y_compression",
		float(cloud_settings.get("y_compression", 1.414214)))
	god_ray_material.set_shader_parameter(
		"cloud_hole_size",
		float(cloud_shadow_tuning.get("large_hole_size", 3.0)))
	god_ray_material.set_shader_parameter(
		"cloud_hole_amount",
		float(cloud_shadow_tuning.get("large_hole_amount", 1.0)))
	god_ray_material.set_shader_parameter(
		"sun_screen_direction",
		sun_screen)
	god_ray_material.set_shader_parameter(
		"beam_color",
		Vector3(beam_color.r, beam_color.g, beam_color.b))
	god_ray_material.set_shader_parameter(
		"sun_energy",
		float(state.get("sun_energy", 0.0)))
	god_ray_material.set_shader_parameter(
		"spot_energy_scale",
		spot_energy)
	god_ray_material.set_shader_parameter(
		"beam_visibility",
		_god_ray_visibility)
	god_ray_material.set_shader_parameter("layer_alpha", layer_alpha)
	god_ray_material.set_shader_parameter(
		"spot_fade_start_px",
		maxf(float(ray_settings.get(
			"spot_fade_start_px",
			24.0)), 0.0))
	god_ray_material.set_shader_parameter(
		"spot_fade_end_px",
		maxf(float(ray_settings.get(
			"spot_fade_end_px",
			160.0)), 1.0))
	god_ray_material.set_shader_parameter(
		"bottom_fade_start",
		clampf(float(ray_settings.get(
			"bottom_fade_start",
			0.78)), 0.0, 1.0))


func _god_ray_spot_energy_scale(state: Dictionary) -> float:
	var solar_energy := smoothstep(
		0.08,
		0.86,
		float(state.get("sun_energy", 0.0)))
	var exposure := lerpf(
		0.55,
		1.0,
		clampf(
			float(state.get("exposure", 1.0)) / 0.78,
			0.0,
			1.0))
	var cloud_contrast := lerpf(
		0.25,
		1.0,
		clampf(_cloud_shadow_direct_strength, 0.0, 1.0))
	return clampf(
		solar_energy
			* exposure
			* cloud_contrast
			* _cloud_shadow_strength,
		0.0,
		1.0)


func god_ray_available_layers_for_screen_y(screen_y: float) -> float:
	var height_ratio := clampf(
		(1.0 - clampf(screen_y, 0.0, 1.0)) / 0.5,
		0.0,
		1.0)
	return 1.0 + height_ratio * 7.0


func god_ray_visible_layers(
		spot_energy: float,
		screen_y: float) -> float:
	return minf(
		clampf(spot_energy, 0.0, 1.0) * 8.0,
		god_ray_available_layers_for_screen_y(screen_y))


func _refresh_cloud_shadow_layout() -> void:
	var day := GameState.day
	if day == _cloud_shadow_layout_day:
		return
	_cloud_shadow_layout_day = day
	var settings: Dictionary = WorldWeather.config.get("cloud_shadow", {})
	var range_px := maxf(float(settings.get(
		"layout_offset_range_px",
		8192.0)), 0.0)
	var rng := RandomNumberGenerator.new()
	var seed_value := 2166136261
	var key := "cloud-shadow-layout:%d" % day
	for index in range(key.length()):
		seed_value = seed_value ^ key.unicode_at(index)
		seed_value = int((seed_value * 16777619) & 0x7fffffff)
	rng.seed = seed_value
	_cloud_shadow_layout_offset = Vector2(
		rng.randf_range(-range_px, range_px),
		rng.randf_range(-range_px, range_px))
	var direction_index := rng.randi_range(0, 3)
	_cloud_shadow_drift_direction = Vector2.from_angle(
		PI * 0.25 + float(direction_index) * PI * 0.5)


func weather_visual_state_to_dict() -> Dictionary:
	# 天气事件本体由 WorldWeather 保存；这里只保存事件淡出后仍会残留的视觉状态。
	return {
		"version": 1,
		"rain_visual_strength": _rain_visual_strength,
		"rain_wetness": _rain_wetness,
		"rain_puddle_strength": _rain_puddle_strength,
		"rain_puddle_was_raining": _rain_puddle_was_raining,
		"rain_puddle_linger_remaining_hours":
			_rain_puddle_linger_remaining_hours,
		"rain_size": _rain_size_id,
		"puddle_size": _puddle_size_id,
		"snow_visual_strength": _snow_visual_strength,
		"snow_cover_amount": _snow_cover_amount,
		"snow_slush_amount": _snow_slush_amount,
		"snow_size": _snow_size_id,
		"winter_snow_residual": _winter_snow_residual,
		"snow_season_id": _snow_season_id,
		"cloud_shadow_drift_offset_px": _cloud_shadow_drift_offset_px,
	}


func apply_weather_visual_state(saved: Dictionary) -> void:
	var has_saved_state := not saved.is_empty()
	_rain_visual_strength = clampf(
		float(saved.get("rain_visual_strength", 0.0))
			if has_saved_state else 0.0,
		0.0,
		1.0)
	_rain_wetness = clampf(
		float(saved.get("rain_wetness", 0.0))
			if has_saved_state else 0.0,
		0.0,
		1.0)
	_rain_puddle_strength = clampf(
		float(saved.get("rain_puddle_strength", 0.0))
			if has_saved_state else 0.0,
		0.0,
		1.0)
	_rain_puddle_was_raining = bool(saved.get(
		"rain_puddle_was_raining",
		false)) if has_saved_state else false
	_rain_puddle_linger_remaining_hours = maxf(
		float(saved.get(
			"rain_puddle_linger_remaining_hours",
			0.0)) if has_saved_state else 0.0,
		0.0)
	_snow_visual_strength = clampf(
		float(saved.get("snow_visual_strength", 0.0))
			if has_saved_state else 0.0,
		0.0,
		1.0)
	_snow_cover_amount = clampf(
		float(saved.get("snow_cover_amount", 0.0))
			if has_saved_state else 0.0,
		0.0,
		1.0)
	_snow_slush_amount = clampf(
		float(saved.get("snow_slush_amount", 0.0))
			if has_saved_state else 0.0,
		0.0,
		1.0)
	_rain_size_id = str(saved.get("rain_size", "")) \
		if has_saved_state else ""
	_puddle_size_id = str(saved.get("puddle_size", "")) \
		if has_saved_state else ""
	_snow_size_id = str(saved.get("snow_size", "")) \
		if has_saved_state else ""
	_winter_snow_residual = bool(saved.get(
		"winter_snow_residual",
		false)) if has_saved_state else false
	_snow_season_id = str(saved.get("snow_season_id", "spring")) \
		if has_saved_state else "spring"
	_cloud_shadow_drift_offset_px = Vector2.ZERO
	if has_saved_state:
		var cloud_offset_value: Variant = saved.get(
			"cloud_shadow_drift_offset_px",
			Vector2.ZERO)
		if cloud_offset_value is Vector2:
			_cloud_shadow_drift_offset_px = cloud_offset_value
		elif cloud_offset_value is Array \
				and (cloud_offset_value as Array).size() >= 2:
			_cloud_shadow_drift_offset_px = Vector2(
				float(cloud_offset_value[0]),
				float(cloud_offset_value[1]))
	_rain_size_profile = _weather_size_profile(
		"rain",
		_rain_size_id) if _rain_size_id != "" else {}
	_puddle_size_profile = _weather_size_profile(
		"puddle",
		_puddle_size_id) if _puddle_size_id != "" else {}
	_snow_fall_profile = _weather_size_profile(
		"snow_fall",
		_snow_size_id) if _snow_size_id != "" else {}
	_snow_ground_profile = _weather_size_profile(
		"snow_ground",
		_snow_size_id) if _snow_size_id != "" else {}
	_rain_particle_amount = -1
	_rain_effects_were_active = false
	_rain_reflection_refresh_elapsed = 0.0
	_rain_viewport_refresh_elapsed = 0.0
	_rain_camera_valid = false


func _update_rain_visual_strength(delta: float) -> void:
	var active_rain_profile := _active_weather_size_profile("rain")
	if not active_rain_profile.is_empty():
		_rain_size_profile = active_rain_profile
		var active_rain := WorldWeather.get_active_weather_event("rain")
		_rain_size_id = str(active_rain.get("size", "medium"))
		_puddle_size_profile = _active_weather_size_profile("puddle")
	var target := WorldWeather.weather_event_visual_strength("rain")
	var game_hours_delta := _game_hours_delta(delta)
	var speed := 2.4 if target > _rain_visual_strength else 4.0
	_rain_visual_strength = move_toward(
		_rain_visual_strength,
		target,
		maxf(delta, 0.0) * speed)
	if target > 0.001:
		_rain_wetness = move_toward(
			_rain_wetness,
			clampf(target, 0.0, 1.0),
			maxf(game_hours_delta, 0.0) / 0.4)
	else:
		var wet_dry_hours := 0.75 / maxf(
			WindField.wet_dry_multiplier(),
			0.01)
		_rain_wetness = move_toward(
			_rain_wetness,
			0.0,
			maxf(game_hours_delta, 0.0) / maxf(wet_dry_hours, 0.05))
	_update_rain_puddle_strength(game_hours_delta)


func _update_rain_puddle_strength(game_hours_delta: float) -> void:
	var event := WorldWeather.get_active_weather_event("rain")
	var weather_config: Dictionary = WorldWeather.config
	if not event.is_empty():
		_puddle_size_profile = _weather_size_profile(
			"puddle",
			str(event.get("size", "medium")))
		_puddle_size_id = str(event.get("size", "medium"))
		_rain_puddle_was_raining = true
		_rain_puddle_linger_remaining_hours = maxf(
			float(weather_config.get("rain_puddle_linger_hours", 3.0)),
			0.0) * maxf(_weather_profile_value(
				_puddle_size_profile,
				"linger_scale"), 0.0)
		var duration := maxf(
			float(event.get("duration_hours", 0.001)),
			0.001)
		var remaining := clampf(
			float(event.get("remaining_hours", 0.0)),
			0.0,
			duration)
		var elapsed := maxf(duration - remaining, 0.0)
		var delay := maxf(
			float(weather_config.get("rain_puddle_delay_hours", 0.75)),
			0.0) * maxf(_weather_profile_value(
				_puddle_size_profile,
				"delay_scale"), 0.0)
		var formation := maxf(
			float(weather_config.get(
				"rain_puddle_formation_hours",
				1.25)),
			0.001) * maxf(_weather_profile_value(
				_puddle_size_profile,
				"formation_scale"), 0.001)
		var spec: Dictionary = event.get("spec", {})
		var event_intensity := clampf(
			float(spec.get("intensity", 1.0)),
			0.0,
			1.0)
		var max_wetness := clampf(
			(0.35 + event_intensity * 0.65)
				* _weather_profile_value(
					_puddle_size_profile,
					"intensity_scale"),
			0.0,
			1.0)
		var target := smoothstep(
			delay,
			delay + formation,
			elapsed) * max_wetness
		_rain_puddle_strength = maxf(_rain_puddle_strength, target)
		return
	var was_raining := _rain_puddle_was_raining
	_rain_puddle_was_raining = false
	if _rain_puddle_strength <= 0.0001:
		_rain_puddle_strength = 0.0
		return
	if _rain_puddle_linger_remaining_hours > 0.0:
		_rain_puddle_linger_remaining_hours = maxf(
			_rain_puddle_linger_remaining_hours
				- maxf(game_hours_delta, 0.0),
			0.0)
		return
	if not was_raining and game_hours_delta <= 0.0:
		return
	var dry_hours := maxf(
		float(weather_config.get("rain_puddle_dry_hours", 1.5))
			* _weather_profile_value(
				_puddle_size_profile,
				"dry_scale")
			/ maxf(WindField.wet_dry_multiplier(), 0.01),
		0.05)
	_rain_puddle_strength = move_toward(
		_rain_puddle_strength,
		0.0,
		maxf(game_hours_delta, 0.0) / dry_hours)


func _update_snow(state: Dictionary, delta: float) -> void:
	_refresh_snow_cover_layout()
	var current_season := SeasonCalendar.current_season_id()
	if current_season != _snow_season_id:
		if _snow_season_id == "winter" \
				and current_season == "spring" \
				and _snow_cover_amount > 0.01:
			_winter_snow_residual = true
		elif current_season != "spring":
			_winter_snow_residual = false
		_snow_season_id = current_season
	if current_season != "spring":
		_winter_snow_residual = false
	var active_snow_fall_profile := _active_visual_size_profile(
		"snow",
		"snow_fall")
	var active_snow_ground_profile := _active_visual_size_profile(
		"snow",
		"snow_ground")
	if not active_snow_fall_profile.is_empty():
		_snow_fall_profile = active_snow_fall_profile
	if not active_snow_ground_profile.is_empty():
		_snow_ground_profile = active_snow_ground_profile
	if not active_snow_fall_profile.is_empty() \
			or not active_snow_ground_profile.is_empty():
		var active_snow := WorldWeather.get_active_weather_event("snow")
		_snow_size_id = str(active_snow.get("size", "medium"))
	var particle_target := WorldWeather.weather_event_visual_strength(
		"snow")
	var winter_base_ground_profile := _weather_size_profile(
		"snow_ground",
		"small")
	var winter_base_ground_target := 0.0
	if SeasonCalendar.current_season_id() == "winter":
		winter_base_ground_target = _weather_profile_value(
			winter_base_ground_profile,
			"visual_intensity_scale",
			1.0)
		if active_snow_ground_profile.is_empty():
			_snow_ground_profile = winter_base_ground_profile
	var event_cover_target := particle_target * _weather_profile_value(
			_snow_ground_profile,
			"visual_intensity_scale")
	var cover_target := maxf(
		event_cover_target,
		winter_base_ground_target)
	var particle_speed := 2.2 if particle_target > _snow_visual_strength \
		else 1.2
	var effect_delta := _fog_time_delta(delta)
	var game_hours_delta := _game_hours_delta(delta)
	_snow_visual_strength = move_toward(
		_snow_visual_strength,
		particle_target,
		maxf(effect_delta, 0.0) * particle_speed)
	var cover_speed := _snow_cover_rate_per_second(
		cover_target > _snow_cover_amount,
		_snow_size_id if _snow_size_id != "" else "small")
	var was_melting := cover_target < _snow_cover_amount
	if cover_target < _snow_cover_amount \
			and WorldWeather.weather_event_visual_strength("rain") > 0.001:
		cover_speed *= 6.0
	_snow_cover_amount = move_toward(
		_snow_cover_amount,
		clampf(cover_target, 0.0, 1.0),
		maxf(effect_delta, 0.0) * maxf(cover_speed, 0.0))
	_update_snow_slush(game_hours_delta, was_melting)
	if _snow_cover_amount <= 0.001:
		_winter_snow_residual = false
	if snow_layer == null or snow_particles == null:
		return
	var visible := _snow_visual_strength > 0.001
	snow_layer.visible = visible
	snow_particles.emitting = visible
	if not visible:
		snow_particles.amount_ratio = 0.0
		return
	var viewport_size := Vector2(get_viewport().get_visible_rect().size)
	var camera_origin := camera.get_screen_center_position() \
		if camera != null else Vector2.ZERO
	var camera_zoom := camera.zoom if camera != null else Vector2.ONE
	var visible_world_size := viewport_size / Vector2(
		maxf(camera_zoom.x, 0.001),
		maxf(camera_zoom.y, 0.001))
	var inverse_screen_zoom := 1.0 / maxf(
		(absf(camera_zoom.x) + absf(camera_zoom.y)) * 0.5,
		0.001)
	var wind_speed := WindField.snow_wind_speed_px() \
		* _weather_profile_value(
			_snow_fall_profile,
			"fall_speed_scale")
	var fall_speed := maxf(float(WorldWeather.config.get(
		"snow_fall_speed",
		68.0)) * _weather_profile_value(
			_snow_fall_profile,
			"fall_speed_scale"), 1.0)
	var wind_ratio := wind_speed / fall_speed
	snow_particles.position = camera_origin
	snow_process_material.emission_box_extents = Vector3(
		visible_world_size.x * 0.62,
		visible_world_size.y * 0.55,
		0.0)
	snow_process_material.direction = Vector3(
		wind_ratio,
		1.0,
		0.0).normalized()
	snow_particles.amount_ratio = clampf(
		(0.15 + _snow_visual_strength * 0.85)
			* _weather_profile_value(
				_snow_fall_profile,
				"particle_amount_scale")
			/ _snow_particle_amount_max_scale,
		0.0,
		1.0)
	var snow_particle_scale := _weather_profile_value(
		_snow_fall_profile,
		"particle_scale") * inverse_screen_zoom
	snow_process_material.scale_min = 0.55 * snow_particle_scale
	snow_process_material.scale_max = 1.15 * snow_particle_scale
	snow_process_material.initial_velocity_min = 24.0 * inverse_screen_zoom
	snow_process_material.initial_velocity_max = 62.0 * inverse_screen_zoom
	snow_process_material.gravity = Vector3(
		wind_speed * 0.35 * inverse_screen_zoom,
		fall_speed * inverse_screen_zoom,
		0.0)
	snow_particles.speed_scale = 0.0
	if not GameClock.paused \
			and GameClock.phase == GameClock.Phase.RUNNING:
		snow_particles.speed_scale = clampf(
			GameClock.time_scale(),
			0.35,
			4.0)
	var sun_energy := float(state.get("sun_energy", 0.0))
	var sky_energy := float(state.get("sky_energy", 0.0))
	var night_factor := 1.0 - smoothstep(0.02, 0.36, sun_energy)
	var day_color := Color.from_string(
		str(WorldWeather.config.get("snow_color", "#e3f1f7")),
		Color("#e3f1f7"))
	var night_color := Color.from_string(
		str(WorldWeather.config.get(
			"snow_night_color",
			"#9fb9cb")),
		Color("#9fb9cb"))
	var particle_color := day_color.lerp(night_color, night_factor * 0.82)
	var light_factor := 0.42 + 0.58 * smoothstep(
		0.02,
		0.72,
		maxf(sun_energy, sky_energy))
	particle_color *= light_factor
	particle_color.a = _snow_visual_strength
	snow_particles.modulate = particle_color


func _refresh_snow_cover_layout() -> void:
	var day := GameState.day
	if day == _snow_cover_layout_day:
		return
	_snow_cover_layout_day = day
	var rng := RandomNumberGenerator.new()
	var seed_value := 2166136261
	var key := "snow-cover-layout:%d" % day
	for index in range(key.length()):
		seed_value = seed_value ^ key.unicode_at(index)
		seed_value = int((seed_value * 16777619) & 0x7fffffff)
	rng.seed = seed_value
	_snow_cover_layout_offset = Vector2(
		rng.randf_range(-8192.0, 8192.0),
		rng.randf_range(-8192.0, 8192.0))


func _refresh_rain_puddle_layout() -> void:
	var rain_day := WorldWeather.day
	if rain_day == _rain_puddle_layout_day:
		return
	_rain_puddle_layout_day = rain_day
	_rain_puddle_layout_offset = _rain_puddle_layout_offset_for_day(rain_day)


func _rain_puddle_layout_offset_for_day(day: int) -> Vector2:
	var rng := RandomNumberGenerator.new()
	var seed_value := 2166136261
	var key := "rain-layout:%d" % day
	for index in range(key.length()):
		seed_value = seed_value ^ key.unicode_at(index)
		seed_value = int((seed_value * 16777619) & 0x7fffffff)
	rng.seed = seed_value
	return Vector2(
		rng.randf_range(-8192.0, 8192.0),
		rng.randf_range(-8192.0, 8192.0))


func _refresh_grass_noise_shadow_seed() -> void:
	var day := GameState.day
	if day == _grass_noise_shadow_day:
		return
	_grass_noise_shadow_day = day
	var seed_data := _grass_noise_shadow_seed_for_day(day)
	_grass_noise_shadow_offset = seed_data["offset"]
	_grass_noise_shadow_rotation = float(seed_data["rotation"])
	_grass_noise_shadow_scale_px = float(seed_data["scale_px"])
	_grass_noise_shadow_drift = seed_data["drift"]


func _grass_noise_shadow_seed_for_day(day: int) -> Dictionary:
	var settings: Dictionary = config.get("grass_noise_shadow", {})
	var scale_range: Array = settings.get(
		"scale_range_px",
		[1500.0, 2100.0])
	var drift_range: Array = settings.get(
		"drift_px_per_second",
		[1.6, 3.2])
	var rng := RandomNumberGenerator.new()
	var seed_value := 2166136261
	var key := "grass-noise-shadow:%d" % day
	for index in range(key.length()):
		seed_value = seed_value ^ key.unicode_at(index)
		seed_value = int((seed_value * 16777619) & 0x7fffffff)
	rng.seed = seed_value
	var drift_speed := rng.randf_range(
		float(drift_range[0]) if drift_range.size() > 0 else 1.6,
		float(drift_range[1]) if drift_range.size() > 1 else 3.2)
	var drift_angle := rng.randf_range(0.0, TAU)
	return {
		"offset": Vector2(
			rng.randf_range(-8192.0, 8192.0),
			rng.randf_range(-8192.0, 8192.0)),
		"rotation": rng.randf_range(0.0, TAU),
		"scale_px": rng.randf_range(
			float(scale_range[0]) if scale_range.size() > 0 else 1500.0,
			float(scale_range[1]) if scale_range.size() > 1 else 2100.0),
		"drift": Vector2.from_angle(drift_angle) * drift_speed,
	}


func _rain_adjusted_light_state(source: Dictionary) -> Dictionary:
	if _rain_visual_strength <= 0.0001 or source.is_empty():
		return source
	var weather_config: Dictionary = WorldWeather.config
	var rain := clampf(_rain_visual_strength, 0.0, 1.0)
	var state := source.duplicate()
	state["sun_energy"] = float(source.get("sun_energy", 0.0)) * lerpf(
		1.0,
		float(weather_config.get("rain_sun_energy_factor", 0.56)),
		rain)
	state["sky_energy"] = float(source.get("sky_energy", 0.0)) * lerpf(
		1.0,
		float(weather_config.get("rain_sky_energy_factor", 0.76)),
		rain)
	state["exposure"] = float(source.get("exposure", 1.0)) * lerpf(
		1.0,
		float(weather_config.get("rain_exposure_factor", 0.89)),
		rain)
	state["sun_color"] = (source.get(
		"sun_color",
		Color.WHITE) as Color).lerp(
			Color.from_string(
				str(weather_config.get("rain_sun_color", "#d3d9d5")),
				Color(0.83, 0.85, 0.84)),
			rain * 0.62)
	state["sky_color"] = (source.get(
		"sky_color",
		Color.WHITE) as Color).lerp(
			Color.from_string(
				str(weather_config.get("rain_sky_color", "#83969a")),
				Color(0.51, 0.59, 0.60)),
			rain * 0.54)
	return state


func _snow_adjusted_light_state(source: Dictionary) -> Dictionary:
	var event := WorldWeather.get_active_weather_event("snow")
	if event.is_empty() or source.is_empty():
		return source
	var size_profile := _weather_size_profile(
		"snow_ground",
		str(event.get("size", "medium")))
	var strength := WorldWeather.weather_event_envelope("snow") \
		* _weather_profile_value(
			size_profile,
			"visual_intensity_scale")
	if strength <= 0.0001:
		return source
	var spec: Dictionary = event.get("spec", {})
	var state := source.duplicate()
	state["sun_energy"] = float(source.get("sun_energy", 0.0)) * lerpf(
		1.0,
		float(spec.get("sun_energy_factor", 0.18)),
		strength)
	state["sky_energy"] = float(source.get("sky_energy", 0.0)) * lerpf(
		1.0,
		float(spec.get("sky_energy_factor", 0.80)),
		strength)
	state["exposure"] = float(source.get("exposure", 1.0)) * lerpf(
		1.0,
		float(spec.get("exposure_factor", 0.92)),
		strength)
	state["shadow_alpha"] = float(source.get("shadow_alpha", 0.0)) * lerpf(
		1.0,
		float(spec.get("shadow_alpha_factor", 0.22)),
		strength)
	state["shadow_softness"] = lerpf(
		float(source.get("shadow_softness", 0.5)),
		1.0,
		strength * 0.72)
	state["sun_color"] = (source.get(
		"sun_color",
		Color.WHITE) as Color).lerp(
			Color.from_string(
				str(WorldWeather.config.get(
					"snow_sun_color",
					"#e8edf0")),
				Color("#e8edf0")),
			strength * 0.62)
	state["sky_color"] = (source.get(
		"sky_color",
		Color.WHITE) as Color).lerp(
			Color.from_string(
				str(WorldWeather.config.get(
					"snow_sky_color",
					"#9fb5c5")),
				Color("#9fb5c5")),
			strength * 0.58)
	return state


func _update_rain(
		_hour: float,
		delta: float,
		state: Dictionary,
		sun_screen: Vector3,
		lamp_state: Dictionary = {}) -> void:
	_rain_time += _fog_time_delta(delta)
	if rain_layer == null or rain_material == null:
		return
	rain_layer.visible = _rain_visual_strength > 0.001
	if post_material != null:
		post_material.set_shader_parameter(
			"rain_intensity",
			_rain_visual_strength)
		post_material.set_shader_parameter(
			"rain_brightness",
			float(WorldWeather.config.get(
				"rain_post_brightness",
				0.88)))
		post_material.set_shader_parameter(
			"rain_grade_color",
			Color.from_string(
				str(WorldWeather.config.get(
					"rain_post_color",
					"#b8cecf")),
				Color(0.72, 0.81, 0.81)))
	if not rain_layer.visible:
		if rain_particles != null:
			rain_particles.emitting = false
		_update_rain_reflection(
			state,
			sun_screen,
			Vector2(get_viewport().get_visible_rect().size),
			delta)
		return
	var camera_origin: Vector2 = camera.get_screen_center_position() \
		if camera != null else Vector2.ZERO
	var zoom: Vector2 = camera.zoom if camera != null else Vector2.ONE
	var viewport_size := Vector2(get_viewport().get_visible_rect().size)
	var weather_config: Dictionary = WorldWeather.config
	var rain_profile := _rain_size_profile
	var rain_particle_scale := maxf(_weather_profile_value(
		rain_profile,
		"particle_scale"), 0.1)
	var rain_particle_speed_scale := maxf(_weather_profile_value(
		rain_profile,
		"particle_speed_scale"), 0.1)
	var rain_particle_amount_scale := maxf(_weather_profile_value(
		rain_profile,
		"particle_amount_scale"), 0.0)
	var sun_energy := float(state.get("sun_energy", 0.0))
	var sky_energy := float(state.get("sky_energy", 0.0))
	var night_factor := 1.0 - smoothstep(0.02, 0.36, sun_energy)
	var rain_visibility := clampf(
		0.22 + sun_energy * 0.90 + sky_energy * 0.55,
		0.22,
		1.0)
	var rain_color := Color.from_string(
		str(weather_config.get("rain_color", "#b9ccd2")),
		Color(0.72, 0.80, 0.82)).lerp(
			state.get("sun_color", Color.WHITE) as Color,
			clampf(sun_energy * 0.18, 0.0, 0.18))
	rain_color = rain_color.lerp(
		Color.from_string(
			str(weather_config.get("rain_night_color", "#52656c")),
			Color(0.32, 0.40, 0.42)),
		night_factor * 0.82).darkened(night_factor * 0.18)
	var local_rain_light := _rain_local_light_sample(
		lamp_state,
		camera_origin)
	var local_rain_boost := clampf(
		float(local_rain_light.get("strength", 0.0)),
		0.0,
		1.0)
	if local_rain_boost > 0.001:
		var local_light_color: Color = local_rain_light.get(
			"color",
			Color.WHITE)
		rain_color = rain_color.lerp(
			local_light_color.lerp(Color.WHITE, 0.28),
			local_rain_boost * 0.62).lightened(
				local_rain_boost * 0.22)
		rain_visibility = clampf(
			rain_visibility + local_rain_boost * 0.55,
			0.0,
			1.0)
	_set_local_light_arrays(
		rain_material,
		lamp_state.get("lights", []),
		int(lamp_state.get("shadow_count", 0)))
	rain_material.set_shader_parameter("camera_origin_px", camera_origin)
	rain_material.set_shader_parameter("camera_zoom", zoom)
	rain_material.set_shader_parameter("viewport_size_px", viewport_size)
	rain_material.set_shader_parameter("rain_time_seconds", _rain_time)
	rain_material.set_shader_parameter(
		"rain_intensity",
		_rain_visual_strength)
	rain_material.set_shader_parameter(
		"rain_density",
		float(weather_config.get("rain_density", 0.72))
			* _weather_profile_value(
				rain_profile,
				"overlay_density_scale"))
	rain_material.set_shader_parameter(
		"rain_slant",
		WindField.rain_slant()
			* _weather_profile_value(
				rain_profile,
				"slant_scale"))
	rain_material.set_shader_parameter("rain_color", rain_color)
	rain_material.set_shader_parameter(
		"rain_opacity",
		float(weather_config.get("rain_opacity", 0.42))
			* _weather_profile_value(
				rain_profile,
				"overlay_opacity_scale")
			* rain_visibility)
	rain_material.set_shader_parameter(
		"rain_mist",
		float(weather_config.get("rain_mist", 0.08)))
	if rain_particles != null:
		rain_particles.position = viewport_size * 0.5
		rain_particles.emission_rect_extents = viewport_size * 0.58
		var animation_speed := 0.0
		if not GameClock.paused \
				and GameClock.phase == GameClock.Phase.RUNNING:
			animation_speed = clampf(GameClock.time_scale(), 0.35, 4.0)
		rain_particles.speed_scale = animation_speed
		rain_particles.emitting = animation_speed > 0.0
		var desired_particle_amount := maxi(
			int(round(float(WorldWeather.config.get(
				"rain_particle_amount",
				120))) * rain_particle_amount_scale),
			32)
		if _rain_particle_amount != desired_particle_amount:
			_rain_particle_amount = desired_particle_amount
			rain_particles.amount = desired_particle_amount
		rain_particles.scale_amount_min = 0.72 * rain_particle_scale
		rain_particles.scale_amount_max = 1.18 * rain_particle_scale
		rain_particles.initial_velocity_min = \
			520.0 * rain_particle_speed_scale
		rain_particles.initial_velocity_max = \
			820.0 * rain_particle_speed_scale
		var rain_gravity_y := 420.0 * rain_particle_speed_scale
		var rain_slant := WindField.rain_slant()
		rain_particles.direction = Vector2(
			rain_slant,
			1.0).normalized()
		rain_particles.gravity = Vector2(
			rain_gravity_y * rain_slant,
			rain_gravity_y)
		rain_particles.modulate = Color(
			rain_color.r,
			rain_color.g,
			rain_color.b,
			rain_visibility)
	_update_rain_reflection(
		state,
		sun_screen,
		viewport_size,
		delta)


func _rain_local_light_sample(
		lamp_state: Dictionary,
		world_position: Vector2) -> Dictionary:
	var total := Color(0.0, 0.0, 0.0, 0.0)
	var strongest := 0.0
	for light in lamp_state.get("lights", []):
		var position: Vector2 = light.get("position", Vector2.ZERO)
		var light_range := maxf(float(light.get("range", 1.0)), 1.0)
		var energy := float(light.get("energy", 0.0))
		if energy <= 0.001:
			continue
		var radial := pow(
			clampf(1.0 - world_position.distance_to(position) \
				/ light_range, 0.0, 1.0),
			maxf(float(light.get("attenuation_power", 2.0)), 0.1))
		var strength := clampf(energy * radial * 0.42, 0.0, 1.0)
		var light_color: Color = light.get("color", Color.WHITE)
		total += Color(
			light_color.r * strength,
			light_color.g * strength,
			light_color.b * strength,
			0.0)
		strongest = maxf(strongest, strength)
	var static_lamp := _nearest_spatial_lamp(world_position)
	if not static_lamp.is_empty():
		var lamp_position: Vector2 = static_lamp["position"]
		var delta := world_position - lamp_position
		delta.y *= float(static_lamp.get("ground_ellipse_aspect", 1.0))
		var distance := delta.length()
		var light_range := maxf(
			float(static_lamp.get("attenuation_range", 128.0)),
			1.0)
		var radial := pow(
			clampf(1.0 - distance / light_range, 0.0, 1.0),
			maxf(float(static_lamp.get("attenuation_power", 4.0)), 0.1))
		var strength := clampf(
			float(static_lamp.get("lamp_energy", 0.0))
				* radial * 0.42,
			0.0,
			1.0)
		var light_color: Color = static_lamp.get("color", Color.WHITE)
		total += Color(
			light_color.r * strength,
			light_color.g * strength,
			light_color.b * strength,
			0.0)
		strongest = maxf(strongest, strength)
	return {
		"color": Color(
			clampf(total.r, 0.0, 1.0),
			clampf(total.g, 0.0, 1.0),
			clampf(total.b, 0.0, 1.0),
			1.0),
		"strength": strongest,
	}


func _update_rain_reflection(
		state: Dictionary,
		sun_screen: Vector3,
		viewport_size: Vector2,
		delta: float) -> void:
	if rain_reflection_viewport == null:
		return
	var rain_active := _rain_visual_strength > 0.001
	var puddle_active := _rain_puddle_strength > 0.001
	var winter_ice_active := world != null \
		and world.has_method("is_winter_ice_enabled") \
		and bool(world.call("is_winter_ice_enabled"))
	var water_active := world != null \
		and int(world.get("water_cell_count")) > 0 \
		and not winter_ice_active
	var reflection_active := puddle_active or water_active
	var starting := rain_active and not _rain_effects_were_active
	var reflection_starting := reflection_active \
		and not _reflection_effects_were_active
	_rain_effects_were_active = rain_active
	_reflection_effects_were_active = reflection_active
	var camera_origin: Vector2 = camera.get_screen_center_position() \
		if camera != null else Vector2.ZERO
	var camera_zoom: Vector2 = camera.zoom if camera != null else Vector2.ONE
	var camera_changed := not _rain_camera_valid \
		or not _rain_camera_origin.is_equal_approx(camera_origin) \
		or not _rain_camera_zoom.is_equal_approx(camera_zoom)
	_rain_camera_valid = true
	_rain_camera_origin = camera_origin
	_rain_camera_zoom = camera_zoom
	_rain_viewport_refresh_elapsed += maxf(delta, 0.0)
	var refresh_hz := RAIN_VIEWPORT_ACTIVE_HZ \
		if camera_changed or GameClock.time_scale() > 1.01 \
		else RAIN_VIEWPORT_IDLE_HZ
	var refresh_due := starting or reflection_starting \
		or camera_changed \
		or _rain_viewport_refresh_elapsed >= 1.0 / refresh_hz
	if refresh_due:
		_rain_viewport_refresh_elapsed = 0.0
	rain_reflection_viewport.render_target_update_mode = \
		SubViewport.UPDATE_ONCE if reflection_active and refresh_due \
		else SubViewport.UPDATE_DISABLED
	if starting and rain_particles != null:
		rain_particles.restart(true)
	if not reflection_active and not rain_active:
		return
	if reflection_active:
		_rain_reflection_refresh_elapsed += maxf(delta, 0.0)
		if reflection_starting or _rain_reflection_refresh_elapsed >= 0.25:
			_rain_reflection_refresh_elapsed = 0.0
			_refresh_rain_reflection_sources()
			_sync_rain_reflection_proxies(true)
		else:
			_sync_rain_reflection_proxies(false)
	if not reflection_active:
		return
	var reflection_scale := clampf(
		float(WorldWeather.config.get("rain_reflection_scale", 0.5)),
		0.25,
		1.0)
	var reflection_size := Vector2i(
		maxi(int(round(viewport_size.x * reflection_scale)), 320),
		maxi(int(round(viewport_size.y * reflection_scale)), 180))
	if rain_reflection_viewport.size != reflection_size:
		rain_reflection_viewport.size = reflection_size
	var reflection_viewport_scale := Vector2(reflection_size) / viewport_size
	var reflection_scale_transform := Transform2D(
		Vector2(reflection_viewport_scale.x, 0.0),
		Vector2(0.0, reflection_viewport_scale.y),
		Vector2.ZERO)
	rain_reflection_viewport.canvas_transform = \
		reflection_scale_transform * get_viewport().get_canvas_transform()
	if rain_reflection_sky_material != null:
		_set_sky_reflection_parameters(rain_reflection_sky_material)
		rain_reflection_sky_material.set_shader_parameter(
			"rain_intensity",
			_rain_puddle_strength)


func _set_rain_material_parameters(material: ShaderMaterial) -> void:
	var weather_config: Dictionary = WorldWeather.config
	material.set_shader_parameter(
		"rain_noise_texture",
		PUDDLE_SHAPE_NOISE_TEXTURE)
	material.set_shader_parameter(
		"water_reflection_texture",
		rain_reflection_viewport.get_texture())
	material.set_shader_parameter("rain_intensity", _rain_visual_strength)
	material.set_shader_parameter("rain_wetness", _rain_wetness)
	material.set_shader_parameter(
		"rain_puddle_intensity",
		_rain_puddle_strength)
	material.set_shader_parameter("rain_time_seconds", _rain_time)
	material.set_shader_parameter(
		"rain_puddle_threshold",
		float(weather_config.get("rain_puddle_threshold", 0.48))
			+ _weather_profile_value(
				_puddle_size_profile,
				"threshold_offset",
				0.0))
	material.set_shader_parameter(
		"rain_puddle_deep_threshold",
		float(weather_config.get("rain_puddle_deep_threshold", 0.56))
			+ _weather_profile_value(
				_puddle_size_profile,
				"deep_threshold_offset",
				0.0))
	material.set_shader_parameter(
		"rain_puddle_edge_softness",
		float(weather_config.get("rain_puddle_edge_softness", 0.04)))
	material.set_shader_parameter(
		"rain_puddle_depth_softness",
		float(weather_config.get("rain_puddle_depth_softness", 0.025)))
	material.set_shader_parameter(
		"rain_puddle_scale_px",
		float(weather_config.get("rain_puddle_scale_px", 1680.0))
			* _weather_profile_value(
				_puddle_size_profile,
				"scale_factor"))
	material.set_shader_parameter(
		"rain_puddle_y_compression",
		float(weather_config.get("rain_puddle_y_compression", 1.951633)))
	material.set_shader_parameter(
		"rain_puddle_offset_px",
		_rain_puddle_layout_offset)
	material.set_shader_parameter(
		"rain_reflection_strength",
		float(weather_config.get("rain_reflection_strength", 0.78))
			* _weather_profile_value(
				_puddle_size_profile,
				"reflection_scale"))


func _set_buildable_water_parameters(material: ShaderMaterial) -> void:
	if world == null or material == null:
		return
	var field_texture := world.get(
		"water_field_texture") as Texture2D
	var cell_count := int(world.get("water_cell_count"))
	var is_overlay := bool(material.get_meta(
		"buildable_water_overlay",
		false))
	var is_surface_only := bool(material.get_meta(
		"buildable_water_surface_only",
		false))
	var is_bed_caustic := bool(material.get_meta(
		"buildable_water_bed_caustic",
		false))
	var winter_ice_active := world.has_method("is_winter_ice_enabled") \
		and bool(world.call("is_winter_ice_enabled"))
	var grid_value: Variant = world.get("grid_size")
	var grid: Vector2i = grid_value if grid_value is Vector2i \
		else Vector2i(128, 80)
	material.set_shader_parameter(
		"buildable_water_field_texture",
		field_texture)
	material.set_shader_parameter(
		"buildable_water_fill_mask_texture",
		WATER_FILL_MASK_TEXTURE)
	material.set_shader_parameter(
		"buildable_water_static_ice_texture",
		WATER_STATIC_ICE_TEXTURE)
	material.set_shader_parameter(
		"buildable_water_caustic_texture",
		WATER_CAUSTIC_TEXTURE)
	material.set_shader_parameter(
		"buildable_water_caustic_enabled",
		1.0 if is_bed_caustic and not winter_ice_active else 0.0)
	material.set_shader_parameter(
		"buildable_water_caustic_scale_px",
		BUILDABLE_WATER_CAUSTIC_SCALE_PX)
	material.set_shader_parameter(
		"buildable_water_caustic_vertical_scale",
		BUILDABLE_WATER_CAUSTIC_VERTICAL_SCALE)
	material.set_shader_parameter(
		"buildable_water_caustic_offset_px",
		BUILDABLE_WATER_CAUSTIC_OFFSET_PX)
	material.set_shader_parameter(
		"buildable_water_caustic_speed_a",
		BUILDABLE_WATER_CAUSTIC_SPEED_A)
	material.set_shader_parameter(
		"buildable_water_caustic_speed_b",
		BUILDABLE_WATER_CAUSTIC_SPEED_B)
	material.set_shader_parameter(
		"buildable_water_caustic_strength",
		BUILDABLE_WATER_CAUSTIC_STRENGTH)
	material.set_shader_parameter(
		"buildable_water_caustic_opacity_multiplier",
		BUILDABLE_WATER_CAUSTIC_OPACITY_MULTIPLIER)
	material.set_shader_parameter(
		"buildable_water_static_ice",
		1.0 if is_surface_only and winter_ice_active else 0.0)
	material.set_shader_parameter(
		"buildable_water_static_ice_size_px",
		Vector2(WATER_STATIC_ICE_TEXTURE.get_size()))
	material.set_shader_parameter(
		"buildable_water_static_ice_y_compression",
		World.TEXTURE_Y_COMPRESSION)
	material.set_shader_parameter(
		"buildable_water_surface_only",
		1.0 if is_surface_only else 0.0)
	material.set_shader_parameter(
		"buildable_water_surface_alpha",
		BUILDABLE_WATER_SURFACE_ALPHA)
	material.set_shader_parameter(
		"water_surface_max_alpha",
		BUILDABLE_WATER_SURFACE_MAX_ALPHA)
	material.set_shader_parameter(
		"buildable_water_ripple_world_px",
		BUILDABLE_WATER_RIPPLE_WORLD_PX)
	material.set_shader_parameter(
		"buildable_water_ripple_screen_scale",
		_water_ripple_screen_scale())
	material.set_shader_parameter(
		"buildable_water_ripple_scale_px",
		BUILDABLE_WATER_RIPPLE_SCALE_PX)
	material.set_shader_parameter(
		"buildable_water_ripple_speed",
		BUILDABLE_WATER_RIPPLE_SPEED)
	material.set_shader_parameter(
		"buildable_water_ripple_vertical_ratio",
		BUILDABLE_WATER_RIPPLE_VERTICAL_RATIO)
	material.set_shader_parameter(
		"buildable_water_grid_size_cells",
		Vector2(float(grid.x), float(grid.y)))
	material.set_shader_parameter(
		"buildable_water_cell_size_px",
		float(World.CELL))
	material.set_shader_parameter(
		"buildable_water_enabled",
		1.0 if is_overlay and cell_count > 0 \
			and field_texture != null else 0.0)
	material.set_shader_parameter(
		"buildable_water_level",
		float(world.get("water_level")))
	material.set_shader_parameter(
		"buildable_water_time_seconds",
		_water_time)


func _water_ripple_screen_scale() -> Vector2:
	var viewport_size := get_viewport().get_visible_rect().size
	var zoom := camera.zoom if camera != null else Vector2.ONE
	return _water_ripple_screen_scale_for(zoom, viewport_size)


func _water_ripple_screen_scale_for(
		zoom: Vector2,
		viewport_size: Vector2) -> Vector2:
	return Vector2(
		zoom.x / maxf(viewport_size.x, 1.0),
		zoom.y / maxf(viewport_size.y, 1.0))


func _shadow_state_key(
		sun_screen: Vector3,
		lamp_state: Dictionary,
		player_foot: Vector2) -> String:
	var camera_position := camera.get_screen_center_position() \
		if camera != null \
		else Vector2.ZERO
	var zoom := camera.zoom if camera != null else Vector2.ONE
	var light_signature: Array[String] = []
	for light in lamp_state["lights"]:
		var position: Vector2 = light["position"]
		light_signature.append("%s:%s:%s" % [
			snappedf(position.x, 1.0),
			snappedf(position.y, 1.0),
			snappedf(float(light["energy"]), 0.01),
		])
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		snappedf(camera_position.x, 0.5),
		snappedf(camera_position.y, 0.5),
		snappedf(zoom.x, 0.001),
		snappedf(sun_screen.x, 0.002),
		snappedf(sun_screen.y, 0.002),
		snappedf(sun_screen.z, 0.002),
		snappedf(player_foot.x, 1.0),
		snappedf(player_foot.y, 1.0),
		",".join(light_signature),
	]


func _sync_actor_2d_lamp_shadows(delta: float = 1.0 / 60.0) -> void:
	var seen: Dictionary = {}
	var viewport_rect := _lamp_viewport_world_rect()
	var lamp_limit := _actor_analytic_lamp_limit()
	for actor_value in get_tree().get_nodes_in_group("customers"):
		var actor := actor_value as Node2D
		if actor == null or not is_instance_valid(actor) \
				or not actor.is_visible_in_tree() \
				or actor.get("_inside_building") != null:
			continue
		var sprite := actor.get_node_or_null("Sprite") as Sprite2D
		if sprite == null or not sprite.is_visible_in_tree():
			continue
		var foot := sprite.to_global(Vector2(
			0.0,
			sprite.get_rect().end.y))
		if not viewport_rect.has_point(foot):
			continue
		seen[actor] = true
		_update_actor_2d_lamp_shadow(
			actor,
			sprite,
			foot,
			lamp_limit,
			delta)
	var player := world.get("player_avatar") as Node2D
	if player != null and is_instance_valid(player) \
			and player.is_visible_in_tree() \
			and not bool(player.get("inside_reception")):
		var player_sprite := player.get_node_or_null("Sprite") as Sprite2D
		if player_sprite != null and player_sprite.is_visible_in_tree():
			var player_foot := player_sprite.to_global(Vector2(
				0.0,
				player_sprite.get_rect().end.y))
			if viewport_rect.has_point(player_foot):
				seen[player] = true
				_update_actor_2d_lamp_shadow(
					player,
					player_sprite,
					player_foot,
					lamp_limit,
					delta)
	for actor_value in analytic_actor_lamp_shadows.keys():
		if not is_instance_valid(actor_value):
			_remove_actor_2d_lamp_shadows(actor_value)
			continue
		var actor := actor_value as Node2D
		if actor != null and seen.has(actor):
			continue
		_remove_actor_2d_lamp_shadows(actor_value)


func _actor_analytic_lamp_limit() -> int:
	if camera == null:
		return ACTOR_LAMP_SHADOW_MAX_LIGHTS
	var zoom := camera.zoom.y
	if zoom < 0.8:
		return 1
	if zoom < 1.2:
		return 2
	if zoom < 1.8:
		return 3
	return ACTOR_LAMP_SHADOW_MAX_LIGHTS


func _nearest_spatial_lamps(
		world_position: Vector2,
		max_count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _lamp_spatial_candidates.is_empty() or max_count <= 0:
		return result
	var cell := Vector2i(
		floori(world_position.x / LAMP_SPATIAL_CELL_PX),
		floori(world_position.y / LAMP_SPATIAL_CELL_PX))
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var lights: Array = _lamp_spatial_candidates.get(
				Vector2i(x, y),
				[])
			for light_value in lights:
				var light := light_value as Dictionary
				var delta: Vector2 = world_position - light["position"]
				delta.y *= float(light.get("ground_ellipse_aspect", 1.0))
				var distance := delta.length()
				var radius := maxf(
					float(light.get("attenuation_range", 128.0)),
					1.0)
				if distance >= radius:
					continue
				var radial := pow(
					clampf(1.0 - distance / radius, 0.0, 1.0),
					maxf(float(light.get("attenuation_power", 4.0)), 0.1))
				var energy := float(light.get("lamp_energy", 0.0))
				if energy <= 0.001:
					continue
				result.append({
					"light": light,
					"score": energy * radial,
					"distance": distance,
					"radius": radius,
					"radial": radial,
				})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"]))
	if result.size() > max_count:
		return result.slice(0, max_count)
	return result


func _update_actor_2d_lamp_shadow(
		actor: Node2D,
		sprite: Sprite2D,
		foot: Vector2,
		lamp_limit: int,
		delta: float = 1.0 / 60.0) -> void:
	var nodes: Array = analytic_actor_lamp_shadows.get(actor, [])
	while nodes.size() < ACTOR_SHADOW_SLOT_CAPACITY:
		var shadow := Sprite2D.new()
		shadow.name = "LampEllipseShadow_%d" % nodes.size()
		# Keep the sprite origin at the actor's foot. The fixed ellipse
		# texture is offset so that its bottom edge sits on that origin, which
		# makes rotation and lengthening pivot from the foot instead of the
		# middle of the body.
		shadow.centered = false
		shadow.offset = Vector2.ZERO
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		shadow.z_as_relative = true
		shadow.z_index = 0
		shadow.show_behind_parent = true
		shadow.modulate = Color(1.0, 1.0, 1.0, 0.0)
		shadow.set_meta("lamp_light_id", 0)
		shadow.set_meta("lamp_light_entry", {})
		shadow.set_meta("pending_light_id", 0)
		shadow.set_meta("pending_light_entry", {})
		actor.add_child(shadow)
		nodes.append(shadow)
	analytic_actor_lamp_shadows[actor] = nodes
	var nearest := _nearest_spatial_lamps(foot, lamp_limit)
	var desired_entries: Array[Dictionary] = []
	var desired_by_id: Dictionary = {}
	for nearest_entry in nearest:
		var nearest_light: Dictionary = nearest_entry["light"]
		var light_id := _actor_shadow_light_id(nearest_light)
		if light_id == 0 or desired_by_id.has(light_id):
			continue
		var desired_entry := _actor_shadow_entry_for_light(
			nearest_light,
			foot)
		desired_entry["light_id"] = light_id
		desired_entries.append(desired_entry)
		desired_by_id[light_id] = desired_entry

	var assigned: Dictionary = {}
	for shadow_value in nodes:
		var shadow := shadow_value as Sprite2D
		if shadow == null:
			continue
		var current_id := int(shadow.get_meta("lamp_light_id", 0))
		if current_id == 0 or not desired_by_id.has(current_id) \
				or assigned.has(current_id):
			continue
		assigned[current_id] = true
		shadow.set_meta("lamp_light_entry", desired_by_id[current_id])
		shadow.set_meta("pending_light_id", 0)
		shadow.set_meta("pending_light_entry", {})

	var reserved_pending: Dictionary = {}
	for shadow_value in nodes:
		var shadow := shadow_value as Sprite2D
		if shadow == null:
			continue
		var current_id := int(shadow.get_meta("lamp_light_id", 0))
		if assigned.has(current_id):
			continue
		var pending_id := int(shadow.get_meta("pending_light_id", 0))
		if pending_id == 0:
			continue
		if not desired_by_id.has(pending_id) \
				or assigned.has(pending_id) \
				or reserved_pending.has(pending_id):
			shadow.set_meta("pending_light_id", 0)
			shadow.set_meta("pending_light_entry", {})
			continue
		shadow.set_meta(
			"pending_light_entry",
			desired_by_id[pending_id])
		reserved_pending[pending_id] = true

	for desired_entry in desired_entries:
		var desired_id := int(desired_entry["light_id"])
		if assigned.has(desired_id) or reserved_pending.has(desired_id):
			continue
		var candidate: Sprite2D = null
		for shadow_value in nodes:
			var shadow := shadow_value as Sprite2D
			if shadow == null:
				continue
			var current_id := int(shadow.get_meta("lamp_light_id", 0))
			if assigned.has(current_id):
				continue
			if int(shadow.get_meta("pending_light_id", 0)) != 0:
				continue
			if current_id == 0:
				candidate = shadow
				break
			if candidate == null:
				candidate = shadow
		if candidate == null:
			continue
		candidate.set_meta("pending_light_id", desired_id)
		candidate.set_meta("pending_light_entry", desired_entry)
		reserved_pending[desired_id] = true

	var visual_size := sprite.get_rect().size * sprite.scale.abs()
	var texture := actor_shadow_texture
	var texture_size := texture.get_size()
	var local_foot := foot - actor.global_position
	var count_scale := 1.0 / maxf(
		1.0,
		1.0 + float(maxi(desired_entries.size() - 1, 0)) * 0.18)
	var frame_delta := clampf(delta, 0.0, 0.1)
	var fade_in_step := frame_delta / ACTOR_SHADOW_FADE_IN_SECONDS
	var fade_out_step := frame_delta / ACTOR_SHADOW_FADE_OUT_SECONDS
	for index in range(nodes.size()):
		var shadow := nodes[index] as Sprite2D
		if shadow == null:
			continue
		shadow.texture = texture
		shadow.offset = Vector2(-texture_size.x * 0.5, -texture_size.y)
		shadow.position = local_foot
		var current_alpha := shadow.modulate.a
		var current_id := int(shadow.get_meta("lamp_light_id", 0))
		var current_entry: Dictionary = shadow.get_meta(
			"lamp_light_entry",
			{})
		var is_active := current_id != 0 \
			and assigned.has(current_id) \
			and desired_by_id.has(current_id)
		if current_id != 0 and not current_entry.is_empty():
			if is_active:
				current_entry = desired_by_id[current_id]
			else:
				var current_light: Dictionary = current_entry.get(
					"light",
					{})
				if not current_light.is_empty():
					current_entry = _actor_shadow_entry_for_light(
						current_light,
						foot)
			shadow.set_meta("lamp_light_entry", current_entry)
			_update_actor_shadow_geometry(
				shadow,
				current_entry,
				foot,
				visual_size,
				texture_size,
				frame_delta,
				false)
			var target_alpha := _actor_shadow_target_alpha(
				current_entry,
				count_scale) if is_active else 0.0
			var step := fade_in_step if target_alpha > current_alpha \
				else fade_out_step
			current_alpha = move_toward(
				current_alpha,
				target_alpha,
				step)
			if not is_active \
					and current_alpha <= ACTOR_SHADOW_ALPHA_EPSILON:
				current_alpha = 0.0
				current_id = 0
				current_entry = {}
				shadow.set_meta("lamp_light_id", 0)
				shadow.set_meta("lamp_light_entry", {})
		if current_id == 0:
			var pending_id := int(shadow.get_meta(
				"pending_light_id",
				0))
			var pending_entry: Dictionary = shadow.get_meta(
				"pending_light_entry",
				{})
			if pending_id != 0 and not pending_entry.is_empty():
				current_id = pending_id
				current_entry = pending_entry
				shadow.set_meta("lamp_light_id", current_id)
				shadow.set_meta("lamp_light_entry", current_entry)
				shadow.set_meta("pending_light_id", 0)
				shadow.set_meta("pending_light_entry", {})
				_update_actor_shadow_geometry(
					shadow,
					current_entry,
					foot,
					visual_size,
					texture_size,
					frame_delta,
					true)
				var target_alpha := _actor_shadow_target_alpha(
					current_entry,
					count_scale)
				current_alpha = move_toward(
					0.0,
					target_alpha,
					fade_in_step)
		shadow.modulate = Color(
			1.0,
			1.0,
			1.0,
			current_alpha)
		shadow.visible = current_id != 0 \
			and current_alpha > ACTOR_SHADOW_ALPHA_EPSILON


func _actor_shadow_light_id(light: Dictionary) -> int:
	var owner_value: Variant = light.get("building", null)
	if owner_value is Object and is_instance_valid(owner_value):
		return (owner_value as Object).get_instance_id()
	return 0


func _actor_shadow_entry_for_light(
		light: Dictionary,
		foot: Vector2) -> Dictionary:
	var light_position: Vector2 = light.get("position", foot)
	var delta := foot - light_position
	delta.y *= float(light.get("ground_ellipse_aspect", 1.0))
	var distance := delta.length()
	var radius := maxf(
		float(light.get("attenuation_range", 128.0)),
		1.0)
	var radial := pow(
		clampf(1.0 - distance / radius, 0.0, 1.0),
		maxf(float(light.get("attenuation_power", 4.0)), 0.1))
	return {
		"light": light,
		"distance": distance,
		"radius": radius,
		"radial": radial,
	}


func _actor_shadow_target_alpha(
		entry: Dictionary,
		count_scale: float) -> float:
	var light: Dictionary = entry.get("light", {})
	var distance := float(entry.get("distance", 0.0))
	var radius := maxf(float(entry.get("radius", 1.0)), 1.0)
	var radial := float(entry.get("radial", 0.0))
	var edge_fade := 1.0 - smoothstep(
		radius * 0.78,
		radius,
		distance)
	return clampf(
		(0.30 + radial * 0.46)
			* float(light.get("lamp_energy", 0.0))
			* edge_fade
			* count_scale
			* _actor_shadow_depth_scale,
		0.0,
		_actor_shadow_alpha_cap)


func _actor_shadow_daylight_for_state(
		state: Dictionary) -> float:
	var sky_color: Color = state.get("sky_color", Color.BLACK)
	var bounce_color: Color = state.get("bounce_color", Color.BLACK)
	var ambient_light := sky_color.get_luminance() \
		* maxf(float(state.get("sky_energy", 0.0)), 0.0) \
		+ bounce_color.get_luminance() \
		* maxf(float(state.get("bounce_energy", 0.0)), 0.0) \
		* ACTOR_SHADOW_BOUNCE_AMBIENT_WEIGHT
	return smoothstep(
		ACTOR_SHADOW_AMBIENT_NIGHT_THRESHOLD,
		ACTOR_SHADOW_AMBIENT_DAY_THRESHOLD,
		ambient_light)


func _actor_shadow_depth_scale_for_state(
		state: Dictionary) -> float:
	return lerpf(
		ACTOR_SHADOW_NIGHT_DEPTH_SCALE,
		ACTOR_SHADOW_DAY_DEPTH_SCALE,
		_actor_shadow_daylight_for_state(state))


func _actor_shadow_alpha_cap_for_state(
		state: Dictionary) -> float:
	return lerpf(
		ACTOR_SHADOW_NIGHT_ALPHA_CAP,
		ACTOR_SHADOW_DAY_ALPHA_CAP,
		_actor_shadow_daylight_for_state(state))


func _update_actor_shadow_geometry(
		shadow: Sprite2D,
		entry: Dictionary,
		world_foot: Vector2,
		visual_size: Vector2,
		texture_size: Vector2,
		delta: float,
		snap: bool) -> void:
	var light: Dictionary = entry.get("light", {})
	var light_position: Vector2 = light.get("position", world_foot)
	var raw_direction := world_foot - light_position
	var direction := raw_direction.normalized() \
		if raw_direction.length_squared() > 0.0001 else Vector2.DOWN
	var distance := float(entry.get("distance", 0.0))
	var radius := maxf(float(entry.get("radius", 1.0)), 1.0)
	var lamp_height := maxf(float(light.get("height", 44.0)), 24.0)
	var actor_height := maxf(visual_size.y, 24.0)
	var shadow_length := clampf(
		actor_height * (
			0.42
				+ clampf(distance / lamp_height, 0.0, 1.8) * 0.34),
		actor_height * 0.36,
		actor_height * 1.18)
	var shadow_width := clampf(
		maxf(visual_size.x * 0.52, 9.0)
			* (1.0 + smoothstep(0.0, radius, distance) * 0.18),
		8.0,
		maxf(visual_size.x, 12.0))
	var target_rotation := atan2(direction.x, -direction.y)
	var target_scale := Vector2(
		shadow_width / maxf(texture_size.x, 1.0),
		shadow_length / maxf(texture_size.y, 1.0))
	if snap:
		shadow.rotation = target_rotation
		shadow.scale = target_scale
		return
	var weight := clampf(1.0 - exp(-20.0 * delta), 0.0, 1.0)
	shadow.rotation = lerp_angle(
		shadow.rotation,
		target_rotation,
		weight)
	shadow.scale = shadow.scale.lerp(target_scale, weight)


func _remove_actor_2d_lamp_shadows(actor_value: Variant) -> void:
	for shadow_value in analytic_actor_lamp_shadows.get(actor_value, []):
		if not is_instance_valid(shadow_value):
			continue
		var shadow := shadow_value as Sprite2D
		if shadow != null:
			shadow.queue_free()
	analytic_actor_lamp_shadows.erase(actor_value)


func _sync_actor_proxies() -> String:
	var sun_seen: Dictionary = {}
	var actor_entries: Array[Dictionary] = []
	var signature_parts: Array[String] = []
	for actor_key in actor_world_light_actor_entries.keys():
		if actor_key == null or not is_instance_valid(actor_key):
			var stale_entry: Dictionary = \
				actor_world_light_actor_entries[actor_key]
			var stale_material := stale_entry.get(
				"material") as ShaderMaterial
			if stale_material != null:
				_clear_shader_parameter_cache(stale_material)
			actor_world_light_actor_entries.erase(actor_key)
	var viewport_rect := _lamp_viewport_world_rect()
	if camera != null:
		viewport_rect = viewport_rect.grow(World.CELL)
	for actor in get_tree().get_nodes_in_group("customers"):
		if actor == null or not is_instance_valid(actor):
			continue
		var node := actor as Node2D
		if node == null or not node.is_visible_in_tree():
			continue
		var sprite := node.get_node_or_null("Sprite") as Sprite2D
		if sprite == null:
			continue
		if node.get("_inside_building") != null:
			if _is_actor_world_light_material(sprite.material):
				sprite.material = null
			continue
		var foot := sprite.to_global(Vector2(0.0, sprite.get_rect().end.y))
		if not viewport_rect.has_point(foot):
			continue
		if sprite.material == null \
				or _is_actor_world_light_material(sprite.material):
			var target_material := _ensure_actor_world_light_material(
				node, sprite)
			if sprite.material != target_material:
				sprite.material = target_material
		actor_entries.append({
			"actor": node,
			"sprite": sprite,
			"foot": foot,
			"camera_distance": (
				camera.global_position.distance_to(foot)
				if camera != null else 0.0),
		})

	var sun_budget := _actor_sun_proxy_budget()
	if actor_entries.size() > sun_budget:
		actor_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return float(a["camera_distance"]) < float(b["camera_distance"]))
	for index in range(actor_entries.size()):
		if index >= sun_budget:
			break
		var entry: Dictionary = actor_entries[index]
		var node := entry["actor"] as Node2D
		var foot: Vector2 = entry["foot"]
		rig.add_actor_proxy(node, foot, 7.5, 52.0)
		rig.set_actor_foot(node, foot)
		sun_seen[node] = true
		signature_parts.append("%s:%s:%s" % [
			str(node.get_instance_id()),
			snappedf(foot.x, 1.0),
			snappedf(foot.y, 1.0),
		])
	for actor_id in rig.actor_proxies.keys():
		if not sun_seen.has(actor_id):
			rig.remove_actor_proxy(actor_id)
	signature_parts.sort()
	return ",".join(signature_parts)


func _actor_sun_proxy_budget() -> int:
	if camera == null:
		return ACTOR_SUN_PROXY_MIN_BUDGET
	var zoom := maxf(camera.zoom.y, 0.001)
	return clampi(
		roundi(float(ACTOR_SUN_PROXY_NOMINAL_BUDGET) / zoom),
		ACTOR_SUN_PROXY_MIN_BUDGET,
		ACTOR_SUN_PROXY_MAX_BUDGET)


func _nearest_spatial_lamp(world_position: Vector2) -> Dictionary:
	if _lamp_spatial_candidates.is_empty():
		return {}
	var cell := Vector2i(
		floori(world_position.x / LAMP_SPATIAL_CELL_PX),
		floori(world_position.y / LAMP_SPATIAL_CELL_PX))
	var best: Dictionary = {}
	var best_score := 0.0
	for y in range(cell.y - 1, cell.y + 2):
		for x in range(cell.x - 1, cell.x + 2):
			var lights: Array = _lamp_spatial_candidates.get(
				Vector2i(x, y),
				[])
			for light_value in lights:
				var light := light_value as Dictionary
				var delta: Vector2 = world_position - light["position"]
				delta.y *= float(light.get("ground_ellipse_aspect", 1.0))
				var distance := delta.length()
				var radius := minf(
					float(light.get("attenuation_range", 128.0)),
					LAMP_SPATIAL_QUERY_RADIUS_PX)
				if distance >= radius:
					continue
				var radial := 1.0 - distance / maxf(radius, 1.0)
				var score := float(light.get("lamp_energy", 0.0)) \
					* radial * radial
				if score > best_score:
					best_score = score
					best = light
	return best


func _add_building_proxies(building: Building) -> void:
	if rig == null or building == null or not is_instance_valid(building):
		return
	var layers: Dictionary = building.data.get("sprite_layers", {})
	var proxy_path := str(layers.get("shadow_proxy", ""))
	if proxy_path == "" or not ResourceLoader.exists(proxy_path):
		return
	var center: Vector2 = building.global_position \
		+ building.layer_visual_center_local()
	var proxy_scale := building.sprite_layer_scale()
	var is_street_lamp := \
		str(building.data.get("lighting_kind", "")) == "street_lamp"
	var height_scale := 1.0
	var lamp_layer := 1
	if is_street_lamp:
		var lamp_config: Dictionary = building.data.get(
			"street_lamp_lighting", {})
		height_scale = float(lamp_config.get(
			"shadow_proxy_height_scale",
			1.0))
		lamp_layer = _ensure_street_lamp_layer(building)
	rig.add_building_proxy(
		proxy_path,
		center,
		height_scale,
		true,
		not is_street_lamp,
		1,
		lamp_layer,
		building,
		proxy_scale)
	if is_street_lamp:
		rig.add_street_lamp_pole_proxy(center, lamp_layer, building)


func _remove_building_proxies(building: Building) -> void:
	if rig != null:
		rig.remove_owner_proxies(building)
	street_lamp_occlusion_layers.erase(building)


func _ensure_street_lamp_layer(building: Building) -> int:
	var existing := int(street_lamp_occlusion_layers.get(building, 0))
	if existing != 0:
		return existing
	for index in range(LAMP_PROXY_LAYER_START, 20):
		var layer := 1 << index
		var used := false
		for assigned in street_lamp_occlusion_layers.values():
			if (int(assigned) & layer) != 0:
				used = true
				break
		if not used:
			street_lamp_occlusion_layers[building] = layer
			return layer
	return 1


func _rebuild_proxies() -> void:
	if rig == null or world == null:
		return
	rig.clear_proxies()
	street_lamp_occlusion_layers.clear()
	var next_lamp_layer_index := LAMP_PROXY_LAYER_START
	for building in world.buildings:
		if building == null or not is_instance_valid(building):
			continue
		if str(building.data.get("lighting_kind", "")) != "street_lamp":
			continue
		var layers: Dictionary = building.data.get("sprite_layers", {})
		var proxy_path := str(layers.get("shadow_proxy", ""))
		if proxy_path == "" or not ResourceLoader.exists(proxy_path):
			continue
		if next_lamp_layer_index >= 20:
			break
		street_lamp_occlusion_layers[building] = \
			1 << next_lamp_layer_index
		next_lamp_layer_index += 1
	for node in get_tree().get_nodes_in_group("lighting_pines"):
		var pine := node as Node2D
		if pine != null and is_instance_valid(pine):
			rig.add_pine_proxy(pine.global_position, 126.0)
	for building in world.buildings:
		if building == null or not is_instance_valid(building):
			continue
		var layers: Dictionary = building.data.get("sprite_layers", {})
		var proxy_path := str(layers.get("shadow_proxy", ""))
		if proxy_path == "" or not ResourceLoader.exists(proxy_path):
			continue
		var center: Vector2 = building.global_position \
			+ building.layer_visual_center_local()
		var proxy_scale: float = float(building.sprite_layer_scale())
		var is_street_lamp := \
			str(building.data.get("lighting_kind", "")) == "street_lamp"
		var height_scale := 1.0
		if is_street_lamp:
			var lamp_config: Dictionary = building.data.get(
				"street_lamp_lighting", {})
			height_scale = float(lamp_config.get(
				"shadow_proxy_height_scale",
				1.0))
		rig.add_building_proxy(
			proxy_path,
			center,
			height_scale,
			true,
			not is_street_lamp,
			1,
			int(street_lamp_occlusion_layers.get(building, 1)),
			building,
			proxy_scale)
		if is_street_lamp:
			rig.add_street_lamp_pole_proxy(
				center,
				int(street_lamp_occlusion_layers.get(building, 1)),
				building)
	if world.player_avatar != null:
		var foot := _player_foot_position()
		foot = Vector2(roundf(foot.x), roundf(foot.y))
		if not rig.add_player_proxy(
				PLAYER_SHADOW_PROXY_PATH,
				foot,
				PLAYER_SHADOW_HEIGHT_PX):
			rig.add_capsule_proxy(foot, 9.0, 62.0)
		last_player_foot = foot
	last_shadow_key = ""


func _player_foot_position() -> Vector2:
	var player = world.get("player_avatar") if world != null else null
	if player == null or not is_instance_valid(player):
		return Vector2.ZERO
	var sprite := player.get_node_or_null("Sprite") as Sprite2D
	if sprite != null:
		return sprite.to_global(Vector2(0.0, sprite.get_rect().end.y))
	return player.global_position + Vector2(0.0, 18.0)


func _player_surface_world_rect(sprite: Sprite2D) -> Vector4:
	if sprite == null:
		return Vector4(0.0, 0.0, 0.0, 0.0)
	var local_rect := sprite.get_rect()
	var corners := [
		sprite.to_global(local_rect.position),
		sprite.to_global(Vector2(local_rect.end.x, local_rect.position.y)),
		sprite.to_global(Vector2(local_rect.position.x, local_rect.end.y)),
		sprite.to_global(local_rect.end),
	]
	var minimum: Vector2 = corners[0]
	var maximum: Vector2 = corners[0]
	for corner in corners:
		var point: Vector2 = corner
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	minimum -= Vector2(4.0, 4.0)
	maximum += Vector2(4.0, 4.0)
	return Vector4(minimum.x, minimum.y, maximum.x, maximum.y)


func _on_building_placed(building: Building) -> void:
	if building_batch_active:
		return
	zone_shadow_history.clear()
	global_shadow_history.clear()
	_setup_building(building)
	_configure_rain_reflection_building(building)
	_add_building_proxies(building)
	if str(building.data.get("lighting_kind", "")) == "street_lamp":
		if not _street_lamps.has(building):
			_street_lamps.append(building)
	_invalidate_lamp_shadow_caches_near(
		building.global_position + Vector2(building.footprint) * 16.0)


func _on_building_removed(building: Building) -> void:
	if building_batch_active:
		return
	zone_shadow_history.clear()
	global_shadow_history.clear()
	var removed_center := building.global_position \
		+ Vector2(building.footprint) * 16.0
	_street_lamps.erase(building)
	_remove_building_proxies(building)
	_remove_lamp_cached_resources(building)
	_detach_building_lighting(building)
	_invalidate_lamp_shadow_caches_near(removed_center)


func _on_buildings_batch_started() -> void:
	building_batch_active = true
	zone_shadow_history.clear()
	global_shadow_history.clear()
	_clear_all_building_lighting()


func _on_buildings_batch_finished() -> void:
	building_batch_active = false
	zone_shadow_history.clear()
	global_shadow_history.clear()
	for building in world.buildings:
		if building == null or not is_instance_valid(building):
			continue
		_setup_building(building)
		_configure_rain_reflection_building(building)
	_refresh_street_lamps()
	_rebuild_proxies()
	lamp_shadow_cache.clear()
	_lamp_cache_queue.clear()
	_schedule_world_lamp_lightmap_rebuild()
	last_shadow_key = ""


func _refresh_street_lamps() -> void:
	_street_lamps.clear()
	if world == null:
		return
	for building_value in world.buildings:
		var building := building_value as Building
		if building == null or not is_instance_valid(building):
			continue
		if str(building.data.get("lighting_kind", "")) == "street_lamp":
			_street_lamps.append(building)


func _clear_all_building_lighting() -> void:
	for building_key in building_materials.keys().duplicate():
		_detach_building_lighting(building_key)
	for material in surface_materials.duplicate():
		if surface_meta.has(material):
			surface_materials.erase(material)
	building_materials.clear()
	interior_materials.clear()
	portal_entries.clear()
	lamp_glows.clear()
	for overlay_value in lamp_ground_overlays.values():
		var overlay := overlay_value as Sprite2D
		if overlay != null and is_instance_valid(overlay):
			overlay.queue_free()
	lamp_ground_overlays.clear()
	lamp_shadow_cache.clear()
	world_lamp_lightmap_sprites.clear()
	_schedule_world_lamp_lightmap_rebuild()
	_lamp_cache_queue.clear()
	_lamp_realtime_alpha.clear()
	_lamp_selected_realtime.clear()
	_shader_parameter_cache.clear()
	_local_light_array_cache.clear()
	street_lamp_occlusion_layers.clear()
	surface_meta.clear()
	if rig != null:
		rig.clear_proxies()


func _detach_building_lighting(building: Variant) -> void:
	var materials: Array = building_materials.get(building, [])
	for material in materials:
		if material is ShaderMaterial:
			_clear_shader_parameter_cache(material)
			_local_light_array_cache.erase(material)
		surface_materials.erase(material)
		ground_materials.erase(material)
		surface_meta.erase(material)
	building_materials.erase(building)
	interior_materials.erase(building)
	portal_entries.erase(building)
	lamp_glows.erase(building)
	_remove_lamp_cached_resources(building as Building)
	for source in rain_reflection_entries.keys():
		var entry: Dictionary = rain_reflection_entries[source]
		if entry.get("pivot_owner") != building:
			continue
		var clone := entry.get("clone") as Sprite2D
		if clone != null and is_instance_valid(clone):
			clone.queue_free()
		rain_reflection_entries.erase(source)


func _make_neutral_textures() -> void:
	neutral_normal = _make_solid_texture(Color(0.5, 0.5, 1.0, 1.0))
	neutral_specular = _make_solid_texture(Color(0.15, 0.15, 0.15, 1.0))
	neutral_occlusion = _make_solid_texture(Color.WHITE)
	flat_black = _make_solid_texture(Color.BLACK)
	radial_texture = _make_radial_texture(128)
	window_texture = _make_window_texture(WINDOW_TEXTURE_SIZE)
	actor_shadow_texture = _make_actor_shadow_texture(
		ACTOR_SHADOW_TEXTURE_SIZE)


func _make_solid_texture(color: Color) -> ImageTexture:
	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.set_pixel(0, 0, color)
	return ImageTexture.create_from_image(image)


func _make_radial_texture(size: int) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var center := (float(size) - 1.0) * 0.5
	for y in range(size):
		for x in range(size):
			var distance := Vector2(
				float(x) - center,
				float(y) - center).length() / center
			var alpha := pow(clampf(1.0 - distance, 0.0, 1.0), 2.4)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)


func _make_actor_shadow_texture(size: int) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	# Full ellipse. With the bottom-center anchor its near tip touches the foot
	# while the rest of the shape extends away from the lamp.
	var center := (float(size) - 1.0) * 0.5
	var radius := maxf(float(size) * 0.5, 1.0)
	for y in range(size):
		for x in range(size):
			var normalized := Vector2(
				(float(x) - center) / radius,
				(float(y) - center) / radius)
			var distance := normalized.length()
			var alpha := 1.0 - smoothstep(0.78, 1.0, distance)
			if alpha <= 0.001:
				continue
			image.set_pixel(x, y, Color(0.0, 0.0, 0.0, alpha))
	return ImageTexture.create_from_image(image)


func _make_window_texture(size: int) -> ImageTexture:
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var edge_softness := 0.16
	for y in range(size):
		for x in range(size):
			var normalized := Vector2(
				(float(x) + 0.5) / float(size),
				(float(y) + 0.5) / float(size))
			var edge_distance := minf(
				minf(normalized.x, 1.0 - normalized.x),
				minf(normalized.y, 1.0 - normalized.y))
			var alpha := smoothstep(0.0, edge_softness, edge_distance)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return ImageTexture.create_from_image(image)


func _sun_to_screen_direction(at_hour: float) -> Vector3:
	if use_sun_screen_override:
		return sun_screen_override
	if season_light_profile != null:
		var profile: Dictionary = season_light_profile.current_profile()
		if not profile.is_empty():
			return season_light_profile.sun_screen_direction(
				at_hour,
				profile)
	var sun_config: Dictionary = config.get("sun", {})
	var sunrise := float(sun_config.get("sunrise_hour", 6.0 + 25.0 / 60.0))
	var sunset := float(sun_config.get("sunset_hour", 19.0 + 25.0 / 60.0))
	var t := clampf(
		(at_hour - sunrise) / maxf(sunset - sunrise, 0.001),
		0.0,
		1.0)
	var x := lerpf(
		float(sun_config.get("morning_azimuth", -1.0)),
		float(sun_config.get("evening_azimuth", 1.0)),
		t)
	var elevation_curve := sin(t * PI)
	var elevation := lerpf(
		float(sun_config.get("min_elevation", 0.12)),
		float(sun_config.get("max_elevation", 1.15)),
		elevation_curve)
	var north_south := sin((t - 0.5) * PI) * float(
		sun_config.get("north_south_arc", 0.32))
	return Vector3(x, north_south, elevation).normalized()


func _sample_light_state(at_hour: float) -> Dictionary:
	if season_light_profile != null:
		var profile: Dictionary = season_light_profile.current_profile()
		if not profile.is_empty():
			var seasonal_state: Dictionary = season_light_profile.sample_light_state(
				at_hour,
				profile)
			if not seasonal_state.is_empty():
				return seasonal_state
	var keyframes: Array = config.get("keyframes", [])
	if keyframes.is_empty():
		return {
			"sky_color": Color("#A9E6D7"),
			"sky_energy": 0.64,
			"sun_color": Color("#FFF1C4"),
			"sun_energy": 0.76,
			"exposure": 0.80,
		}
	var before: Dictionary = keyframes[0]
	var after: Dictionary = keyframes[keyframes.size() - 1]
	for index in range(keyframes.size() - 1):
		var a: Dictionary = keyframes[index]
		var b: Dictionary = keyframes[index + 1]
		if at_hour >= float(a["hour"]) and at_hour <= float(b["hour"]):
			before = a
			after = b
			break
	var span := maxf(float(after["hour"]) - float(before["hour"]), 0.001)
	var t := smoothstep(
		0.0,
		1.0,
		clampf((at_hour - float(before["hour"])) / span, 0.0, 1.0))
	var sun_config: Dictionary = config.get("sun", {})
	var sunrise := float(sun_config.get("sunrise_hour", 6.0 + 25.0 / 60.0))
	var sunset := float(sun_config.get("sunset_hour", 19.0 + 25.0 / 60.0))
	var daylight_epsilon := 0.00001
	var is_daylight := at_hour >= sunrise - daylight_epsilon \
		and at_hour <= sunset + daylight_epsilon
	var sampled_sun_energy := lerpf(
		float(before["sun_energy"]),
		float(after["sun_energy"]),
		t)
	# 太阳只在日出到日落之间发光。关键帧提供端点上的低能量红光，
	# 这样日出刚出现、日落即将消失时仍能看见最红的颜色。
	if not is_daylight:
		sampled_sun_energy = 0.0
	var sampled_exposure := lerpf(
		float(config.get("exposure_night", 1.0)),
		float(config.get("exposure_day", 0.78)),
		smoothstep(0.02, 0.82, sampled_sun_energy))
	var sun_color := Color.from_string(
		str(before["sun_color"]), Color.WHITE).lerp(
			Color.from_string(str(after["sun_color"]), Color.WHITE), t)
	if is_daylight:
		var arc := clampf(
			(at_hour - sunrise) / maxf(sunset - sunrise, 0.001),
			0.0,
			1.0)
		var height := sin(arc * PI)
		var horizon_weight := pow(
			clampf(1.0 - height, 0.0, 1.0),
			float(sun_config.get("warm_curve_power", 1.35)))
		var horizon_color := Color.from_string(
			str(sun_config.get("morning_horizon_color", "#ff3b24")),
			Color("#ff3b24")).lerp(
				Color.from_string(
					str(sun_config.get("evening_horizon_color", "#ff261b")),
					Color("#ff261b")),
				arc)
		var noon_color := Color.from_string(
			str(sun_config.get("noon_color", "#fff8ef")),
			Color("#fff8ef"))
		sun_color = noon_color.lerp(horizon_color, horizon_weight)
	return {
		"sky_color": Color.from_string(
			str(before["sky_color"]), Color.WHITE).lerp(
				Color.from_string(str(after["sky_color"]), Color.WHITE), t),
		"sky_energy": lerpf(
			float(before["sky_energy"]),
			float(after["sky_energy"]),
			t),
		"sun_color": sun_color,
		"sun_energy": sampled_sun_energy,
		"exposure": sampled_exposure,
	}


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[SpringWorldLighting] Missing config: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}
