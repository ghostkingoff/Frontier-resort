shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform sampler2D world_lamp_lightmap : filter_linear, repeat_disable;
uniform vec2 world_lamp_world_size_px = vec2(4096.0, 2560.0);
uniform vec3 world_lamp_color : source_color = vec3(0.56, 0.73, 0.30);
uniform float world_lamp_energy : hint_range(0.0, 2.0) = 0.0;
uniform float world_lamp_strength : hint_range(0.0, 2.0) = 0.32;
uniform float ambient_light : hint_range(0.0, 1.5) = 1.0;

varying vec2 v_world_position;

void vertex() {
	v_world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV) * COLOR;
	if (base.a <= 0.001) {
		discard;
	}
	vec2 light_uv = clamp(
		v_world_position / max(world_lamp_world_size_px, vec2(1.0)),
		vec2(0.0),
		vec2(1.0));
	vec3 lamp_light = texture(world_lamp_lightmap, light_uv).rgb
		* world_lamp_color
		* world_lamp_energy
		* world_lamp_strength;
	base.rgb *= ambient_light;
	base.rgb = clamp(
		base.rgb + lamp_light * 0.92 + base.rgb * lamp_light * 0.58,
		0.0,
		1.0);
	COLOR = base;
}
