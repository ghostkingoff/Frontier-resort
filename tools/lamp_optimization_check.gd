extends Node

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _ready() -> void:
	SaveManager.read_only = true
	var main := MAIN_SCENE.instantiate()
	add_child(main)
	for _index in range(12):
		await get_tree().process_frame
	var world := get_tree().get_first_node_in_group("world") as World
	var spring := main.get_node_or_null(
		"SpringWorldLighting") as SpringWorldLighting
	if world == null or spring == null:
		_fail("world or lighting missing")
		return
	var lamps: Array[Building] = []
	var area := world.build_area
	for y in range(area.position.y, area.end.y - 6, 2):
		for x in range(area.position.x, area.end.x - 6, 2):
			var origin := Vector2i(x, y)
			var clear := true
			for oy in range(0, 7, 2):
				for ox in range(0, 7, 2):
					if not world.can_place(
							origin + Vector2i(ox, oy),
							Vector2i.ONE):
						clear = false
						break
				if not clear:
					break
			if not clear:
				continue
			for oy in range(0, 7, 2):
				for ox in range(0, 7, 2):
					var lamp := world.place_building(
						"street_lamp",
						origin + Vector2i(ox, oy)) as Building
					if lamp != null:
						lamps.append(lamp)
			break
		if lamps.size() >= 12:
			break
	if lamps.size() < 10:
		_fail("not enough street lamps placed for zoom budget test")
		return
	var center := Vector2.ZERO
	for lamp in lamps:
		center += lamp.global_position
	center /= float(lamps.size())
	var camera := main.get_node("Camera") as Camera2D
	camera.set_process(false)
	camera.position = center
	camera.force_update_scroll()

	camera.zoom = Vector2(2.8, 2.8)
	camera.force_update_scroll()
	var close_state: Dictionary = spring._update_lamp_state(23.0, 0.0)
	var close_limit := int(close_state.get("shadow_limit", 0))
	var close_shadows := int(close_state.get("shadow_count", 0))

	camera.zoom = Vector2(0.7, 0.7)
	camera.force_update_scroll()
	var wide_state: Dictionary = spring._update_lamp_state(23.0, 0.0)
	var wide_limit := int(wide_state.get("shadow_limit", 0))
	var wide_shadows := int(wide_state.get("shadow_count", 0))
	var static_energy_ok := float(close_state.get(
		"static_lamp_energy", 0.0)) > 0.99 \
		and float(wide_state.get("static_lamp_energy", 0.0)) > 0.99
	if close_limit != 3 or wide_limit != 10 \
			or close_shadows != 3 or wide_shadows != 10 \
			or not static_energy_ok:
		_fail("static lightmap/realtime budget is wrong: close %d/%d wide %d/%d" % [
			close_shadows,
			close_limit,
			wide_shadows,
			wide_limit,
		])
		return

	spring._process_lamp_shadow_cache_queue()
	spring._update_world_lamp_lightmap()
	var lightmap_count := spring.world_lamp_lightmap_sprites.size()
	var lightmap_size := spring.world_lamp_lightmap_viewport.size
	var expected_size := Vector2i(
		roundi(world.world_size().x * SpringWorldLighting.WORLD_LAMP_LIGHTMAP_SCALE),
		roundi(world.world_size().y * SpringWorldLighting.WORLD_LAMP_LIGHTMAP_SCALE))
	if lightmap_count != lamps.size() or lightmap_size != expected_size:
		_fail("world lightmap is incomplete: sprites=%d lamps=%d size=%s expected=%s" % [
			lightmap_count,
			lamps.size(),
			str(lightmap_size),
			str(expected_size),
		])
		return
	var first_lightmap_sprite: Sprite2D = null
	for sprite_value in spring.world_lamp_lightmap_sprites.values():
		first_lightmap_sprite = sprite_value as Sprite2D
		if first_lightmap_sprite != null:
			break
	var horizontal_light_shape := first_lightmap_sprite != null \
		and first_lightmap_sprite.scale.y <= first_lightmap_sprite.scale.x
	var close_surface_state: Dictionary = spring._update_lamp_state(23.0, 0.0)
	var close_light_state: Dictionary = spring._sample_light_state(23.0)
	spring._update_surface_parameters(
		close_light_state,
		spring._sun_to_screen_direction(23.0),
		close_surface_state,
		0.0,
		23.0,
		true)
	var actor_env_material := spring.actor_world_light_material
	var actor_env_ok: bool = is_equal_approx(
			float(actor_env_material.get_shader_parameter("exposure")),
			float(spring.player_material.get_shader_parameter("exposure"))) \
		and is_equal_approx(
			float(actor_env_material.get_shader_parameter("sky_energy")),
			float(spring.player_material.get_shader_parameter("sky_energy"))) \
		and is_equal_approx(
			float(actor_env_material.get_shader_parameter("bounce_energy")),
			float(spring.player_material.get_shader_parameter(
				"bounce_energy"))) \
		and is_equal_approx(
			float(actor_env_material.get_shader_parameter("sun_energy")),
			float(spring.player_material.get_shader_parameter("sun_energy"))) \
		and actor_env_material.get_shader_parameter("sky_color") \
			== spring.player_material.get_shader_parameter("sky_color") \
		and actor_env_material.get_shader_parameter("bounce_color") \
			== spring.player_material.get_shader_parameter("bounce_color") \
		and actor_env_material.get_shader_parameter("sun_direction") \
			== spring.player_material.get_shader_parameter("sun_direction")
	var actor_night_exposure := float(
		actor_env_material.get_shader_parameter("exposure"))
	var actor_night_sky_energy := float(
		actor_env_material.get_shader_parameter("sky_energy"))
	var actor_night_bounce_energy := float(
		actor_env_material.get_shader_parameter("bounce_energy"))
	actor_env_ok = actor_env_ok \
		and actor_night_exposure > 0.05 \
		and actor_night_exposure < 0.20 \
		and actor_night_sky_energy <= 0.01 \
		and actor_night_bounce_energy <= 0.01
	var lamp_surface := lamps[0].wall_texture.material as ShaderMaterial
	var surface_lights_ok := lamp_surface != null \
		and int(lamp_surface.get_shader_parameter(
			"local_light_count")) > 0 \
		and int(lamp_surface.get_shader_parameter(
			"shadowed_light_count")) > 0 \
		and not bool(lamp_surface.get_shader_parameter(
			"surface_use_world_lamp_lightmap"))
	var player_gate_ok := spring.player_material != null \
		and bool(spring.player_material.get_shader_parameter(
			"apply_character_facing_gate"))

	camera.zoom = Vector2(2.8, 2.8)
	camera.force_update_scroll()
	var probe_actor := Node2D.new()
	probe_actor.name = "LampShadowProbeActor"
	probe_actor.add_to_group("customers")
	var probe_sprite := Sprite2D.new()
	probe_sprite.name = "Sprite"
	probe_sprite.texture = spring.radial_texture
	probe_actor.add_child(probe_sprite)
	world.add_child(probe_actor)
	probe_actor.global_position = center + Vector2(34.0, 26.0)
	var probe_foot := probe_sprite.to_global(Vector2(
		0.0,
		probe_sprite.get_rect().end.y))
	spring._update_lamp_state(23.0, 0.0)
	spring._sync_actor_proxies()
	spring._sync_actor_2d_lamp_shadows()
	var probe_material := probe_sprite.material as ShaderMaterial
	var probe_material_entry: Dictionary = \
		spring.actor_world_light_actor_entries.get(probe_actor, {})
	var actor_light_ok: bool = probe_material != null \
		and probe_material != spring.actor_world_light_material \
		and probe_material.shader == spring.actor_world_light_material.shader \
		and probe_material_entry.get("template") \
			== spring.actor_world_light_material \
		and probe_material.get_shader_parameter("sun_shadow_texture") \
			== spring.rig.get_sun_texture() \
		and probe_material.get_shader_parameter(
			"detail_sun_shadow_texture") \
			== spring.rig.get_detail_sun_texture() \
		and probe_material.get_shader_parameter(
			"cloud_shadow_noise_texture") != null \
		and probe_material.get_shader_parameter(
			"self_shadow_world_rect") \
			== spring._player_surface_world_rect(probe_sprite) \
		and bool(probe_material.get_shader_parameter(
			"ignore_self_projected_shadow"))
	var actor_normal_ok: bool = \
		spring.actor_world_light_normal_materials.size() == 4 \
		and spring.actor_world_light_materials.size() == 5 \
		and not bool(spring.actor_world_light_material.get_shader_parameter(
			"use_normal_map")) \
		and is_zero_approx(float(
			spring.actor_world_light_material.get_shader_parameter(
				"specular_strength")))
	var normal_probe_specs: Array[Dictionary] = [
		{
			"walk": "res://art/characters/customers/guestman1/walk.png",
			"walk_n": "res://art/characters/customers/guestman1/walk_n.png",
			"walk_o": "res://art/characters/customers/guestman1/walk_o.png",
			"walk_s": "res://art/characters/customers/guestman1/walk_s.png",
			"idle": "res://art/characters/customers/guestman1/idle.png",
			"idle_n": "res://art/characters/customers/guestman1/idle_n.png",
			"idle_o": "res://art/characters/customers/guestman1/idle_o.png",
			"idle_s": "res://art/characters/customers/guestman1/idle_s.png",
			"idle_rows": 1,
			"offset": Vector2(-20.0, 0.0),
		},
		{
			"walk": "res://art/characters/player/star2a/walk.png",
			"walk_n": "res://art/characters/player/star2a/walk_n.png",
			"walk_o": "res://art/characters/player/star2a/walk_o.png",
			"walk_s": "res://art/characters/player/star2a/walk_s.png",
			"idle": "res://art/characters/player/star2a/idle.png",
			"idle_n": "res://art/characters/player/star2a/idle_n.png",
			"idle_o": "res://art/characters/player/star2a/idle_o.png",
			"idle_s": "res://art/characters/player/star2a/idle_s.png",
			"idle_rows": 2,
			"offset": Vector2(20.0, 0.0),
		},
	]
	for spec in normal_probe_specs:
		var normal_actor := Node2D.new()
		normal_actor.name = "ActorNormalProbe"
		normal_actor.add_to_group("customers")
		var normal_sprite := Sprite2D.new()
		normal_sprite.name = "Sprite"
		normal_sprite.texture = load(str(spec["walk"])) as Texture2D
		normal_sprite.hframes = 4
		normal_sprite.vframes = 4
		normal_actor.add_child(normal_sprite)
		world.add_child(normal_actor)
		normal_actor.global_position = center + (spec["offset"] as Vector2)
		spring._sync_actor_proxies()
		var walk_material := normal_sprite.material as ShaderMaterial
		var normal_actor_entry: Dictionary = \
			spring.actor_world_light_actor_entries.get(normal_actor, {})
		var expected_walk_material := \
			spring.actor_world_light_normal_materials.get(
				spec["walk"]) as ShaderMaterial
		var walk_normal := walk_material.get_shader_parameter(
			"normal_texture") as Texture2D
		var walk_occlusion := walk_material.get_shader_parameter(
			"occlusion_texture") as Texture2D
		var walk_specular := walk_material.get_shader_parameter(
			"specular_texture") as Texture2D
		actor_normal_ok = actor_normal_ok \
			and walk_material != null \
			and walk_material != expected_walk_material \
			and normal_actor_entry.get("template") == expected_walk_material \
			and walk_material != spring.actor_world_light_material \
			and bool(walk_material.get_shader_parameter("use_normal_map")) \
			and walk_normal != null \
			and walk_normal.resource_path == str(spec["walk_n"]) \
			and walk_occlusion != null \
			and walk_occlusion.resource_path == str(spec["walk_o"]) \
			and walk_specular != null \
			and walk_specular.resource_path == str(spec["walk_s"]) \
			and is_equal_approx(
				float(walk_material.get_shader_parameter(
					"specular_strength")),
				0.42) \
			and walk_material.get_shader_parameter("sun_shadow_texture") \
				== spring.rig.get_sun_texture() \
			and walk_material.get_shader_parameter(
				"self_shadow_world_rect") \
				== spring._player_surface_world_rect(normal_sprite)
		normal_sprite.texture = load(str(spec["idle"])) as Texture2D
		normal_sprite.vframes = int(spec["idle_rows"])
		spring._sync_actor_proxies()
		var idle_material := normal_sprite.material as ShaderMaterial
		var expected_idle_material := \
			spring.actor_world_light_normal_materials.get(
				spec["idle"]) as ShaderMaterial
		var idle_normal := idle_material.get_shader_parameter(
			"normal_texture") as Texture2D
		var idle_occlusion := idle_material.get_shader_parameter(
			"occlusion_texture") as Texture2D
		var idle_specular := idle_material.get_shader_parameter(
			"specular_texture") as Texture2D
		actor_normal_ok = actor_normal_ok \
			and idle_material == walk_material \
			and normal_actor_entry.get("template") \
				== expected_idle_material \
			and idle_normal != null \
			and idle_normal.resource_path == str(spec["idle_n"]) \
			and idle_occlusion != null \
			and idle_occlusion.resource_path == str(spec["idle_o"]) \
			and idle_specular != null \
			and idle_specular.resource_path == str(spec["idle_s"])
		normal_actor.remove_from_group("customers")
		world.remove_child(normal_actor)
		normal_actor.free()
	var actor_shadow_ok := false
	var shadow_center := Vector2i(
		spring.actor_shadow_texture.get_width() / 2,
		spring.actor_shadow_texture.get_height() / 2)
	var shadow_image := spring.actor_shadow_texture.get_image()
	var shadow_pixel := shadow_image.get_pixelv(shadow_center)
	var shadow_tip_pixel := shadow_image.get_pixel(
		shadow_center.x,
		spring.actor_shadow_texture.get_height() - 1)
	var shadow_texture_black := shadow_pixel.r < 0.01 \
		and shadow_pixel.g < 0.01 \
		and shadow_pixel.b < 0.01 \
		and shadow_pixel.a > 0.5 \
		and shadow_tip_pixel.a < 0.2
	var expected_local_foot := probe_sprite.position + Vector2(
		0.0,
		probe_sprite.get_rect().end.y)
	for shadow_value in spring.analytic_actor_lamp_shadows.get(
			probe_actor, []):
		var shadow := shadow_value as Sprite2D
		if shadow != null and shadow.visible \
				and shadow.texture == spring.actor_shadow_texture:
			var expected_offset := Vector2(
				-spring.actor_shadow_texture.get_width() * 0.5,
				-spring.actor_shadow_texture.get_height())
			actor_shadow_ok = shadow_texture_black \
				and not shadow.centered \
				and shadow.offset.is_equal_approx(expected_offset) \
				and shadow.position.is_equal_approx(expected_local_foot) \
				and shadow.to_global(Vector2.ZERO).is_equal_approx(probe_foot)
			break
	var crossfade_ok := false
	var probe_shadows: Array = spring.analytic_actor_lamp_shadows.get(
		probe_actor,
		[])
	if not probe_shadows.is_empty():
		var fade_shadow := probe_shadows[0] as Sprite2D
		var old_light_entry: Dictionary = fade_shadow.get_meta(
			"lamp_light_entry",
			{})
		var old_light_id := spring._actor_shadow_light_id(
			old_light_entry.get("light", {}))
		var fake_old_id := 987654321
		fade_shadow.set_meta("lamp_light_id", fake_old_id)
		fade_shadow.set_meta("lamp_light_entry", old_light_entry)
		fade_shadow.set_meta("pending_light_id", 0)
		fade_shadow.set_meta("pending_light_entry", {})
		fade_shadow.modulate = Color(1.0, 1.0, 1.0, 0.6)
		fade_shadow.visible = true
		spring._sync_actor_2d_lamp_shadows(1.0 / 60.0)
		var fade_started := int(fade_shadow.get_meta(
			"lamp_light_id",
			0)) == fake_old_id \
			and fade_shadow.modulate.a < 0.6 \
			and fade_shadow.modulate.a > 0.0
		var overlap_started := false
		for candidate_value in probe_shadows:
			var candidate := candidate_value as Sprite2D
			if candidate == null or candidate == fade_shadow:
				continue
			if int(candidate.get_meta("lamp_light_id", 0)) == old_light_id \
					and candidate.visible \
					and candidate.modulate.a > 0.0 \
					and candidate.modulate.a < 0.15:
				overlap_started = true
				break
		for _frame in range(60):
			spring._sync_actor_2d_lamp_shadows(1.0 / 60.0)
		var fade_finished := int(fade_shadow.get_meta(
			"lamp_light_id",
			0)) != fake_old_id \
			and fade_shadow.modulate.a <= 0.01 \
			and not fade_shadow.visible
		crossfade_ok = fade_started and overlap_started and fade_finished
	var shadow_zoom_range_ok := false
	var fade_duration_ok := is_equal_approx(
		spring.ACTOR_SHADOW_FADE_IN_SECONDS,
		0.5) and is_equal_approx(
			spring.ACTOR_SHADOW_FADE_OUT_SECONDS,
			0.5)
	var max_shadow_limit := spring._actor_analytic_lamp_limit()
	probe_actor.queue_free()

	camera.zoom = Vector2(0.7, 0.7)
	camera.force_update_scroll()
	var min_shadow_limit := spring._actor_analytic_lamp_limit()
	shadow_zoom_range_ok = spring.ACTOR_SHADOW_SLOT_CAPACITY == 8 \
		and max_shadow_limit == 4 \
		and max_shadow_limit * 2 == probe_shadows.size() \
		and min_shadow_limit == 1 \
		and min_shadow_limit * 2 <= probe_shadows.size()
	var day_state: Dictionary = spring._sample_light_state(12.0)
	var night_state: Dictionary = spring._sample_light_state(23.0)
	var ambient_mid_state := {
		"sky_color": Color("#68757F"),
		"sky_energy": 0.18,
		"bounce_color": Color("#6F8177"),
		"bounce_energy": 0.10,
	}
	var day_shadow_depth := spring._actor_shadow_depth_scale_for_state(
		day_state)
	var night_shadow_depth := spring._actor_shadow_depth_scale_for_state(
		night_state)
	var mid_shadow_depth := spring._actor_shadow_depth_scale_for_state(
		ambient_mid_state)
	var day_alpha_cap := spring._actor_shadow_alpha_cap_for_state(day_state)
	var night_alpha_cap := spring._actor_shadow_alpha_cap_for_state(
		night_state)
	var day_night_depth_ok := day_shadow_depth < night_shadow_depth \
		and day_shadow_depth < mid_shadow_depth \
		and mid_shadow_depth < night_shadow_depth \
		and day_alpha_cap < night_alpha_cap \
		and is_equal_approx(day_alpha_cap, 0.30) \
		and is_equal_approx(night_alpha_cap, 1.0)
	var player = world.player_avatar
	var player_was_controlled := bool(player.get("controlled"))
	var player_was_inside := bool(player.get("inside_reception"))
	var player_original_position: Vector2 = player.global_position
	var target_lamp := lamps[lamps.size() - 1]
	var target_position := target_lamp.global_position + Vector2(16.0, 16.0)
	player.set("controlled", true)
	player.set("inside_reception", false)
	player.detach_to(target_position)
	await get_tree().process_frame
	var priority_state: Dictionary = spring._update_lamp_state(23.0, 0.0)
	var priority_lights: Array = priority_state.get("lights", [])
	var player_priority_ok := not priority_lights.is_empty() \
		and (priority_lights[0]["position"] as Vector2).distance_to(
			target_position) < 48.0
	spring._sync_actor_2d_lamp_shadows()
	var player_shadow_ok := false
	for shadow_value in spring.analytic_actor_lamp_shadows.get(player, []):
		var shadow := shadow_value as Sprite2D
		if shadow != null and shadow.visible:
			player_shadow_ok = true
			break
	player.global_position = player_original_position
	player.set("controlled", player_was_controlled)
	player.set("inside_reception", player_was_inside)

	camera.zoom = Vector2(2.8, 2.8)
	camera.force_update_scroll()
	spring._schedule_world_lamp_lightmap_rebuild()
	spring._update_world_lamp_lightmap()
	var dirty_before_camera_move := spring._world_lamp_lightmap_dirty
	camera.position = world.cell_center(Vector2i(90, 58))
	camera.force_update_scroll()
	spring._update_lamp_state(23.0, 0.0)
	var dirty_after_camera_move := spring._world_lamp_lightmap_dirty

	var probe_lamp := lamps[0]
	spring._invalidate_lamp_shadow_caches_near(probe_lamp.global_position)
	var probe_entry: Dictionary = spring.lamp_shadow_cache.get(probe_lamp, {})
	var invalidated := bool(probe_entry.get("dirty", false)) \
		and spring._lamp_cache_queue.has(probe_lamp)
	spring._on_building_proxy_geometry_changed(probe_lamp)
	var geometry_invalidated := bool(
		(spring.lamp_shadow_cache.get(probe_lamp, {}) as Dictionary).get(
			"dirty",
			false))

	camera.zoom = Vector2(2.8, 2.8)
	camera.position = world.cell_center(
		Vector2i(world.grid_size.x - 2, world.grid_size.y - 2))
	camera.force_update_scroll()
	spring._process(0.0)
	var realtime_pages_disabled := spring.rig.active_lamp_page_count == 0
	var no_per_lamp_overlays := spring.lamp_ground_overlays.is_empty()
	var passed := invalidated and geometry_invalidated \
		and dirty_before_camera_move == false \
		and dirty_after_camera_move == false \
		and actor_light_ok \
		and actor_normal_ok \
		and actor_env_ok \
		and actor_shadow_ok \
		and crossfade_ok \
		and shadow_zoom_range_ok \
		and fade_duration_ok \
		and day_night_depth_ok \
		and player_priority_ok \
		and player_shadow_ok \
		and horizontal_light_shape \
		and surface_lights_ok \
		and player_gate_ok \
		and realtime_pages_disabled \
		and no_per_lamp_overlays \
		and spring.rig.lamp_bake_pass != null \
		and not spring.rig.lamp_bake_pass.is_empty()
	print("[lamp-optimization-check] close_realtime=%d wide_realtime=%d lightmap_sprites=%d/%d lightmap=%s horizontal=%s surface_lights=%s player_gate=%s camera_dirty=%s actor_light=%s actor_normal=%s actor_env=%.3f/%.3f/%.3f(%s) actor_shadow=%s crossfade=%s zoom_shadows=%s fade_0_5=%s day_depth=%.2f night_depth=%.2f day_cap=%.2f night_cap=%.2f day_night=%s player_shadow=%s player_priority=%s invalidate=%s geometry=%s pages=%d overlays=%d result=%s" % [
		close_shadows,
		wide_shadows,
		lightmap_count,
		lamps.size(),
		str(lightmap_size),
		str(horizontal_light_shape),
		str(surface_lights_ok),
		str(player_gate_ok),
		str(dirty_after_camera_move),
		str(actor_light_ok),
		str(actor_normal_ok),
		actor_night_exposure,
		actor_night_sky_energy,
		actor_night_bounce_energy,
		str(actor_env_ok),
		str(actor_shadow_ok),
		str(crossfade_ok),
		str(shadow_zoom_range_ok),
		str(fade_duration_ok),
		day_shadow_depth,
		night_shadow_depth,
		day_alpha_cap,
		night_alpha_cap,
		str(day_night_depth_ok),
		str(player_shadow_ok),
		str(player_priority_ok),
		str(invalidated),
		str(geometry_invalidated),
		spring.rig.active_lamp_page_count,
		spring.lamp_ground_overlays.size(),
		"PASS" if passed else "FAIL",
	])
	get_tree().quit(0 if passed else 1)


func _fail(reason: String) -> void:
	push_error("[lamp-optimization-check] %s" % reason)
	get_tree().quit(1)
