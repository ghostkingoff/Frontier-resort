shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/grass_field/grass_lighting.gdshaderinc"
#include "res://shaders/lighting_v2/snow_cover.gdshaderinc"
#include "res://shaders/lighting_v2/rain_ground.gdshaderinc"

uniform sampler2D field_noise_texture : filter_linear, repeat_disable;
uniform sampler2D eligibility_mask : filter_nearest, repeat_disable;
uniform vec2 field_size_px = vec2(4096.0, 2560.0);
uniform float texture_y_compression : hint_range(0.25, 1.0) = 0.70710678;

uniform vec3 soil_dark : source_color = vec3(0.196, 0.141, 0.114);
uniform vec3 soil_mid : source_color = vec3(0.302, 0.208, 0.157);
uniform vec3 soil_light : source_color = vec3(0.416, 0.294, 0.212);
uniform vec3 stone_dark : source_color = vec3(0.263, 0.231, 0.204);
uniform vec3 stone_light : source_color = vec3(0.545, 0.467, 0.396);
uniform float dryness : hint_range(0.0, 1.0) = 0.12;

float wasteland_hash(vec2 value) {
	return fract(sin(dot(value, vec2(127.1, 311.7))) * 43758.5453);
}

float wasteland_noise(vec2 value) {
	vec2 cell = floor(value);
	vec2 local = fract(value);
	local = local * local * (3.0 - 2.0 * local);
	float a = wasteland_hash(cell);
	float b = wasteland_hash(cell + vec2(1.0, 0.0));
	float c = wasteland_hash(cell + vec2(0.0, 1.0));
	float d = wasteland_hash(cell + vec2(1.0, 1.0));
	return mix(
		mix(a, b, local.x),
		mix(c, d, local.x),
		local.y);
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
	vec2 texture_size = vec2(textureSize(field_noise_texture, 0));
	vec4 field = texture(field_noise_texture, UV);
	vec2 warp = (field.rg - vec2(0.5)) * 0.012;
	vec4 detail_field = texture(field_noise_texture, UV + warp);

	float macro = smoothstep(0.20, 0.80, detail_field.r);
	float clod = smoothstep(0.46, 0.74, detail_field.g);
	float grain = detail_field.b;
	float pebble_source = detail_field.a;
	vec3 color = mix(soil_dark, soil_mid, macro);
	color = mix(
		color,
		soil_light,
		clod * mix(0.24, 0.44, dryness));

	float two_pixel_grain = wasteland_hash(floor(pattern_position * 0.5));
	float four_pixel_grain = wasteland_noise(floor(pattern_position * 0.25));
	float medium_grain = wasteland_noise(pattern_position * 0.075);
	float crumb_grain = wasteland_noise(pattern_position * 0.31);
	color *= 0.76 + grain * 0.28;
	color *= 0.76 + two_pixel_grain * 0.34;
	color *= 0.88 + four_pixel_grain * 0.23;
	color *= 0.89 + medium_grain * 0.20;
	color = mix(
		color,
		soil_light,
		smoothstep(0.67, 0.88, crumb_grain) * 0.16);

	float dark_clod = smoothstep(0.52, 0.72, field.g)
		* (1.0 - smoothstep(0.67, 0.86, field.g));
	color = mix(color, soil_dark, dark_clod * 0.42);

	float pebble = smoothstep(0.70, 0.76, pebble_source);
	float pebble_right = texture(
		field_noise_texture,
		UV + vec2(1.0 / texture_size.x, 0.0)).a;
	float pebble_down = texture(
		field_noise_texture,
		UV + vec2(0.0, 1.0 / texture_size.y)).a;
	float pebble_relief = clamp(
		(pebble_source - pebble_right) * 9.0
			+ (pebble_source - pebble_down) * 7.0,
		-1.0,
		1.0);
	float pebble_variation = wasteland_hash(
		floor(pattern_position * 0.35) + vec2(19.0, 7.0));
	vec3 pebble_color = mix(
		stone_dark,
		stone_light,
		clamp(0.50 + pebble_relief * 0.42
			+ (pebble_variation - 0.5) * 0.36, 0.0, 1.0));
	color = mix(color, pebble_color, pebble * 0.70);

	vec2 stone_grid = floor(pattern_position / 17.0);
	float stone_chance = wasteland_hash(
		stone_grid + vec2(23.0, 71.0));
	float stone_active = step(0.58, stone_chance);
	vec2 stone_center = (
		stone_grid
		+ vec2(
			0.18 + wasteland_hash(stone_grid + vec2(7.0, 31.0)) * 0.64,
			0.18 + wasteland_hash(stone_grid + vec2(43.0, 11.0)) * 0.64)
		) * 17.0;
	float stone_radius = mix(
		1.25,
		3.15,
		wasteland_hash(stone_grid + vec2(83.0, 5.0)));
	vec2 stone_delta = pattern_position - stone_center;
	stone_delta.y *= 1.18;
	float stone_distance = length(stone_delta);
	float small_stone = stone_active * smoothstep(
		stone_radius + 0.55,
		stone_radius - 0.55,
		stone_distance);
	float stone_light_side = clamp(
		0.55 - normalize(stone_delta + vec2(0.001)).y * 0.23
			- normalize(stone_delta + vec2(0.001)).x * 0.15,
		0.0,
		1.0);
	vec3 small_stone_color = mix(
		stone_dark,
		stone_light,
		stone_light_side);
	color = mix(color, small_stone_color, small_stone * 0.84);

	float light_speck = step(
		0.986,
		wasteland_hash(floor(pattern_position / 3.0) + vec2(41.0, 13.0)));
	color = mix(color, stone_light, light_speck * 0.58);
	float dark_speck = step(
		0.990,
		wasteland_hash(floor(pattern_position / 2.0) + vec2(9.0, 67.0)));
	color = mix(color, soil_dark, dark_speck * 0.56);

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
	vec3 rain_puddle_fields = rain_puddle_masks(world_position);
	float rain_puddle = rain_puddle_fields.x;
	float rain_inner = rain_puddle_fields.y;
	float rain_shore = clamp(rain_puddle - rain_inner, 0.0, 1.0);
	vec3 rain_reflection = texture(
		water_reflection_texture,
		SCREEN_UV).rgb;
	vec3 wet_surface = lit * mix(1.0, 0.72, rain_intensity);
	vec3 puddle_surface = mix(
		wet_surface * mix(0.40, 0.18, rain_inner),
		rain_reflection,
		mix(0.34, 0.74, rain_inner));
	puddle_surface += sky_color * rain_shore * 0.055;
	float puddle_alpha = rain_puddle
		* clamp(0.34 + rain_inner * 0.42, 0.0, 0.80);
	lit = mix(wet_surface, puddle_surface, puddle_alpha);
	lit += sky_color * rain_splash_mask(world_position) * 0.045;
	COLOR = vec4(lit, 1.0);
}
