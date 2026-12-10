shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/lighting_v2/ground_projection.gdshaderinc"
#include "res://shaders/lighting_v2/cloud_shadow.gdshaderinc"
#include "res://shaders/lighting_v2/rain_ground.gdshaderinc"
#include "res://shaders/lighting_v2/snow_cover.gdshaderinc"
#include "res://shaders/lighting_v2/world_lamp_lighting.gdshaderinc"
#include "res://shaders/lighting_v2/sky_reflection.gdshaderinc"

uniform sampler2D normal_texture : filter_linear, repeat_disable;
uniform sampler2D specular_texture : filter_linear, repeat_disable;
uniform sampler2D occlusion_texture : filter_linear, repeat_disable;
uniform sampler2D sun_shadow_texture : filter_linear, repeat_disable;
uniform sampler2D detail_sun_shadow_texture : filter_linear, repeat_disable;
uniform sampler2D player_sun_shadow_texture : filter_linear, repeat_disable;
uniform sampler2D grass_noise_shadow_texture : filter_linear, repeat_enable;
uniform float grass_noise_shadow_strength : hint_range(0.0, 0.6) = 0.0;
uniform float grass_noise_shadow_time = 0.0;
uniform vec2 grass_noise_shadow_offset_px = vec2(0.0);
uniform float grass_noise_shadow_rotation = 0.0;
uniform float grass_noise_shadow_scale_px = 1800.0;
uniform vec2 grass_noise_shadow_drift_px = vec2(1.2, 0.4);
uniform float grass_noise_shadow_threshold : hint_range(0.0, 1.0) = 0.40;
uniform float grass_noise_shadow_softness : hint_range(0.01, 0.5) = 0.26;
uniform sampler2D buildable_water_field_texture : filter_nearest, repeat_disable;
uniform sampler2D buildable_water_highlight_texture : filter_linear, repeat_enable;
uniform sampler2D buildable_water_highlight_mask_texture : filter_linear, repeat_enable;
uniform sampler2D buildable_water_reflection_noise_texture : filter_linear, repeat_enable;
uniform sampler2D buildable_water_fill_mask_texture : filter_nearest, repeat_disable;
uniform sampler2D buildable_water_static_ice_texture : filter_nearest, repeat_enable;
uniform float buildable_water_overlay_mode : hint_range(0.0, 1.0) = 0.0;
uniform float buildable_water_surface_only : hint_range(0.0, 1.0) = 0.0;
uniform float buildable_water_static_ice : hint_range(0.0, 1.0) = 0.0;
uniform vec2 buildable_water_static_ice_size_px = vec2(1536.0, 1086.0);
uniform float buildable_water_static_ice_y_compression : hint_range(0.25, 1.0) = 0.70710678;
uniform vec2 buildable_water_grid_size_cells = vec2(128.0, 80.0);
uniform float buildable_water_cell_size_px = 32.0;
uniform float buildable_water_enabled : hint_range(0.0, 1.0) = 0.0;
uniform float buildable_water_level : hint_range(0.0, 1.0) = 0.86;
uniform float buildable_water_time_seconds = 0.0;
uniform float buildable_water_surface_alpha : hint_range(0.0, 1.0) = 1.0;
uniform float water_surface_max_alpha : hint_range(0.0, 1.0) = 0.8;
uniform float buildable_water_reflection_distortion : hint_range(0.0, 0.05) = 0.022;
uniform float buildable_water_wave_strength : hint_range(0.0, 0.5) = 0.13;
uniform float buildable_water_highlight_fade_strength : hint_range(0.0, 0.6) = 0.18;
uniform float buildable_water_highlight_radius_px = 320.0;
uniform float buildable_water_highlight_fine_radius_px = 145.0;
uniform float buildable_water_reflection_radius_px = 640.0;
uniform vec2 buildable_water_highlight_frame_grid = vec2(4.0, 4.0);
uniform float buildable_water_highlight_morph_rate = 10.0;
uniform float buildable_water_highlight_static : hint_range(0.0, 1.0) = 0.0;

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

uniform int local_light_count = 0;
uniform vec4 local_light_positions[32];
uniform vec4 local_light_colors[32];
uniform float local_light_falloff_powers[32];
uniform float local_light_ground_ellipse_aspects[32];
uniform float local_light_attenuation_curves[32];
uniform float local_light_window_cutoff_ys[32];
uniform float local_light_window_cutoff_fades[32];
uniform float local_light_window_flags[32];
uniform float lamp_shadow_strength : hint_range(0.0, 1.0) = 0.85;

uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float specular_strength : hint_range(0.0, 2.0) = 0.35;
uniform float occlusion_strength : hint_range(0.0, 1.0) = 0.82;
uniform int debug_mode = 0;

varying vec2 v_world_position;

void vertex() {
	v_world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

vec2 _grass_shadow_rotate(vec2 value, float angle) {
	float sine = sin(angle);
	float cosine = cos(angle);
	return mat2(vec2(cosine, -sine), vec2(sine, cosine)) * value;
}

vec2 buildable_water_uv(vec2 world_position) {
	vec2 cell = world_position / max(buildable_water_cell_size_px, 1.0);
	return (cell + vec2(0.5)) / max(
		buildable_water_grid_size_cells,
		vec2(1.0));
}

vec2 buildable_water_noise_uv(vec2 world_uv) {
	// The generated 512x362 sheet already contains the full wave domain.
	// Sampling with aspect correction keeps the visual height at 1/sqrt(2).
	world_uv.y *= 1.41421356237;
	return world_uv;
}

vec4 buildable_water_highlight_frame_at(
		vec2 world_uv,
		int frame_index) {
	vec2 atlas_size = vec2(textureSize(
		buildable_water_highlight_texture,
		0));
	vec2 frame_grid = max(
		buildable_water_highlight_frame_grid,
		vec2(1.0));
	vec2 frame_size = atlas_size / frame_grid;
	int frame_count = max(
		int(frame_grid.x * frame_grid.y),
		1);
	int wrapped = int(mod(float(frame_index), float(frame_count)));
	int column = int(mod(float(wrapped), frame_grid.x));
	int row = int(floor(float(wrapped) / frame_grid.x));
	vec2 local_uv = fract(world_uv);
	vec2 frame_pixel = clamp(
		local_uv * frame_size,
		vec2(1.0),
		frame_size - vec2(1.0));
	vec2 atlas_uv = (
		vec2(float(column), float(row)) * frame_size
			+ frame_pixel) / atlas_size;
	return texture(buildable_water_highlight_texture, atlas_uv);
}

vec4 buildable_deep_puddle_water_surface(
		vec3 ground_color,
		vec3 reflection_color,
		vec3 water_lighting,
		vec3 local_specular_color,
		float sun_specular_amount,
		float sun_visibility_amount,
		float inner_mask,
		float reflection_mask,
		float water_brightness,
		float water_alpha,
		float coverage,
		float reflection_strength,
		float wave_height,
		float wave_crest,
		float fine_wave,
		float highlight_fade) {
	float deep_mask = clamp(inner_mask, 0.0, 1.0);
	float wave_mix = mix(0.35, 1.0, deep_mask);
	vec3 surface_base = mix(
		ground_color * 0.24,
		sky_color * 0.15,
		mix(0.30, 0.58, deep_mask));
	vec3 surface_lit = surface_base * water_lighting
		+ local_specular_color * 0.82
		+ sun_color * sun_energy * sun_specular_amount
			* sun_visibility_amount * specular_strength * 0.28;
	surface_lit *= water_brightness;
	float wave_glint = smoothstep(0.56, 0.88, wave_height)
		* (0.34 + fine_wave * 0.66);
	wave_glint = max(
		wave_glint,
		wave_crest * (0.32 + fine_wave * 0.42));
	surface_lit *= 1.0 + (wave_height - 0.5) * 2.0
		* buildable_water_wave_strength * 0.58 * wave_mix;
	float fade_energy = smoothstep(
		0.0,
		1.0,
		clamp(highlight_fade, 0.0, 1.0))
		* buildable_water_highlight_fade_strength * wave_mix;
	surface_lit += (
		sky_color * 0.68
			+ sun_color * sun_energy * 0.22)
		* wave_glint * buildable_water_wave_strength * wave_mix;
	vec3 highlight_color = (
		sky_color * 0.32
			+ sun_color * 0.68)
		* fade_energy;
	surface_lit += highlight_color;
	vec3 reflected_surface = surface_lit * 0.16
		+ reflection_color
			* mix(0.35, 0.85, deep_mask)
			* water_brightness
		+ highlight_color
			* mix(0.72, 1.10, deep_mask)
			* water_brightness;
	float reflection_weight = reflection_strength
		* mix(0.25, 0.92, clamp(reflection_mask, 0.0, 1.0));
	vec3 color = mix(
		surface_lit,
		reflected_surface,
		reflection_weight);
	float alpha = coverage * water_alpha
		* mix(0.32, 1.0, clamp(reflection_mask, 0.0, 1.0));
	alpha = min(alpha, clamp(water_surface_max_alpha, 0.0, 1.0));
	return vec4(color, alpha);
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	if (base.a <= 0.001) {
		discard;
	}
	float water_fill_mask = texture(
		buildable_water_fill_mask_texture,
		UV).a;
	if (buildable_water_surface_only > 0.5
			&& (buildable_water_enabled < 0.5
				|| water_fill_mask < 0.5)) {
		COLOR = vec4(0.0);
		discard;
	}
	vec3 encoded_normal = texture(normal_texture, UV).rgb * 2.0 - 1.0;
	encoded_normal.xy *= normal_strength;
	vec3 normal = normalize(vec3(
		encoded_normal.x,
		-encoded_normal.y,
		max(encoded_normal.z, 0.08)));
	vec2 snow_sample_position = mix(
		v_world_position,
		UV * snow_surface_uv_size_px,
		snow_surface_local_uv_mix);
	base.rgb = apply_snow_cover(
		base.rgb,
		snow_sample_position,
		normal,
		snow_surface_scale,
		snow_surface_top_gate_strength,
		base.a);
	float snow_priority_mask = snow_cover_mask(
		snow_sample_position,
		normal,
		snow_surface_scale,
		snow_surface_top_gate_strength)
		* step(0.5, clamp(base.a, 0.0, 1.0));
	float macro_variation = sin(v_world_position.x * 0.019)
		+ sin(v_world_position.y * 0.027 + 1.7)
		+ sin((v_world_position.x + v_world_position.y) * 0.011);
	base.rgb *= clamp(1.0 + macro_variation * 0.022, 0.90, 1.10);

	float ao = texture(occlusion_texture, UV).r;
	float gloss = texture(specular_texture, UV).r;
	float exposed_ground = 1.0 - snow_priority_mask;
	vec3 rain_puddle_fields = rain_puddle_masks(v_world_position)
		* exposed_ground;
	float rain_puddle = rain_puddle_fields.x;
	float rain_inner = rain_puddle_fields.y;
	float rain_reflection_value = rain_puddle_fields.z;
	float rain_shore = clamp(rain_puddle - rain_inner, 0.0, 1.0);
	vec2 shared_water_flow = vec2(0.7071, 0.7071);
	vec2 highlight_flow_scroll = shared_water_flow
		* buildable_water_time_seconds
		* vec2(0.056, 0.036);
	vec2 highlight_uv = buildable_water_noise_uv(
		v_world_position / buildable_water_highlight_radius_px
			- highlight_flow_scroll);
	vec2 highlight_fine_uv = buildable_water_noise_uv(
		v_world_position / buildable_water_highlight_fine_radius_px
		+ vec2(-shared_water_flow.y, shared_water_flow.x)
			* buildable_water_time_seconds * 0.038
		- highlight_flow_scroll * 1.7);
	vec2 reflection_flow_scroll = shared_water_flow
		* buildable_water_time_seconds
		* vec2(0.014, 0.009);
	vec2 reflection_noise_uv;
	vec4 shared_wave_sample;
	float shared_fine_wave;
	float highlight_fade;
	if (buildable_water_highlight_static > 0.5) {
		vec2 ice_size = vec2(textureSize(
			buildable_water_highlight_texture,
			0));
		vec2 static_uv = v_world_position
			/ max(ice_size * 0.58, vec2(1.0));
		static_uv.y /= max(
			buildable_water_static_ice_y_compression,
			0.001);
		vec2 broad_uv = static_uv
			+ highlight_flow_scroll * 0.18;
		reflection_noise_uv = broad_uv;
		vec2 fine_uv = static_uv * 1.37
			+ vec2(-shared_water_flow.y, shared_water_flow.x)
				* buildable_water_time_seconds * 0.008
			+ vec2(0.19, 0.37);
		vec2 fade_uv = static_uv * 0.73
			+ vec2(
				buildable_water_time_seconds * 0.006,
				-buildable_water_time_seconds * 0.004);
		float broad_luma = dot(
			texture(
				buildable_water_highlight_texture,
				broad_uv).rgb,
			vec3(0.2126, 0.7152, 0.0722));
		float fine_luma = dot(
			texture(
				buildable_water_highlight_texture,
				fine_uv).rgb,
			vec3(0.2126, 0.7152, 0.0722));
		float fade_luma = dot(
			texture(
				buildable_water_highlight_texture,
				fade_uv).rgb,
			vec3(0.2126, 0.7152, 0.0722));
		float broad_crack = smoothstep(0.30, 0.76, broad_luma);
		float fine_crack = smoothstep(0.34, 0.84, fine_luma);
		float fade_field = smoothstep(0.26, 0.72, fade_luma);
		shared_wave_sample = vec4(
			broad_crack,
			max(broad_crack, fine_crack * 0.82),
			fine_crack,
			fade_field);
		shared_fine_wave = fine_crack;
		float fade_clock = buildable_water_time_seconds
			* mix(0.85, 1.75, fine_crack)
			+ fade_field * TAU;
		float fade_wave = 0.5 + 0.5 * sin(fade_clock);
		vec2 highlight_direction = shared_water_flow;
		vec2 highlight_world_drift = highlight_direction
			* buildable_water_time_seconds
			* vec2(0.056, 0.036)
			* 0.18
			* buildable_water_highlight_radius_px;
		vec2 mask_direction = vec2(
			-highlight_direction.y,
			highlight_direction.x);
		vec2 mask_drift_world = mask_direction
			* length(highlight_world_drift)
			* 2.0;
		vec2 mask_uv = buildable_water_noise_uv(
			(v_world_position + mask_drift_world)
				/ max(
					buildable_water_highlight_radius_px * 1.18,
					1.0));
		vec3 mask_rgb = texture(
			buildable_water_highlight_mask_texture,
			mask_uv).rgb;
		float mask_value = dot(
			mask_rgb,
			vec3(0.2126, 0.7152, 0.0722));
		float mask_gate = mix(
			0.0,
			1.0,
			smoothstep(0.30, 0.70, mask_value));
		highlight_fade = max(broad_crack, fine_crack * 0.78)
			* mix(0.55, 1.0, smoothstep(0.0, 1.0, fade_wave))
			* mask_gate;
	} else {
		reflection_noise_uv = buildable_water_noise_uv(
			v_world_position / buildable_water_reflection_radius_px
				- reflection_flow_scroll);
		int frame_count = int(max(
			buildable_water_highlight_frame_grid.x
				* buildable_water_highlight_frame_grid.y,
			1.0));
		int frame_a = 0;
		int frame_b = frame_count / 2;
		float morph_phase = buildable_water_time_seconds
			* buildable_water_highlight_morph_rate * 0.11
			+ v_world_position.x * 0.00031
			+ v_world_position.y * 0.00023;
		float morph_blend = 0.5 + 0.5 * sin(morph_phase);
		shared_wave_sample = mix(
			buildable_water_highlight_frame_at(
				highlight_uv,
				frame_a),
			buildable_water_highlight_frame_at(
				highlight_uv,
				frame_b),
			morph_blend);
		shared_fine_wave = mix(
			shared_wave_sample.b,
			mix(
				buildable_water_highlight_frame_at(
					highlight_fine_uv,
					frame_a),
				buildable_water_highlight_frame_at(
					highlight_fine_uv,
					frame_b),
				morph_blend).b,
			0.58);
		vec2 highlight_fade_uv = highlight_fine_uv * 0.73
			+ vec2(
				buildable_water_time_seconds * 0.017,
				-buildable_water_time_seconds * 0.011);
		float highlight_fade_field = mix(
			buildable_water_highlight_frame_at(
				highlight_fade_uv,
				frame_a).a,
			buildable_water_highlight_frame_at(
				highlight_fade_uv,
				frame_b).a,
			morph_blend);
		float fade_clock = buildable_water_time_seconds
			* mix(1.15, 2.35, shared_wave_sample.g)
			+ shared_wave_sample.r * TAU;
		float fade_wave = 0.5 + 0.5 * sin(
			fade_clock + highlight_fade_field * TAU);
		highlight_fade = smoothstep(
			0.18,
			0.82,
			highlight_fade_field) * smoothstep(0.0, 1.0, fade_wave);
	}
	vec2 shared_noise_texel = 1.0 / vec2(textureSize(
		buildable_water_reflection_noise_texture,
		0));
	float shared_wave_left = texture(
		buildable_water_reflection_noise_texture,
		reflection_noise_uv - vec2(shared_noise_texel.x, 0.0)).r;
	float shared_wave_right = texture(
		buildable_water_reflection_noise_texture,
		reflection_noise_uv + vec2(shared_noise_texel.x, 0.0)).r;
	float shared_wave_up = texture(
		buildable_water_reflection_noise_texture,
		reflection_noise_uv - vec2(0.0, shared_noise_texel.y)).r;
	float shared_wave_down = texture(
		buildable_water_reflection_noise_texture,
		reflection_noise_uv + vec2(0.0, shared_noise_texel.y)).r;
	vec2 shared_reflection_warp = vec2(
		shared_wave_right - shared_wave_left,
		shared_wave_down - shared_wave_up) * 1.65;
	vec2 reflection_uv = clamp(
		SCREEN_UV + shared_reflection_warp
			* buildable_water_reflection_distortion,
		vec2(0.0),
		vec2(1.0));
	vec4 view_reflection_sample = texture(
		water_reflection_texture,
		reflection_uv);
	vec3 view_reflection = view_reflection_sample.rgb;
	float view_reflection_alpha = view_reflection_sample.a;
	normal = normalize(mix(
		normal,
		vec3(0.0, 0.0, 1.0),
		rain_puddle * 0.92));
	ao = mix(ao, 1.0, rain_puddle);
	gloss = mix(gloss, max(gloss, 0.90), rain_puddle);
	base.rgb *= mix(
		1.0,
		0.88,
		max(rain_intensity, rain_wetness) * exposed_ground);
	float ambient_ao = mix(1.0, ao, occlusion_strength);

	vec3 to_sun = normalize(sun_direction);
	float sun_ndotl = max(dot(normal, to_sun), 0.0);
	float sun_visibility_luminance = dot(
		texture(sun_shadow_texture, SCREEN_UV).rgb,
		vec3(0.2126, 0.7152, 0.0722));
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
	float player_sun_luminance = dot(
		texture(player_sun_shadow_texture, SCREEN_UV).rgb,
		vec3(0.2126, 0.7152, 0.0722));
	float player_sun_visibility = smoothstep(
		0.10,
		0.82,
		player_sun_luminance);
	sun_visibility *= player_sun_visibility;
	sun_visibility = mix(
		1.0,
		sun_visibility,
		clamp(shadow_alpha, 0.0, 1.0));
	CloudShadowSample cloud_sample = sample_cloud_shadow(v_world_position);
	float cloud_occlusion = cloud_sample.occlusion;
	float water_cloud_shape = cloud_sample.shape;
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
	float cloud_activity = cloud_sample.activity;

	vec3 local_direct = vec3(0.0);
	vec3 local_specular = vec3(0.0);
	float lamp_visibility = 0.0;
	for (int light_index = 0; light_index < 32; light_index++) {
		if (light_index >= local_light_count) {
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
		vec2 ground_delta = light_world - v_world_position;
		ground_delta.y *= local_light_ground_ellipse_aspects[light_index];
		vec3 lamp_delta = vec3(ground_delta, light_height);
		float ground_distance = length(ground_delta);
		float radial_base = clamp(
			1.0 - ground_distance / light_range,
			0.0,
			1.0);
		float radial = pow(
			radial_base,
			local_light_falloff_powers[light_index]);
		if (local_light_attenuation_curves[light_index] > 1.5) {
			radial = radial_base;
		} else if (local_light_attenuation_curves[light_index] > 0.5) {
			float distance_ratio = 1.0 - radial_base;
			radial = radial_base / (1.0 + distance_ratio * 5.0);
		}

		float light_visibility = 1.0;
		float window_ground_gate = smoothstep(
			local_light_window_cutoff_ys[light_index]
				- local_light_window_cutoff_fades[light_index],
			local_light_window_cutoff_ys[light_index]
				+ local_light_window_cutoff_fades[light_index],
			v_world_position.y);
		light_visibility *= mix(
			1.0,
			window_ground_gate,
			local_light_window_flags[light_index]);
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
	environmental_lit *= cloud_shadow_final_attenuation(cloud_sample);
	vec3 world_lamp_light = world_lamp_light_at(v_world_position);
	vec3 local_lit = base.rgb * local_direct + local_specular;
	local_lit += base.rgb * world_lamp_light;
	vec3 lit = environmental_lit + local_lit;
	lit *= 1.0 - 0.22 * (1.0 - detail_sun_visibility)
		* smoothstep(0.015, 0.22, sun_energy);
	vec3 water_lighting = sky_ambient + bounce_ambient
		+ sun_direct + local_direct + world_lamp_light;
	float water_light_energy = dot(
		water_lighting,
		vec3(0.2126, 0.7152, 0.0722));
	float puddle_mix = clamp(rain_inner, 0.0, 1.0);
	float puddle_wave = mix(
		sky_water_shallow_wave,
		sky_water_deep_wave,
		puddle_mix);
	float puddle_blur = mix(
		sky_water_shallow_blur,
		sky_water_deep_blur,
		puddle_mix);
	float puddle_contrast = mix(
		sky_water_shallow_contrast,
		sky_water_deep_contrast,
		puddle_mix);
	float puddle_strength = mix(
		sky_water_shallow_strength,
		sky_water_deep_strength,
		puddle_mix);
	vec3 puddle_water_tint = mix(
		sky_water_shallow_tint,
		sky_water_deep_tint,
		puddle_mix);
	vec3 channel_sky_reflection = build_sky_reflection(
		v_world_position,
		SCREEN_UV,
		sky_water_channel_tint,
		sky_water_channel_strength,
		sky_water_channel_blur,
		sky_water_channel_contrast,
		sky_water_channel_wave,
		view_reflection,
		sky_reflect_view_reflection_mix * view_reflection_alpha);
	vec3 puddle_sky_reflection = build_sky_reflection(
		v_world_position,
		SCREEN_UV,
		puddle_water_tint,
		puddle_strength,
		puddle_blur,
		puddle_contrast,
		puddle_wave,
		view_reflection,
		sky_reflect_view_reflection_mix
			* view_reflection_alpha);
	float water_light_driver = smoothstep(
		0.012,
		0.42,
		water_light_energy);
	float water_alpha = mix(0.045, 1.0, water_light_driver);
	float water_brightness = mix(0.08, 1.0, water_light_driver);
	float buildable_water_opacity = 0.0;
	if (buildable_water_enabled > 0.5) {
		float current_filled = water_fill_mask;
		float coverage = current_filled
			* clamp(buildable_water_surface_alpha, 0.0, 1.0);
		vec4 deep_puddle_surface = buildable_deep_puddle_water_surface(
			base.rgb,
			channel_sky_reflection,
			water_lighting,
			local_specular,
			sun_specular,
			sun_visibility,
			1.0,
			1.0,
			water_brightness,
			water_alpha,
			coverage,
			rain_reflection_strength,
			shared_wave_sample.r,
			shared_wave_sample.g,
			shared_fine_wave,
			highlight_fade);
		lit = deep_puddle_surface.rgb;
		buildable_water_opacity = deep_puddle_surface.a;
	}
	vec4 puddle_surface = buildable_deep_puddle_water_surface(
		base.rgb,
		puddle_sky_reflection,
		water_lighting,
		local_specular,
		sun_specular,
		sun_visibility,
		rain_inner,
		rain_reflection_value,
		water_brightness,
		water_alpha,
		rain_puddle,
		rain_reflection_strength,
		shared_wave_sample.r,
		shared_wave_sample.g,
		shared_fine_wave,
		highlight_fade);
	float buildable_water_ground_gate = 0.0;
	if (buildable_water_enabled > 0.5) {
		buildable_water_ground_gate = water_fill_mask;
	}
	float puddle_alpha = puddle_surface.a
		* (1.0 - buildable_water_opacity)
		* (1.0 - buildable_water_ground_gate);
	lit = mix(
		lit * mix(
			1.0,
			0.88,
			max(rain_intensity, rain_wetness)),
		puddle_surface.rgb,
		puddle_alpha);
	float exposed_water_surface = 1.0 - buildable_water_ground_gate;
	lit += sky_color * rain_shore * 0.08
		* water_alpha * water_brightness * exposed_water_surface;
	float grass_noise_shadow = 0.0;
	if (grass_noise_shadow_strength > 0.001) {
		vec2 grass_uv = (
			v_world_position
			+ grass_noise_shadow_offset_px
			+ grass_noise_shadow_drift_px * grass_noise_shadow_time)
			/ max(grass_noise_shadow_scale_px, 1.0);
		grass_uv = _grass_shadow_rotate(
			grass_uv,
			grass_noise_shadow_rotation);
		float grass_noise_a = texture(
			grass_noise_shadow_texture,
			grass_uv).r;
		float grass_noise_b = texture(
			grass_noise_shadow_texture,
			_grass_shadow_rotate(
				grass_uv * 1.73,
				-0.61)).g;
		float grass_density = grass_noise_a * 0.68
			+ grass_noise_b * 0.32;
		grass_noise_shadow = smoothstep(
			grass_noise_shadow_threshold,
			grass_noise_shadow_threshold
				+ grass_noise_shadow_softness,
			grass_density);
	}
	lit *= 1.0 - grass_noise_shadow_strength * grass_noise_shadow;
	if (debug_mode == 1) {
		COLOR = base;
	} else if (debug_mode == 2) {
		COLOR = vec4(normal * 0.5 + 0.5, 1.0);
	} else if (debug_mode == 3) {
		COLOR = vec4(vec3(gloss), 1.0);
	} else if (debug_mode == 4) {
		COLOR = vec4(vec3(ao), 1.0);
	} else if (debug_mode == 5) {
		COLOR = vec4(vec3(sun_visibility), 1.0);
	} else if (debug_mode == 6) {
		COLOR = vec4(vec3(lamp_visibility), 1.0);
	} else if (debug_mode == 7) {
		COLOR = vec4(vec3(0.0), 1.0);
	} else if (debug_mode == 8) {
		COLOR = vec4(vec3(0.0), 1.0);
	} else if (debug_mode == 9) {
		COLOR = vec4(vec3(0.0), 1.0);
	} else if (debug_mode == 10) {
		COLOR = vec4(vec3(0.0), 1.0);
	} else if (debug_mode == 11) {
		COLOR = vec4(vec3(0.0), 1.0);
	} else if (debug_mode == 12) {
		COLOR = vec4(vec3(rain_puddle), 1.0);
	} else if (debug_mode == 13) {
		COLOR = vec4(vec3(highlight_fade), 1.0);
	} else if (debug_mode == 14) {
		COLOR = vec4(channel_sky_reflection, 1.0);
	} else if (debug_mode == 15) {
		COLOR = vec4(vec3(cloud_sample.shallow), 1.0);
	} else if (debug_mode == 16) {
		COLOR = vec4(vec3(cloud_sample.deep), 1.0);
	} else {
		if (buildable_water_static_ice > 0.5) {
			vec2 ice_uv = v_world_position
				/ max(buildable_water_static_ice_size_px, vec2(1.0));
			ice_uv.y /= max(
				buildable_water_static_ice_y_compression,
				0.001);
			vec3 ice_color = texture(
				buildable_water_static_ice_texture,
				ice_uv).rgb;
			COLOR = vec4(
				ice_color * exposure,
				water_fill_mask * base.a);
		} else {
			float output_alpha = max(base.a, buildable_water_opacity);
			if (buildable_water_surface_only > 0.5) {
				output_alpha = buildable_water_opacity;
			}
			COLOR = vec4(
				lit * exposure,
				output_alpha);
		}
	}
}
