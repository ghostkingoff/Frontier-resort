shader_type canvas_item;
render_mode unshaded;

uniform sampler2D depth_texture : filter_nearest, repeat_disable;
uniform sampler2D waterline_texture : filter_nearest, repeat_disable;
uniform sampler2D noise_texture : filter_nearest, repeat_enable;
uniform float water_level : hint_range(0.0, 1.0) = 0.62;
uniform float time_seconds = 0.0;
uniform int debug_mode = 0;
uniform vec3 shallow_water_color : source_color = vec3(0.31, 0.43, 0.83);
uniform vec3 deep_water_color : source_color = vec3(0.17, 0.28, 0.66);
uniform vec3 waterline_gray : source_color = vec3(0.37, 0.41, 0.42);
uniform vec3 waterline_white : source_color = vec3(0.91, 0.96, 0.94);


void fragment() {
	vec4 terrain = texture(TEXTURE, UV);
	vec4 depth_sample = texture(depth_texture, UV);
	float bed_height = depth_sample.r;
	float covered = step(bed_height, water_level)
		* step(0.001, depth_sample.a);
	float depth = clamp(
		(water_level - bed_height) / max(water_level, 0.001),
		0.0,
		1.0);
	vec4 noise = texture(
		noise_texture,
		UV * 3.2
			+ vec2(time_seconds * 0.018, -time_seconds * 0.012));
	vec3 water_color = mix(
		deep_water_color,
		shallow_water_color,
		smoothstep(0.0, 0.88, bed_height));
	water_color += shallow_water_color
		* smoothstep(0.62, 0.88, noise.g) * 0.07;
	float water_alpha = mix(0.82, 0.94, depth) * covered;
	vec3 final_color = mix(
		terrain.rgb,
		water_color,
		water_alpha);

	vec4 raw_line = texture(waterline_texture, UV);
	float line_level_gate = 1.0 - smoothstep(
		0.025,
		0.085,
		abs(bed_height - water_level));
	float line_gate = raw_line.a * line_level_gate * covered;
	vec3 resolved_line = mix(
		waterline_gray,
		waterline_white,
		step(0.72, raw_line.r + raw_line.g + raw_line.b));
	final_color = mix(
		final_color,
		resolved_line,
		line_gate);

	if (debug_mode == 1) {
		final_color = terrain.rgb;
	} else if (debug_mode == 2) {
		final_color = depth_sample.a > 0.5
			? vec3(bed_height)
			: terrain.rgb * 0.24;
	} else if (debug_mode == 3) {
		final_color = mix(
			terrain.rgb * 0.35,
			raw_line.rgb,
			raw_line.a);
	} else if (debug_mode == 4) {
		final_color = mix(
			terrain.rgb * 0.35,
			vec3(0.18, 0.34, 0.82),
			covered);
	}
	COLOR = vec4(final_color, 1.0);
}
