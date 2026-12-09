shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/grass_field/grass_lighting.gdshaderinc"
#include "res://shaders/lighting_v2/snow_cover.gdshaderinc"

uniform sampler2D blade_atlas : filter_nearest, repeat_disable;
uniform sampler2D building_terrain_mask : filter_nearest, repeat_disable;
uniform sampler2D eligibility_mask : filter_nearest, repeat_disable;
uniform float atlas_columns = 4.0;
uniform vec2 field_size_px = vec2(4096.0, 2560.0);

uniform float wind_strength_px = 3.2;
uniform float wind_speed = 0.16;
uniform float wind_wavelength_px = 460.0;
uniform vec2 wind_direction = vec2(0.94, 0.34);
uniform float wind_gust_speed = 0.04;
uniform float grass_wind_time = 0.0;
uniform vec4 grass_full_density_rect = vec4(-1.0, -1.0, 1000000.0, 1000000.0);
uniform vec4 grass_offscreen_rect = vec4(-1.0, -1.0, 1000000.0, 1000000.0);
uniform float grass_outer_keep_ratio : hint_range(0.0, 1.0) = 0.5;

uniform vec3 grass_blade_dark : source_color = vec3(0.184, 0.482, 0.196);
uniform vec3 grass_blade_light : source_color = vec3(0.486, 0.733, 0.329);

varying vec4 v_instance_data;
varying vec2 v_world_root;
varying vec2 v_quad_uv;
varying vec4 v_instance_color;
varying vec2 v_world_position;
varying float v_grass_density_keep;

void vertex() {
	v_quad_uv = UV;
	v_instance_data = INSTANCE_CUSTOM;
	v_instance_color = COLOR;
	v_world_root = (MODEL_MATRIX * vec4(0.0, 0.5, 0.0, 1.0)).xy;
	float inside_full_density = step(
		grass_full_density_rect.x,
		v_world_root.x)
		* step(grass_full_density_rect.y, v_world_root.y)
		* step(v_world_root.x, grass_full_density_rect.z)
		* step(v_world_root.y, grass_full_density_rect.w);
	float inside_offscreen_ring = step(
		grass_offscreen_rect.x,
		v_world_root.x)
		* step(grass_offscreen_rect.y, v_world_root.y)
		* step(v_world_root.x, grass_offscreen_rect.z)
		* step(v_world_root.y, grass_offscreen_rect.w);
	vec2 density_cell = floor(v_world_root / vec2(8.0));
	float density_hash = fract(sin(dot(
		density_cell,
		vec2(127.1, 311.7))) * 43758.5453);
	float outer_keep = inside_offscreen_ring
		* step(density_hash, grass_outer_keep_ratio);
	v_grass_density_keep = max(
		inside_full_density,
		outer_keep);
	float top_weight = clamp(UV.y, 0.0, 1.0);
	float bend_weight = pow(top_weight, 1.45);
	vec2 wind_axis = normalize(wind_direction + vec2(0.0001, 0.0));
	float travel = dot(v_world_root, wind_axis)
		/ max(wind_wavelength_px, 1.0);
	float primary_wave = sin(
		travel * TAU - grass_wind_time * wind_speed * TAU);
	float secondary_wave = sin(
		travel * TAU * 0.57
			- grass_wind_time * wind_gust_speed * TAU
			+ v_world_root.y * 0.0017);
	float gust = mix(0.48, 1.0, 0.5 + 0.5 * secondary_wave);
	float bend = (primary_wave * 0.82 + secondary_wave * 0.18)
		* wind_strength_px
		* v_instance_data.z
		* gust
		* bend_weight;
	VERTEX.x += bend;
	VERTEX.y += abs(bend) * 0.035 * bend_weight;
	v_world_position = (
		MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 eligibility_uv = clamp(
		v_world_root / max(field_size_px, vec2(1.0)),
		vec2(0.0),
		vec2(0.999999));
	if (texture(eligibility_mask, eligibility_uv).r < 0.5
			|| v_grass_density_keep < 0.5) {
		discard;
	}
	vec2 building_mask_uv = clamp(
		v_world_root / max(field_size_px, vec2(1.0)),
		vec2(0.0),
		vec2(0.999999));
	if (texture(building_terrain_mask, building_mask_uv).r > 0.5) {
		discard;
	}
	float variant = floor(v_instance_data.x + 0.5);
	vec2 atlas_size = vec2(textureSize(blade_atlas, 0));
	float frame_width = atlas_size.x / max(atlas_columns, 1.0);
	vec2 pixel = clamp(
		vec2(
			v_quad_uv.x * frame_width,
			(1.0 - v_quad_uv.y) * atlas_size.y),
		vec2(0.5),
		vec2(frame_width - 0.5, atlas_size.y - 0.5));
	vec2 atlas_uv = vec2(
		variant * frame_width + pixel.x,
		pixel.y) / atlas_size;
	vec4 blade = texture(blade_atlas, atlas_uv);
	if (blade.a < 0.45) {
		discard;
	}
	float vertical = clamp(v_quad_uv.y, 0.0, 1.0);
	vec3 blade_color = mix(
		grass_blade_dark,
		grass_blade_light,
		smoothstep(0.08, 1.0, vertical));
	blade_color *= v_instance_color.rgb;
	vec3 snow_normal = normalize(vec3(
		(0.5 - v_quad_uv.x) * 0.30,
		0.82,
		0.48));
	blade_color = apply_snow_cover(
		blade_color,
		v_world_root,
		snow_normal,
		0.92,
		0.0,
		blade.a);
	vec3 light_normal = normalize(vec3(
		(0.5 - v_quad_uv.x) * 0.22,
		0.0,
		1.0));
	vec3 lit = blade_color
		* grass_surface_light(
			v_world_root,
			light_normal,
			SCREEN_UV)
		* exposure;
	COLOR = vec4(lit, blade.a);
}
