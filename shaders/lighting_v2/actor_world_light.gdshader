shader_type canvas_item;
render_mode unshaded, blend_mix;

#include "res://shaders/lighting_v2/ground_projection.gdshaderinc"
#include "res://shaders/lighting_v2/cloud_shadow.gdshaderinc"

uniform sampler2D world_lamp_lightmap : filter_linear, repeat_disable;
uniform sampler2D normal_texture : hint_normal, filter_nearest, repeat_disable;
uniform sampler2D occlusion_texture : filter_nearest, repeat_disable;
uniform sampler2D specular_texture : filter_nearest, repeat_disable;
uniform sampler2D sun_shadow_texture : filter_linear, repeat_disable;
uniform sampler2D detail_sun_shadow_texture : filter_linear, repeat_disable;
uniform vec4 self_shadow_world_rect = vec4(
	1000000.0, 1000000.0, -1000000.0, -1000000.0);
uniform bool ignore_self_projected_shadow = true;
uniform float shadow_alpha : hint_range(0.0, 1.0) = 1.0;
uniform vec2 world_lamp_world_size_px = vec2(4096.0, 2560.0);
uniform vec3 world_lamp_color : source_color = vec3(0.56, 0.73, 0.30);
uniform float world_lamp_energy : hint_range(0.0, 2.0) = 0.0;
uniform float world_lamp_strength : hint_range(0.0, 2.0) = 0.32;
uniform float world_lamp_gain : hint_range(0.0, 12.0) = 8.0;
uniform float world_lamp_color_mix : hint_range(0.0, 1.0) = 0.18;
uniform float world_lamp_gradient_step_texels : hint_range(0.5, 6.0) = 2.0;
uniform bool use_normal_map = false;
uniform float normal_strength : hint_range(0.0, 1.0) = 0.65;
uniform float normal_xy_strength : hint_range(0.0, 2.0) = 0.9;
uniform float occlusion_strength : hint_range(0.0, 1.0) = 0.72;
uniform float specular_strength : hint_range(0.0, 2.0) = 0.42;
uniform vec3 sun_direction = vec3(0.0, 0.6, 0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.78);
uniform float sun_energy : hint_range(0.0, 4.0) = 1.0;
uniform vec3 sky_color : source_color = vec3(0.62, 0.72, 0.66);
uniform float sky_energy : hint_range(0.0, 2.0) = 0.58;
uniform vec3 bounce_color : source_color = vec3(0.44, 0.52, 0.48);
uniform float bounce_energy : hint_range(0.0, 1.0) = 0.1;
uniform float exposure : hint_range(0.01, 3.0) = 1.0;

varying vec2 v_world_position;

void vertex() {
	v_world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float sample_world_lamp_field(vec2 uv) {
	vec3 sample_color = texture(
		world_lamp_lightmap,
		clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	return clamp(
		dot(sample_color, vec3(0.2126, 0.7152, 0.0722)),
		0.0,
		1.0);
}

void fragment() {
	// CanvasItem 的片元 COLOR 已经包含纹理采样与节点 modulate；
	// 再次乘 texture(TEXTURE, UV) 会把人物底色平方而明显压暗。
	vec4 base = COLOR;
	float alpha_mask = base.a;
	vec3 normal = vec3(0.0, 0.0, 1.0);
	float ao = 1.0;
	float gloss = 0.0;
	if (use_normal_map) {
		vec4 normal_sample = texture(normal_texture, UV);
		alpha_mask *= normal_sample.a;
		vec3 encoded_normal = normal_sample.rgb * 2.0 - 1.0;
		encoded_normal.xy *= normal_xy_strength;
		normal = normalize(vec3(
			encoded_normal.x,
			-encoded_normal.y,
			max(encoded_normal.z, 0.08)));
		ao = texture(occlusion_texture, UV).r;
		gloss = texture(specular_texture, UV).r;
	}
	if (alpha_mask <= 0.001) {
		discard;
	}

	float ambient_ao = mix(1.0, ao, occlusion_strength);
	vec3 sun_axis = vec3(0.0, 0.0, 1.0);
	if (length(sun_direction) > 0.0001) {
		sun_axis = normalize(sun_direction);
	}
	float sun_ndotl = max(dot(normal, sun_axis), 0.0);
	vec3 shadow_weights = vec3(0.2126, 0.7152, 0.0722);
	float sun_shadow_luminance = dot(
		texture(sun_shadow_texture, SCREEN_UV).rgb,
		shadow_weights);
	float self_shadow_mask = step(
		self_shadow_world_rect.x,
		v_world_position.x)
		* step(v_world_position.x, self_shadow_world_rect.z)
		* step(self_shadow_world_rect.y, v_world_position.y)
		* step(v_world_position.y, self_shadow_world_rect.w);
	sun_shadow_luminance = mix(
		sun_shadow_luminance,
		1.0,
		self_shadow_mask * float(ignore_self_projected_shadow));
	float sun_visibility = smoothstep(
		0.015,
		0.72,
		sun_shadow_luminance);
	float detail_sun_luminance = dot(
		texture(detail_sun_shadow_texture, SCREEN_UV).rgb,
		shadow_weights);
	float detail_sun_visibility = smoothstep(
		0.08,
		0.72,
		detail_sun_luminance);
	sun_visibility *= detail_sun_visibility;
	sun_visibility = mix(
		1.0,
		sun_visibility,
		clamp(shadow_alpha, 0.0, 1.0));
	CloudShadowSample cloud_sample = sample_cloud_shadow(v_world_position);
	float cloud_occlusion = cloud_sample.occlusion;
	sun_visibility *= 1.0
		- cloud_occlusion
			* clamp(cloud_shadow_direct_strength, 0.0, 1.0);
	vec3 sun_direct = sun_color * sun_energy
		* sun_ndotl * sun_visibility * mix(0.55, 1.0, ao);
	vec3 sky_ambient = sky_color * sky_energy * ambient_ao
		* (1.0
			- cloud_occlusion
				* clamp(cloud_shadow_ambient_strength, 0.0, 1.0));
	vec3 bounce_ambient = bounce_color * bounce_energy
		* mix(0.35, 1.0, ambient_ao)
		* (1.0
			- cloud_occlusion
				* clamp(cloud_shadow_ambient_strength, 0.0, 1.0));
	vec3 sun_half = normalize(sun_axis + vec3(0.0, 0.0, 1.0));
	float sun_shininess = mix(10.0, 72.0, clamp(gloss, 0.0, 1.0));
	float sun_specular = pow(
		max(dot(normal, sun_half), 0.0),
		sun_shininess) * gloss;
	vec3 specular_direct = sun_color * sun_energy
		* sun_specular * sun_visibility * specular_strength;

	vec2 light_uv = clamp(
		v_world_position / max(world_lamp_world_size_px, vec2(1.0)),
		vec2(0.0),
		vec2(1.0));
	float lamp_field = sample_world_lamp_field(light_uv);
	float normal_response = 1.0;
	if (use_normal_map
			&& world_lamp_energy > 0.001
			&& lamp_field > 0.0001) {
		// 轻量做法：只采样世界灯光图的四邻居梯度来估计灯相对角色的方向，
		// 不遍历局部路灯数组，也不为路灯创建实时阴影页。
		vec2 light_texel = 1.0 / vec2(
			textureSize(world_lamp_lightmap, 0));
		vec2 step_uv = light_texel
			* world_lamp_gradient_step_texels;
		float gradient_x = sample_world_lamp_field(
				light_uv + vec2(step_uv.x, 0.0))
			- sample_world_lamp_field(
				light_uv - vec2(step_uv.x, 0.0));
		float gradient_y = sample_world_lamp_field(
				light_uv + vec2(0.0, step_uv.y))
			- sample_world_lamp_field(
				light_uv - vec2(0.0, step_uv.y));
		vec2 gradient = vec2(gradient_x, gradient_y);
		float gradient_length = length(gradient);
		vec2 to_lamp_xy = gradient / max(
			gradient_length, 0.0001);
		vec3 to_lamp = normalize(vec3(
			to_lamp_xy * 0.82,
			0.90));
		float flat_response = max(to_lamp.z, 0.25);
		float local_response = max(
				dot(normal, to_lamp),
				0.0) / flat_response;
		local_response = clamp(
			local_response,
			0.40,
			1.35);
		normal_response = mix(
			1.0,
			local_response,
			normal_strength);
	}

	float lamp_level = lamp_field
		* world_lamp_energy
		* world_lamp_strength
		* world_lamp_gain
		* normal_response;
	vec3 lamp_tint = mix(
		vec3(1.0),
		world_lamp_color,
		world_lamp_color_mix);
	vec3 environmental_lit = base.rgb * (
		sky_ambient
		+ bounce_ambient
		+ sun_direct)
		+ specular_direct;
	environmental_lit *= cloud_shadow_final_attenuation(cloud_sample);
	vec3 local_lit = base.rgb * lamp_tint * lamp_level;
	vec3 lit = environmental_lit + local_lit;
	lit *= 1.0 - 0.22 * (1.0 - detail_sun_visibility)
		* smoothstep(0.015, 0.22, sun_energy);
	lit *= exposure;
	COLOR = vec4(
		clamp(lit, vec3(0.0), vec3(1.0)),
		alpha_mask);
}
