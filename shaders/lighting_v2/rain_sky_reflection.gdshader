shader_type canvas_item;
render_mode unshaded;

#include "res://shaders/lighting_v2/sky_reflection.gdshaderinc"

uniform float rain_intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 color = build_sky_reflection(
		SCREEN_UV * 4096.0,
		SCREEN_UV,
		sky_reflect_horizon_color,
		1.0,
		1.0,
		1.0,
		1.0,
		vec3(0.0),
		0.0);
	color *= mix(1.0, 0.96, rain_intensity);
	COLOR = vec4(color, 1.0);
}
