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

uniform vec3 grass_ground_dark : source_color = vec3(0.157, 0.420, 0.193);
uniform vec3 grass_ground_mid : source_color = vec3(0.247, 0.529, 0.220);
uniform vec3 grass_ground_light : source_color = vec3(0.396, 0.651, 0.290);

float grass_hash(vec2 value) {
	return fract(sin(dot(value, vec2(127.1, 311.7))) * 43758.5453);
}

vec2 compressed_texture_uv(vec2 uv) {
	float pattern_y = uv.y / max(texture_y_compression, 0.001);
	float mirrored_y = 1.0 - abs(fract(pattern_y * 0.5) * 2.0 - 1.0);
	return vec2(uv.x, mirrored_y);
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
	vec4 field = texture(
		field_noise_texture,
		compressed_texture_uv(UV));
	float large = smoothstep(0.16, 0.88, field.r);
	float density = smoothstep(0.23, 0.82, field.g);
	float detail = field.b;
	float patches = smoothstep(0.30, 0.72, field.a);
	vec3 base_color = mix(grass_ground_dark, grass_ground_mid, large);
	base_color = mix(
		base_color,
		grass_ground_light,
		patches * mix(0.18, 0.44, density));
	float root_shade = 0.88 + grass_hash(floor(pattern_position / 2.0)) * 0.12;
	base_color *= root_shade * mix(0.90, 1.04, detail);
	vec3 snow_normal = vec3(0.0, 1.0, 0.0);
	base_color = apply_snow_cover(
		base_color,
		world_position,
		snow_normal,
		1.0,
		0.0,
		1.0);
	// Flat ground uses the same screen-facing normal as stone tiles. Using an
	// upward 2.5D normal here clips local lights located north of a wall foot.
	vec3 light_normal = vec3(0.0, 0.0, 1.0);
	vec3 lit = base_color
		* grass_surface_light(world_position, light_normal, SCREEN_UV)
		* exposure;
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
		0.88,
		max(rain_intensity, rain_wetness));
	vec3 puddle_surface = mix(
		wet_surface * mix(0.52, 0.24, rain_inner),
		sky_reflection,
		mix(0.40, 0.78, rain_inner));
	puddle_surface += sky_color * rain_shore * 0.07;
	float puddle_alpha = rain_puddle
		* clamp(0.30 + rain_inner * 0.42, 0.0, 0.78);
	lit = mix(wet_surface, puddle_surface, puddle_alpha);
	COLOR = vec4(lit, 1.0);
}
