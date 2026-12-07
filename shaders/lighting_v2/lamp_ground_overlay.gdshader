shader_type canvas_item;
render_mode unshaded, blend_add;

uniform sampler2D static_shadow_mask : filter_linear, repeat_disable;
uniform bool use_static_shadow = false;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.82, 0.42);
uniform vec3 ambient_tint : source_color = vec3(1.0);
uniform float light_energy : hint_range(0.0, 4.0) = 0.0;
uniform float realtime_fade : hint_range(0.0, 1.0) = 0.0;
uniform float falloff_power : hint_range(0.1, 12.0) = 4.0;
uniform float overlay_strength : hint_range(0.0, 1.0) = 0.32;
uniform float shadow_strength : hint_range(0.0, 1.0) = 0.9;
uniform float ground_energy_scale : hint_range(0.0, 2.0) = 1.0;

void fragment() {
	vec4 radial = texture(TEXTURE, UV);
	float cached_visibility = 1.0;
	if (use_static_shadow) {
		float shadow_sample = texture(static_shadow_mask, UV).r;
		cached_visibility = mix(
			1.0,
			smoothstep(0.04, 0.72, shadow_sample),
			shadow_strength);
	}
	// The shared radial texture is authored with exponent 2.4. Re-raise it
	// here so the cached pool uses the same falloff curve as the real-time
	// local-light shader (default exponent 4.0).
	float radial_falloff = pow(
		clamp(radial.a, 0.0, 1.0),
		max(falloff_power, 0.1) / 2.4);
	float energy_alpha = clamp(light_energy / 2.6, 0.0, 1.0);
	float strength = radial_falloff
		* energy_alpha
		* ground_energy_scale
		* cached_visibility
		* (1.0 - realtime_fade)
		* overlay_strength;
	COLOR = vec4(
		lamp_color * ambient_tint * strength,
		1.0);
}
