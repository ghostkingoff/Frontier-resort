#include "res://shaders/lighting_v2/ground_projection.gdshaderinc"

uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float sun_energy : hint_range(0.0, 4.0) = 1.0;
uniform vec3 sky_color : source_color = vec3(0.62, 0.72, 0.66);
uniform float sky_energy : hint_range(0.0, 2.0) = 0.58;
uniform vec3 bounce_color : source_color = vec3(0.44, 0.52, 0.48);
uniform float bounce_energy : hint_range(0.0, 1.0) = 0.1;
uniform float exposure : hint_range(0.1, 3.0) = 1.0;

uniform sampler2D cloud_shadow_noise_texture : filter_linear, repeat_enable;
uniform float cloud_shadow_direct_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_ambient_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_coverage : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_softness : hint_range(0.001, 0.5) = 0.14;
uniform float cloud_shadow_world_scale = 900.0;
uniform float cloud_shadow_y_compression : hint_range(1.0, 2.5) = 1.414214;
uniform vec2 cloud_shadow_offset_px = vec2(0.0);

uniform int local_light_count = 0;
uniform int shadowed_light_count = 0;
uniform vec4 local_light_positions[32];
uniform vec4 local_light_colors[32];
uniform float local_light_falloff_powers[32];
uniform float local_light_ground_ellipse_aspects[32];
uniform float local_light_attenuation_curves[32];
uniform float local_light_window_cutoff_ys[32];
uniform float local_light_window_cutoff_fades[32];
uniform float local_light_window_flags[32];

vec2 grass_lighting_rotate(vec2 value, float angle) {
	float sine = sin(angle);
	float cosine = cos(angle);
	return mat2(vec2(cosine, -sine), vec2(sine, cosine)) * value;
}

float grass_cloud_visibility(vec2 world_position) {
	if (cloud_shadow_direct_strength <= 0.001) {
		return 1.0;
	}
	vec2 cloud_uv = project_ground_position(
		world_position + cloud_shadow_offset_px,
		cloud_shadow_y_compression)
		/ max(cloud_shadow_world_scale, 64.0);
	float broad = texture(
		cloud_shadow_noise_texture,
		grass_lighting_rotate(cloud_uv * 0.47, 0.19)).r;
	float medium = texture(
		cloud_shadow_noise_texture,
		grass_lighting_rotate(
			cloud_uv * 0.93 + vec2(0.41, 0.12),
			-0.37)).g;
	float fine = texture(
		cloud_shadow_noise_texture,
		grass_lighting_rotate(
			cloud_uv * 1.57 + vec2(0.23, 0.67),
			1.11)).b;
	float shape = smoothstep(
		0.08,
		0.92,
		broad * 0.50 + medium * 0.36 + fine * 0.14);
	float threshold = 1.0 - cloud_shadow_coverage;
	float cloud = smoothstep(
		threshold - max(cloud_shadow_softness, 0.001),
		threshold + max(cloud_shadow_softness, 0.001),
		shape);
	return 1.0 - cloud * cloud_shadow_direct_strength;
}

vec3 grass_local_light(vec2 world_position, vec3 normal) {
	vec3 result = vec3(0.0);
	for (int light_index = 0; light_index < 32; light_index++) {
		if (light_index >= local_light_count) {
			break;
		}
		vec4 light_position = local_light_positions[light_index];
		vec4 light_color = local_light_colors[light_index];
		if (light_color.a <= 0.001) {
			continue;
		}
		vec2 ground_delta = light_position.xy - world_position;
		ground_delta.y *= local_light_ground_ellipse_aspects[light_index];
		float ground_distance = length(ground_delta);
		float radial_base = clamp(
			1.0 - ground_distance / max(light_position.w, 1.0),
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
		float window_ground_gate = smoothstep(
			local_light_window_cutoff_ys[light_index]
				- local_light_window_cutoff_fades[light_index],
			local_light_window_cutoff_ys[light_index]
				+ local_light_window_cutoff_fades[light_index],
			world_position.y);
		float visibility = mix(
			1.0,
			window_ground_gate,
			local_light_window_flags[light_index]);
		vec3 to_light = normalize(vec3(
			ground_delta,
			max(light_position.z, 0.001)));
		float light_facing = max(dot(normal, to_light), 0.0);
		result += light_color.rgb * light_color.a
			* radial * light_facing * visibility;
	}
	return result;
}

vec3 grass_surface_light(vec2 world_position, vec3 normal) {
	vec3 ambient = sky_color * sky_energy * 0.72
		+ bounce_color * bounce_energy * 0.34;
	vec3 direct = sun_color * sun_energy * vec3(0.34, 0.39, 0.29);
	float cloud = grass_cloud_visibility(world_position);
	vec3 environmental = (ambient + direct * cloud)
		* mix(1.0, 1.0 - cloud_shadow_ambient_strength * 0.35,
			cloud_shadow_coverage);
	return environmental + grass_local_light(world_position, normal);
}
