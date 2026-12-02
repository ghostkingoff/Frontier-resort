shader_type canvas_item;
render_mode unshaded;

uniform sampler2D depth_texture : filter_nearest, repeat_disable;
uniform sampler2D highlight_texture : filter_nearest, repeat_disable;
uniform sampler2D noise_texture : filter_nearest, repeat_enable;
uniform vec2 depth_texel_size = vec2(0.00078125, 0.0014204545);
uniform float water_level : hint_range(0.0, 1.0) = 0.72;
uniform float time_seconds = 0.0;
uniform int debug_mode = 0;
uniform vec3 shallow_color : source_color = vec3(0.33, 0.57, 0.64);
uniform vec3 deep_color : source_color = vec3(0.095, 0.24, 0.34);
uniform vec3 surface_highlight_color : source_color = vec3(0.82, 0.93, 0.90);


void fragment() {
	vec4 riverbed = texture(TEXTURE, UV);
	vec4 depth_sample = texture(depth_texture, UV);
	float riverbed_height = depth_sample.r;
	float water_mask = step(riverbed_height, water_level)
		* step(0.001, depth_sample.a);
	vec2 noise_uv = UV * 2.6
		+ vec2(time_seconds * 0.035, -time_seconds * 0.022);
	vec4 flow_noise = texture(noise_texture, noise_uv);
	vec2 refract_offset = (flow_noise.ba - vec2(0.5))
		* mix(0.010, 0.0025, riverbed_height)
		* water_mask;
	vec3 refracted_bed = texture(
		TEXTURE,
		clamp(UV + refract_offset, vec2(0.0), vec2(1.0))).rgb;
	float surface_depth = clamp(
		(water_level - riverbed_height)
			/ max(water_level, 0.001),
		0.0,
		1.0);
	vec3 water_tint = mix(
		deep_color,
		shallow_color,
		smoothstep(0.0, 0.85, riverbed_height));
	vec3 underwater = refracted_bed
		* mix(0.52, 0.32, surface_depth);
	vec3 water_color = mix(
		underwater,
		water_tint,
		mix(0.58, 0.79, surface_depth));
	float caustic = smoothstep(
		0.52,
		0.82,
		texture(
			noise_texture,
			noise_uv * 1.17
				+ vec2(-time_seconds * 0.019, time_seconds * 0.013)).g);
	water_color += shallow_color * caustic
		* smoothstep(0.24, 0.92, surface_depth) * 0.13;
	vec2 highlight_uv = clamp(
		UV + (flow_noise.rg - vec2(0.5)) * 0.003,
		vec2(0.0),
		vec2(1.0));
	vec4 highlight_sample = texture(highlight_texture, highlight_uv);
	vec4 north_depth = texture(
		depth_texture,
		clamp(
			UV - vec2(0.0, depth_texel_size.y * 2.0),
			vec2(0.0),
			vec2(1.0)));
	float north_facing = step(north_depth.a, 0.5);
	if (north_depth.a > 0.5) {
		north_facing = smoothstep(
			0.006,
			0.045,
			north_depth.r - riverbed_height);
	}
	float level_band = 1.0 - smoothstep(
		0.022,
		0.075,
		abs(riverbed_height - water_level));
	float moving_highlight = smoothstep(0.58, 0.88, flow_noise.r);
	float shoreline_highlight = highlight_sample.a
		* level_band * mix(0.48, 1.0, moving_highlight)
		* north_facing;
	water_color += surface_highlight_color
		* shoreline_highlight * 0.64;
	float wave_band = smoothstep(0.72, 0.88, flow_noise.r)
		* smoothstep(0.08, 0.35, surface_depth)
		* north_facing;
	water_color += surface_highlight_color * wave_band * 0.28;
	float water_alpha = mix(0.48, 0.76, surface_depth) * water_mask;
	vec3 final_color = mix(
		riverbed.rgb,
		water_color,
		water_alpha);
	if (debug_mode == 1) {
		final_color = riverbed.rgb;
	} else if (debug_mode == 2) {
		final_color = depth_sample.a > 0.5
			? vec3(riverbed_height)
			: riverbed.rgb * 0.24;
	} else if (debug_mode == 3) {
		final_color = mix(
			riverbed.rgb * 0.35,
			vec3(0.88, 0.98, 1.0),
			highlight_sample.a);
	} else if (debug_mode == 4) {
		final_color = mix(
			riverbed.rgb * 0.30,
			vec3(0.12, 0.55, 0.72),
			water_mask);
	}
	COLOR = vec4(final_color, 1.0);
}
