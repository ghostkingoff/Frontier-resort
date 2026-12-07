uniform sampler2D world_lamp_lightmap : filter_linear, repeat_disable;
uniform vec2 world_lamp_world_size_px = vec2(4096.0, 2560.0);
uniform vec3 world_lamp_color : source_color = vec3(0.56, 0.73, 0.30);
uniform float world_lamp_energy : hint_range(0.0, 2.0) = 0.0;
uniform float world_lamp_strength : hint_range(0.0, 2.0) = 0.32;
uniform bool world_lamp_enabled = true;

vec3 world_lamp_light_at(vec2 world_position) {
	if (!world_lamp_enabled || world_lamp_energy <= 0.001) {
		return vec3(0.0);
	}
	vec2 light_uv = clamp(
		world_position / max(world_lamp_world_size_px, vec2(1.0)),
		vec2(0.0),
		vec2(1.0));
	vec3 lamp_field = clamp(
		texture(world_lamp_lightmap, light_uv).rgb,
		vec3(0.0),
		vec3(1.0));
	return lamp_field
		* world_lamp_color
		* world_lamp_energy
		* world_lamp_strength;
}
