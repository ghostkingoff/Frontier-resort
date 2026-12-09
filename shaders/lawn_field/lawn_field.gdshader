shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/grass_field/grass_lighting.gdshaderinc"
#include "res://shaders/lighting_v2/snow_cover.gdshaderinc"
#include "res://shaders/lighting_v2/rain_ground.gdshaderinc"
#include "res://shaders/lighting_v2/sky_reflection.gdshaderinc"

uniform sampler2D field_noise_texture : filter_linear, repeat_disable;
uniform sampler2D eligibility_mask : filter_nearest, repeat_disable;
uniform vec2 field_size_px = vec2(4096.0, 2560.0);
uniform float texture_y_compression : hint_range(0.25, 1.0) = 0.70710678;

uniform vec3 lawn_dark : source_color = vec3(0.200, 0.470, 0.196);
uniform vec3 lawn_mid : source_color = vec3(0.298, 0.592, 0.224);
uniform vec3 lawn_light : source_color = vec3(0.420, 0.706, 0.282);
uniform vec3 lawn_tip_light : source_color = vec3(0.525, 0.788, 0.365);
uniform float dryness : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D grass_noise_shadow_texture : filter_linear, repeat_enable;
uniform float grass_noise_shadow_strength : hint_range(0.0, 0.6) = 0.0;
uniform float grass_noise_shadow_time = 0.0;
uniform vec2 grass_noise_shadow_offset_px = vec2(0.0);
uniform float grass_noise_shadow_rotation = 0.0;
uniform float grass_noise_shadow_scale_px = 1800.0;
uniform vec2 grass_noise_shadow_drift_px = vec2(1.2, 0.4);
uniform float grass_noise_shadow_threshold : hint_range(0.0, 1.0) = 0.40;
uniform float grass_noise_shadow_softness : hint_range(0.01, 0.5) = 0.26;

float lawn_hash(vec2 value) {
	return fract(sin(dot(value, vec2(127.1, 311.7))) * 43758.5453);
}

float lawn_noise(vec2 value) {
	vec2 cell = floor(value);
	vec2 local = fract(value);
	local = local * local * (3.0 - 2.0 * local);
	float a = lawn_hash(cell);
	float b = lawn_hash(cell + vec2(1.0, 0.0));
	float c = lawn_hash(cell + vec2(0.0, 1.0));
	float d = lawn_hash(cell + vec2(1.0, 1.0));
	return mix(
		mix(a, b, local.x),
		mix(c, d, local.x),
		local.y);
}

float mowed_blade_mask(vec2 world_position) {
	vec2 blade_grid = vec2(2.15, 4.6);
	vec2 cell = floor(world_position / blade_grid);
	vec2 local = fract(world_position / blade_grid);
	float presence = lawn_hash(cell + vec2(17.0, 43.0));
	float center = 0.16
		+ lawn_hash(cell + vec2(71.0, 29.0)) * 0.68;
	float half_width = 0.035
		+ lawn_hash(cell + vec2(11.0, 89.0)) * 0.075;
	float vertical_start = 0.08
		+ lawn_hash(cell + vec2(53.0, 7.0)) * 0.62;
	float vertical_end = vertical_start
		+ 0.22
		+ lawn_hash(cell + vec2(3.0, 97.0)) * 0.34;
	float horizontal = 1.0 - smoothstep(
		half_width,
		half_width + 0.10,
		abs(local.x - center));
	float vertical = smoothstep(
		vertical_start,
		vertical_start + 0.08,
		local.y)
		* (1.0 - smoothstep(
			vertical_end - 0.08,
			vertical_end,
			local.y));
	return step(0.18, presence) * horizontal * vertical;
}

vec2 lawn_rotate(vec2 value, float angle) {
	float sine = sin(angle);
	float cosine = cos(angle);
	return mat2(vec2(cosine, -sine), vec2(sine, cosine)) * value;
}

void fragment() {
	float eligible = texture(eligibility_mask, UV).r;
	if (eligible < 0.5) {
		discard;
	}
	vec2 world_position = UV * field_size_px;
	vec2 pattern_position = vec2(
		world_position.x,
		world_position.y / max(texture_y_compression, 0.001));
	vec4 field = texture(field_noise_texture, UV);

	float broad = smoothstep(0.18, 0.84, field.r);
	float clumps = smoothstep(0.35, 0.76, field.g);
	float fine = field.b;
	float blade_noise = field.a;
	vec3 color = mix(lawn_dark, lawn_mid, broad);
	color = mix(color, lawn_light, clumps * 0.22);

	float short_fibers = lawn_noise(
		vec2(pattern_position.x * 0.72, pattern_position.y * 0.24));
	float fine_fibers = lawn_noise(
		vec2(pattern_position.x * 1.31, pattern_position.y * 0.47));
	float vertical_fibers = lawn_noise(
		vec2(pattern_position.x * 1.46, pattern_position.y * 0.15));
	float fine_vertical_fibers = lawn_noise(
		vec2(pattern_position.x * 2.12, pattern_position.y * 0.22));
	float short_blade = mowed_blade_mask(pattern_position);
	float pin_light = step(
		0.985,
		lawn_hash(floor(pattern_position / 2.0) + vec2(37.0, 11.0)));
	float dark_fleck = step(
		0.992,
		lawn_hash(floor(pattern_position / 3.0) + vec2(9.0, 61.0)));

	color *= 0.86 + fine * 0.22;
	color *= 0.90 + short_fibers * 0.18;
	color *= 0.94 + fine_fibers * 0.11;
	color = mix(
		color,
		lawn_tip_light,
		smoothstep(0.68, 0.91, vertical_fibers) * 0.22);
	color = mix(
		color,
		lawn_light,
		smoothstep(0.72, 0.92, fine_vertical_fibers) * 0.10);
	color = mix(
		color,
		lawn_tip_light,
		smoothstep(0.76, 0.94, blade_noise) * 0.20);
	color = mix(color, lawn_tip_light, short_blade * 0.24);
	color = mix(color, lawn_dark, (1.0 - short_blade) * 0.025);
	color = mix(color, lawn_tip_light, pin_light * 0.28);
	color = mix(color, lawn_dark, dark_fleck * 0.34);
	color = mix(color, lawn_light, dryness * 0.10);

	vec3 snow_normal = vec3(0.0, 1.0, 0.0);
	color = apply_snow_cover(
		color,
		world_position,
		snow_normal,
		1.0,
		0.0,
		1.0);
	vec3 light_normal = vec3(0.0, 0.0, 1.0);
	vec3 lit = color
		* grass_surface_light(world_position, light_normal, SCREEN_UV)
		* exposure;

	if (grass_noise_shadow_strength > 0.001) {
		vec2 grass_uv = (
			world_position
			+ grass_noise_shadow_offset_px
			+ grass_noise_shadow_drift_px * grass_noise_shadow_time)
			/ max(grass_noise_shadow_scale_px, 1.0);
		grass_uv = lawn_rotate(grass_uv, grass_noise_shadow_rotation);
		float grass_noise_a = texture(
			grass_noise_shadow_texture,
			grass_uv).r;
		float grass_noise_b = texture(
			grass_noise_shadow_texture,
			lawn_rotate(grass_uv * 1.73, -0.61)).g;
		float grass_density = grass_noise_a * 0.68
			+ grass_noise_b * 0.32;
		float grass_shadow = smoothstep(
			grass_noise_shadow_threshold,
			grass_noise_shadow_threshold
				+ grass_noise_shadow_softness,
			grass_density);
		lit *= 1.0 - grass_noise_shadow_strength * grass_shadow;
	}

	vec3 rain_puddle_fields = rain_puddle_masks(world_position);
	float rain_puddle = rain_puddle_fields.x;
	float rain_inner = rain_puddle_fields.y;
	float rain_shore = clamp(rain_puddle - rain_inner, 0.0, 1.0);
	vec4 view_reflection_sample = texture(
		water_reflection_texture,
		SCREEN_UV);
	vec3 view_reflection = view_reflection_sample.rgb;
	float view_reflection_alpha = view_reflection_sample.a;
	float puddle_depth = clamp(rain_inner, 0.0, 1.0);
	float slush_mix = smoothstep(0.05, 0.75, snow_slush_amount);
	vec3 puddle_tint = mix(
		sky_water_shallow_tint,
		sky_water_deep_tint,
		puddle_depth);
	puddle_tint = mix(
		puddle_tint,
		sky_water_snowmelt_tint,
		slush_mix);
	float puddle_strength = mix(
		mix(
			sky_water_shallow_strength,
			sky_water_deep_strength,
			puddle_depth),
		sky_water_snowmelt_strength,
		slush_mix);
	float puddle_blur = mix(
		mix(
			sky_water_shallow_blur,
			sky_water_deep_blur,
			puddle_depth),
		sky_water_snowmelt_blur,
		slush_mix);
	float puddle_contrast = mix(
		mix(
			sky_water_shallow_contrast,
			sky_water_deep_contrast,
			puddle_depth),
		sky_water_snowmelt_contrast,
		slush_mix);
	float puddle_wave = mix(
		mix(
			sky_water_shallow_wave,
			sky_water_deep_wave,
			puddle_depth),
		sky_water_snowmelt_wave,
		slush_mix);
	vec3 sky_reflection = build_sky_reflection(
		world_position,
		SCREEN_UV,
		puddle_tint,
		puddle_strength,
		puddle_blur,
		puddle_contrast,
		puddle_wave,
		view_reflection,
		sky_reflect_view_reflection_mix
			* view_reflection_alpha);
	vec3 wet_surface = lit * mix(
		1.0,
		0.84,
		max(rain_intensity, rain_wetness));
	vec3 puddle_surface = mix(
		wet_surface * mix(0.46, 0.20, rain_inner),
		sky_reflection,
		mix(0.36, 0.76, rain_inner));
	puddle_surface += sky_color * rain_shore * 0.06;
	float puddle_alpha = rain_puddle
		* clamp(0.32 + rain_inner * 0.42, 0.0, 0.79);
	lit = mix(wet_surface, puddle_surface, puddle_alpha);
	COLOR = vec4(lit, 1.0);
}
