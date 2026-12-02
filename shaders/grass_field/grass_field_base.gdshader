shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/grass_field/grass_lighting.gdshaderinc"
#include "res://shaders/lighting_v2/snow_cover.gdshaderinc"

uniform sampler2D field_noise_texture : filter_linear, repeat_disable;
uniform sampler2D eligibility_mask : filter_nearest, repeat_disable;
uniform vec2 field_size_px = vec2(4096.0, 2560.0);

uniform vec3 grass_ground_dark : source_color = vec3(0.157, 0.420, 0.193);
uniform vec3 grass_ground_mid : source_color = vec3(0.247, 0.529, 0.220);
uniform vec3 grass_ground_light : source_color = vec3(0.396, 0.651, 0.290);

float grass_hash(vec2 value) {
	return fract(sin(dot(value, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float eligible = texture(eligibility_mask, UV).r;
	if (eligible < 0.5) {
		discard;
	}
	vec2 world_position = UV * field_size_px;
	vec4 field = texture(field_noise_texture, UV);
	float large = smoothstep(0.16, 0.88, field.r);
	float density = smoothstep(0.23, 0.82, field.g);
	float detail = field.b;
	float patches = smoothstep(0.30, 0.72, field.a);
	vec3 base_color = mix(grass_ground_dark, grass_ground_mid, large);
	base_color = mix(
		base_color,
		grass_ground_light,
		patches * mix(0.18, 0.44, density));
	float root_shade = 0.88 + grass_hash(floor(world_position / 2.0)) * 0.12;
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
		* grass_surface_light(world_position, light_normal)
		* exposure;
	COLOR = vec4(lit, 1.0);
}
