shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/lighting_v2/ground_projection.gdshaderinc"
#include "res://shaders/lighting_v2/snow_cover.gdshaderinc"
#include "res://shaders/lighting_v2/world_lamp_lighting.gdshaderinc"

uniform sampler2D normal_texture : filter_linear, repeat_disable;
uniform sampler2D specular_texture : filter_linear, repeat_disable;
uniform sampler2D occlusion_texture : filter_linear, repeat_disable;
uniform sampler2D normal_texture_nearest : filter_nearest, repeat_disable;
uniform sampler2D specular_texture_nearest : filter_nearest, repeat_disable;
uniform sampler2D occlusion_texture_nearest : filter_nearest, repeat_disable;
uniform bool use_nearest_surface = false;
uniform sampler2D sun_shadow_texture : filter_linear, repeat_disable;
uniform sampler2D detail_sun_shadow_texture : filter_linear, repeat_disable;
uniform sampler2D building_sun_shadow_texture : filter_linear, repeat_disable;
uniform sampler2D player_sun_shadow_texture : filter_linear, repeat_disable;
uniform sampler2D lamp_shadow_texture_0 : filter_linear, repeat_disable;
uniform sampler2D lamp_shadow_texture_1 : filter_linear, repeat_disable;
uniform sampler2D lamp_shadow_texture_2 : filter_linear, repeat_disable;
uniform sampler2D lamp_shadow_texture_3 : filter_linear, repeat_disable;
uniform sampler2D cloud_shadow_noise_texture : filter_linear, repeat_enable;
uniform float cloud_shadow_direct_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_ambient_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_coverage : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_softness : hint_range(0.001, 0.5) = 0.14;
uniform float cloud_shadow_world_scale = 900.0;
uniform float cloud_shadow_y_compression : hint_range(1.0, 2.5) = 1.414214;
uniform vec2 cloud_shadow_offset_px = vec2(0.0);
uniform float cloud_hole_size = 1.4;
uniform float cloud_hole_amount : hint_range(0.0, 1.0) = 0.55;
uniform vec4 atlas_frame_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool use_shared_atlas_uv = false;
uniform bool receive_projected_shadow = false;
uniform bool ignore_self_projected_shadow = false;
uniform vec4 self_shadow_world_rect = vec4(
	-1000000.0, -1000000.0, 1000000.0, 1000000.0);
uniform bool apply_wall_facing_gate = false;
uniform vec2 wall_facing_normal = vec2(0.0, 1.0);
uniform float wall_facing_softness : hint_range(0.001, 0.25) = 0.08;
uniform bool apply_wall_shadow_projection = false;
uniform vec4 wall_shadow_rect_uv = vec4(0.0, 0.0, 1.0, 1.0);
uniform bool apply_player_sun_shadow = false;
uniform float player_wall_shadow_height_px = 44.0;
uniform float wall_projected_shadow_ambient_strength : hint_range(0.0, 1.0) = 0.32;
uniform bool apply_character_facing_gate = false;
uniform vec2 character_facing_anchor_world = vec2(0.0);
uniform float character_shadow_transition_px : hint_range(0.1, 128.0) = 48.0;
uniform float character_sun_transition : hint_range(0.001, 0.5) = 0.08;
uniform bool clip_to_normal_alpha = true;
uniform float canvas_height_px = 256.0;
uniform float surface_foot_uv_y = 1.0;

uniform vec3 sun_direction = vec3(0.0, 0.6, 0.8);
uniform vec3 sun_screen_direction = vec3(0.0, 0.0, 1.0);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float sun_energy : hint_range(0.0, 4.0) = 1.0;
uniform vec3 sky_color : source_color = vec3(0.62, 0.72, 0.66);
uniform float sky_energy : hint_range(0.0, 2.0) = 0.58;
uniform vec3 bounce_color : source_color = vec3(0.44, 0.52, 0.48);
uniform float bounce_energy : hint_range(0.0, 1.0) = 0.1;
uniform float shadow_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float exposure : hint_range(0.1, 3.0) = 1.0;
uniform vec3 interior_light_color : source_color = vec3(1.0, 0.78, 0.52);
uniform float interior_light_energy : hint_range(0.0, 3.0) = 0.0;

uniform int local_light_count = 0;
uniform int shadowed_light_count = 0;
uniform bool surface_receive_local_lights = true;
uniform bool surface_use_world_lamp_lightmap = false;
uniform bool apply_wall_lamp_front_gate = false;
uniform float wall_foot_world_y = 0.0;
uniform float wall_lamp_foot_fade_px : hint_range(0.1, 32.0) = 8.0;
uniform float surface_building_token = 0.0;
uniform vec4 local_light_positions[32];
uniform vec4 local_light_colors[32];
uniform float local_light_falloff_powers[32];
uniform float local_light_window_flags[32];
uniform float local_light_window_owner_tokens[32];
uniform float lamp_shadow_strength : hint_range(0.0, 1.0) = 0.85;

uniform vec2 camera_zoom = vec2(1.0);
uniform vec2 viewport_size_px = vec2(1280.0, 720.0);
uniform float max_projected_offset_px = 260.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.9;
uniform float specular_strength : hint_range(0.0, 2.0) = 0.3;
uniform float occlusion_strength : hint_range(0.0, 1.0) = 0.7;
uniform int debug_mode = 0;

varying vec2 v_map_uv;
varying vec2 v_world_position;

vec2 _cloud_shadow_rotate(vec2 value, float angle) {
	float sine = sin(angle);
	float cosine = cos(angle);
	return mat2(vec2(cosine, -sine), vec2(sine, cosine)) * value;
}

void vertex() {
	v_map_uv = atlas_frame_uv.xy + UV * atlas_frame_uv.zw;
	v_world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec2 map_uv = use_shared_atlas_uv ? UV : v_map_uv;
	if (!use_shared_atlas_uv
			&& (atlas_frame_uv.z < 0.999 || atlas_frame_uv.w < 0.999)) {
		vec2 atlas_size = vec2(textureSize(normal_texture, 0));
		vec2 half_texel = 0.5 / atlas_size;
		vec2 frame_min = atlas_frame_uv.xy + half_texel;
		vec2 frame_max = atlas_frame_uv.xy + atlas_frame_uv.zw - half_texel;
		map_uv = clamp(v_map_uv, frame_min, frame_max);
	}
	vec4 normal_sample = use_nearest_surface
		? texture(normal_texture_nearest, map_uv)
		: texture(normal_texture, map_uv);
	float alpha_mask = base.a;
	if (clip_to_normal_alpha) {
		alpha_mask *= normal_sample.a;
	}
	if (alpha_mask <= 0.001) {
		discard;
	}

	vec3 encoded_normal = normal_sample.rgb * 2.0 - 1.0;
	encoded_normal.xy *= normal_strength;
	vec3 normal = normalize(vec3(
		encoded_normal.x,
		-encoded_normal.y,
		max(encoded_normal.z, 0.08)));
	vec2 snow_sample_position = mix(
		v_world_position,
		v_map_uv * snow_surface_uv_size_px,
		snow_surface_local_uv_mix);
	base.rgb = apply_snow_cover(
		base.rgb,
		snow_sample_position,
		normal,
		snow_surface_scale,
		snow_surface_top_gate_strength,
		alpha_mask);

	float ao = use_nearest_surface
		? texture(occlusion_texture_nearest, map_uv).r
		: texture(occlusion_texture, map_uv).r;
	float gloss = use_nearest_surface
		? texture(specular_texture_nearest, map_uv).r
		: texture(specular_texture, map_uv).r;
	float ambient_ao = mix(1.0, ao, occlusion_strength);

	vec3 to_sun = normalize(sun_direction);
	float sun_ndotl = max(dot(normal, to_sun), 0.0);

	vec2 shadow_uv = SCREEN_UV;
	vec2 projected_world = v_world_position;
	if (receive_projected_shadow) {
		float height_px = max(
			(surface_foot_uv_y - UV.y) * canvas_height_px,
			0.0);
		float horizontal_light = length(sun_screen_direction.xy);
		float vertical_light = max(sun_screen_direction.z, 0.12);
		float stretch = horizontal_light / vertical_light;
		float projected_distance = min(
			height_px * stretch,
			max_projected_offset_px);
		vec2 projected_direction = normalize(
			sun_screen_direction.xy + vec2(0.00001));
		projected_world += projected_direction * projected_distance;
		vec2 screen_offset = projected_direction * projected_distance
			* camera_zoom
			/ viewport_size_px;
		shadow_uv = clamp(
			SCREEN_UV + screen_offset,
			vec2(0.0),
			vec2(1.0));
	}
	float building_shadow_mask = 0.0;
	float player_sun_visibility = 1.0;
	float player_wall_shadow_darkness = 0.0;
	float player_wall_projection_fade = 1.0;
	vec2 player_wall_shadow_uv = SCREEN_UV;
	if (apply_wall_shadow_projection) {
		vec2 wall_rect_min = wall_shadow_rect_uv.xy;
		vec2 wall_rect_max = wall_shadow_rect_uv.zw;
		float wall_bottom = wall_rect_max.y;
		float wall_height = max(
			wall_rect_max.y - wall_rect_min.y,
			0.000001);
		float wall_vertical_t = clamp(
			(wall_bottom - SCREEN_UV.y) / wall_height,
			0.0,
			1.0);
		float rise_px = max(
			(wall_bottom - SCREEN_UV.y) * viewport_size_px.y,
			0.0);
		float target_height_px = max(
			player_wall_shadow_height_px * camera_zoom.y,
			1.0);
		float shadow_fraction = rise_px / target_height_px;
		player_wall_projection_fade = 1.0 - smoothstep(
			0.85,
			1.0,
			shadow_fraction);
		float horizontal_light = length(sun_screen_direction.xy);
		float vertical_light = max(sun_screen_direction.z, 0.12);
		float wall_stretch = max(
			horizontal_light / vertical_light,
			0.05);
		float source_rise_px = rise_px * wall_stretch;
		float shear_rise_px = rise_px * sqrt(wall_stretch);
		float wall_shear_slope = clamp(
			sun_screen_direction.x
				/ max(abs(sun_screen_direction.y), 0.001),
			-8.0,
			8.0);
		player_wall_shadow_uv = vec2(
			SCREEN_UV.x - shear_rise_px
				* wall_shear_slope
				/ max(viewport_size_px.x, 1.0),
			wall_bottom - source_rise_px
				/ max(viewport_size_px.y, 1.0));
		float building_shadow_luminance = dot(
			texture(
				building_sun_shadow_texture,
				SCREEN_UV).rgb,
			vec3(0.2126, 0.7152, 0.0722));
		float building_lit = smoothstep(
			0.025,
			0.68,
			building_shadow_luminance);
		float building_region_mask = 1.0 - building_lit;
		float wall_bottom_blend = smoothstep(
			0.0,
			0.12,
			wall_vertical_t);
		building_shadow_mask = mix(
			1.0,
			building_region_mask,
			wall_bottom_blend);
	}

	float sun_visibility_luminance = dot(
		texture(sun_shadow_texture, shadow_uv).rgb,
		vec3(0.2126, 0.7152, 0.0722));
	float self_shadow_mask = step(
		self_shadow_world_rect.x,
		projected_world.x)
		* step(projected_world.x, self_shadow_world_rect.z)
		* step(self_shadow_world_rect.y, projected_world.y)
		* step(projected_world.y, self_shadow_world_rect.w);
	float self_world_mask = step(
		self_shadow_world_rect.x,
		v_world_position.x)
		* step(v_world_position.x, self_shadow_world_rect.z)
		* step(self_shadow_world_rect.y, v_world_position.y)
		* step(v_world_position.y, self_shadow_world_rect.w);
	sun_visibility_luminance = mix(
		sun_visibility_luminance,
		1.0,
		self_shadow_mask * float(ignore_self_projected_shadow));
	float sun_visibility = smoothstep(
		0.015,
		0.72,
		sun_visibility_luminance);
	float detail_sun_luminance = dot(
		texture(detail_sun_shadow_texture, SCREEN_UV).rgb,
		vec3(0.2126, 0.7152, 0.0722));
	float detail_sun_visibility = smoothstep(
		0.08,
		0.72,
		detail_sun_luminance);
	sun_visibility *= detail_sun_visibility;
	if (apply_player_sun_shadow) {
		vec3 shadow_luminance_weights = vec3(
			0.2126,
			0.7152,
			0.0722);
		vec2 player_shadow_texel = 1.0 / vec2(
			textureSize(player_sun_shadow_texture, 0));
		float player_sun_luminance = dot(
				texture(
					player_sun_shadow_texture,
					player_wall_shadow_uv).rgb,
				shadow_luminance_weights) * 0.4
			+ dot(
				texture(
					player_sun_shadow_texture,
					player_wall_shadow_uv
						+ vec2(player_shadow_texel.x, 0.0)).rgb,
				shadow_luminance_weights) * 0.15
			+ dot(
				texture(
					player_sun_shadow_texture,
					player_wall_shadow_uv
						- vec2(player_shadow_texel.x, 0.0)).rgb,
				shadow_luminance_weights) * 0.15
			+ dot(
				texture(
					player_sun_shadow_texture,
					player_wall_shadow_uv
						+ vec2(0.0, player_shadow_texel.y)).rgb,
				shadow_luminance_weights) * 0.15
			+ dot(
				texture(
					player_sun_shadow_texture,
					player_wall_shadow_uv
						- vec2(0.0, player_shadow_texel.y)).rgb,
				shadow_luminance_weights) * 0.15;
		player_sun_visibility = smoothstep(
			0.10,
			0.82,
			player_sun_luminance);
		float faded_player_visibility = mix(
			1.0,
			player_sun_visibility,
			player_wall_projection_fade);
		player_wall_shadow_darkness = (
			1.0 - faded_player_visibility) * building_shadow_mask;
		sun_visibility *= mix(
			1.0,
			faded_player_visibility,
			building_shadow_mask);
	}
	sun_visibility = mix(
		1.0,
		sun_visibility,
		clamp(shadow_alpha, 0.0, 1.0));
	float wall_facing_visibility = 1.0;
	if (apply_wall_facing_gate) {
		float facing = dot(
			normalize(wall_facing_normal),
			sun_screen_direction.xy);
		wall_facing_visibility = smoothstep(
			-wall_facing_softness,
			wall_facing_softness,
			facing);
	}
	sun_visibility *= wall_facing_visibility;
	if (apply_character_facing_gate) {
		float sun_above_foot = max(-sun_screen_direction.y, 0.0);
		float character_sun_facing = 1.0 - smoothstep(
			0.0,
			character_sun_transition,
			sun_above_foot);
		sun_visibility *= character_sun_facing;
	}
	float shallow_cloud = 0.0;
	float deep_cloud = 0.0;
	float cloud_occlusion = 0.0;
	float large_cloud_mode = smoothstep(
		0.94,
		0.97,
		cloud_shadow_coverage);
	float extreme_cloud_mode = smoothstep(
		0.985,
		0.995,
		cloud_shadow_coverage);
	float extreme_opening = 0.0;
	if (cloud_shadow_direct_strength > 0.001
			|| cloud_shadow_ambient_strength > 0.001) {
		vec2 cloud_uv = project_ground_position(
			v_world_position + cloud_shadow_offset_px,
			cloud_shadow_y_compression)
			/ max(cloud_shadow_world_scale, 64.0);
		float cloud_broad = texture(
			cloud_shadow_noise_texture,
			_cloud_shadow_rotate(
				cloud_uv * 0.47,
				0.19)).r;
		float cloud_medium = texture(
			cloud_shadow_noise_texture,
			_cloud_shadow_rotate(
				cloud_uv * 0.93 + vec2(0.41, 0.12),
				-0.37)).g;
		float cloud_fine = texture(
			cloud_shadow_noise_texture,
			_cloud_shadow_rotate(
				cloud_uv * 1.57 + vec2(0.23, 0.67),
				1.11)).b;
		float cloud_shape = smoothstep(
			0.08,
			0.92,
			cloud_broad * 0.50 + cloud_medium * 0.36 + cloud_fine * 0.14);
		float shallow_threshold = 1.0 - cloud_shadow_coverage;
		float deep_threshold = 1.0
			- cloud_shadow_coverage * cloud_shadow_coverage;
		float shallow_softness = max(cloud_shadow_softness * 1.35, 0.001);
		float deep_softness = max(cloud_shadow_softness * 0.95, 0.001);
		shallow_cloud = smoothstep(
			shallow_threshold - shallow_softness,
			shallow_threshold + shallow_softness,
			cloud_shape);
		deep_cloud = smoothstep(
			deep_threshold - deep_softness,
			deep_threshold + deep_softness,
			cloud_shape);
		cloud_occlusion = shallow_cloud
			* mix(0.42, 1.0, smoothstep(0.0, 1.0, deep_cloud));
		float large_cloud_core = smoothstep(0.04, 0.16, cloud_shape);
		cloud_occlusion = max(
			cloud_occlusion,
			large_cloud_mode * large_cloud_core * 0.94);
		vec2 hole_uv = cloud_uv
			* (1.4 / max(cloud_hole_size, 0.25))
			+ vec2(0.61, 0.27);
		float hole_noise = texture(
			cloud_shadow_noise_texture,
			hole_uv).b;
		float hole_threshold = mix(
			0.88,
			0.58,
			clamp(cloud_hole_amount, 0.0, 1.0));
		extreme_opening = smoothstep(
			hole_threshold - 0.08,
			hole_threshold + 0.08,
			hole_noise);
		cloud_occlusion = max(
			cloud_occlusion,
			extreme_cloud_mode * 0.985);
		cloud_occlusion *= 1.0
			- extreme_cloud_mode * extreme_opening * 0.98;
	}
	sun_visibility *= 1.0 - cloud_occlusion
		* clamp(cloud_shadow_direct_strength, 0.0, 1.0);
	vec3 sun_direct = sun_color * sun_energy
		* sun_ndotl * sun_visibility * mix(0.55, 1.0, ao);
	vec3 sky_ambient = sky_color * sky_energy * ambient_ao
		* (1.0 - cloud_occlusion
			* clamp(cloud_shadow_ambient_strength, 0.0, 1.0));
	vec3 bounce_ambient = bounce_color * bounce_energy
		* mix(0.35, 1.0, ambient_ao)
		* (1.0 - cloud_occlusion
			* clamp(cloud_shadow_ambient_strength, 0.0, 1.0));
	vec3 interior_ambient = interior_light_color
		* interior_light_energy * ambient_ao;

	vec3 local_direct = vec3(0.0);
	vec3 local_specular = vec3(0.0);
	float lamp_visibility = 0.0;
	vec4 lamp_page_0 = vec4(0.0);
	vec4 lamp_page_1 = vec4(0.0);
	vec4 lamp_page_2 = vec4(0.0);
	vec4 lamp_page_3 = vec4(0.0);
	if (shadowed_light_count > 0) {
		lamp_page_0 = texture(lamp_shadow_texture_0, SCREEN_UV);
		if (shadowed_light_count > 3) {
			lamp_page_1 = texture(lamp_shadow_texture_1, SCREEN_UV);
		}
		if (shadowed_light_count > 6) {
			lamp_page_2 = texture(lamp_shadow_texture_2, SCREEN_UV);
		}
		if (shadowed_light_count > 9) {
			lamp_page_3 = texture(lamp_shadow_texture_3, SCREEN_UV);
		}
	}
	for (int light_index = 0; light_index < 32; light_index++) {
		if (!surface_receive_local_lights
				|| light_index >= local_light_count) {
			break;
		}
		vec4 light_position = local_light_positions[light_index];
		vec4 light_color = local_light_colors[light_index];
		vec2 light_world = light_position.xy;
		float light_height = light_position.z;
		float light_range = max(light_position.w, 1.0);
		float light_energy = light_color.a;
		if (light_energy <= 0.001) {
			continue;
		}
		vec3 lamp_delta = vec3(
			light_world - v_world_position,
			light_height);
		float ground_distance = length(
			light_world - v_world_position);
		float radial = pow(
			clamp(1.0 - ground_distance / light_range, 0.0, 1.0),
			local_light_falloff_powers[light_index]);

		float light_visibility = 1.0;
		if (light_index < shadowed_light_count) {
			vec4 lamp_channels;
			if (light_index < 3) {
				lamp_channels = lamp_page_0;
			} else if (light_index < 6) {
				lamp_channels = lamp_page_1;
			} else if (light_index < 9) {
				lamp_channels = lamp_page_2;
			} else {
				lamp_channels = lamp_page_3;
			}
			int channel_index = light_index % 3;
			if (channel_index == 0) {
				light_visibility = lamp_channels.r;
			} else if (channel_index == 1) {
				light_visibility = lamp_channels.g;
			} else {
				light_visibility = lamp_channels.b;
			}
			light_visibility = smoothstep(
				0.008,
				0.20,
				light_visibility);
			light_visibility = mix(
				1.0,
				light_visibility,
				lamp_shadow_strength);
			if (ignore_self_projected_shadow) {
				light_visibility = mix(
					light_visibility,
					1.0,
					self_world_mask);
			}
		}
		float window_light_flag = local_light_window_flags[light_index];
		if (window_light_flag > 0.5) {
			float same_building = 1.0 - step(
				0.5,
				abs(
					local_light_window_owner_tokens[light_index]
					- surface_building_token));
			light_visibility *= same_building;
		}
		if (apply_wall_lamp_front_gate && window_light_flag < 0.5) {
			float lamp_below_wall_foot = smoothstep(
				wall_foot_world_y - wall_lamp_foot_fade_px,
				wall_foot_world_y + wall_lamp_foot_fade_px,
				light_world.y);
			light_visibility *= lamp_below_wall_foot;
		}
		if (apply_character_facing_gate) {
			float foot_below_light = max(
				character_facing_anchor_world.y - light_world.y,
				0.0);
			float light_facing = 1.0 - smoothstep(
				0.0,
				character_shadow_transition_px,
				foot_below_light);
			light_visibility *= light_facing;
		}
		lamp_visibility = max(lamp_visibility, light_visibility);

		vec3 to_lamp = normalize(lamp_delta);
		float lamp_ndotl = max(dot(normal, to_lamp), 0.0);
		local_direct += light_color.rgb * light_energy
			* radial * lamp_ndotl * light_visibility;

		vec3 view_dir = vec3(0.0, 0.0, 1.0);
		vec3 half_dir = normalize(to_lamp + view_dir);
		float shininess = mix(10.0, 72.0, gloss);
		float specular = pow(
			max(dot(normal, half_dir), 0.0),
			shininess) * gloss;
		local_specular += light_color.rgb * light_energy
			* radial * specular * specular_strength * light_visibility;
	}
	vec3 view_dir_sun = vec3(0.0, 0.0, 1.0);
	vec3 sun_half = normalize(to_sun + view_dir_sun);
	float sun_shininess = mix(10.0, 72.0, gloss);
	float sun_specular = pow(
		max(dot(normal, sun_half), 0.0),
		sun_shininess) * gloss;

	vec3 environmental_lit = base.rgb * (
		sky_ambient + bounce_ambient + sun_direct)
		+ sun_color * sun_energy * sun_specular
			* sun_visibility * specular_strength;
	environmental_lit *= 1.0
		- large_cloud_mode * cloud_occlusion * 0.65;
	environmental_lit *= 1.0
		- extreme_cloud_mode * (1.0 - extreme_opening) * 0.78;
	vec3 local_lit = base.rgb * (interior_ambient + local_direct)
		+ local_specular;
	if (surface_receive_local_lights && surface_use_world_lamp_lightmap) {
		local_lit += base.rgb * world_lamp_light_at(v_world_position);
	}
	vec3 lit = environmental_lit + local_lit;
	lit *= 1.0 - 0.22 * (1.0 - detail_sun_visibility)
		* smoothstep(0.015, 0.22, sun_energy);
	lit *= 1.0 - wall_projected_shadow_ambient_strength
		* player_wall_shadow_darkness;
	if (debug_mode == 1) {
		COLOR = vec4(base.rgb, alpha_mask);
	} else if (debug_mode == 2) {
		COLOR = vec4(normal * 0.5 + 0.5, alpha_mask);
	} else if (debug_mode == 3) {
		COLOR = vec4(vec3(gloss), alpha_mask);
	} else if (debug_mode == 4) {
		COLOR = vec4(vec3(ao), alpha_mask);
	} else if (debug_mode == 5) {
		COLOR = vec4(vec3(sun_visibility), alpha_mask);
	} else if (debug_mode == 6) {
		COLOR = vec4(vec3(lamp_visibility), alpha_mask);
	} else if (debug_mode == 7) {
		COLOR = vec4(
			clamp(lamp_page_0.rgb * 4.0, 0.0, 1.0),
			alpha_mask);
	} else if (debug_mode == 8) {
		COLOR = vec4(
			clamp(lamp_page_1.rgb * 4.0, 0.0, 1.0),
			alpha_mask);
	} else if (debug_mode == 9) {
		COLOR = vec4(
			clamp(lamp_page_2.rgb * 4.0, 0.0, 1.0),
			alpha_mask);
	} else if (debug_mode == 10) {
		COLOR = vec4(
			clamp(lamp_page_3.rgb * 4.0, 0.0, 1.0),
			alpha_mask);
	} else if (debug_mode == 15) {
		COLOR = vec4(vec3(shallow_cloud), alpha_mask);
	} else if (debug_mode == 16) {
		COLOR = vec4(vec3(deep_cloud), alpha_mask);
	} else {
		COLOR = vec4(lit * exposure, alpha_mask);
	}
}
