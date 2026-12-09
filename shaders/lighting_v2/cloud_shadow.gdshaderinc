uniform sampler2D cloud_shadow_noise_texture : filter_linear, repeat_enable;
uniform float cloud_shadow_direct_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_ambient_strength : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_coverage : hint_range(0.0, 1.0) = 0.0;
uniform float cloud_shadow_softness : hint_range(0.001, 0.5) = 0.14;
uniform float cloud_shadow_world_scale = 900.0;
uniform float cloud_shadow_y_compression : hint_range(1.0, 2.5) = 1.414214;
uniform vec2 cloud_shadow_offset_px = vec2(0.0);
uniform float cloud_hole_size = 1.4;
uniform float cloud_hole_amount : hint_range(0.0, 1.0) = 0.55;

struct CloudShadowSample {
	float occlusion;
	float shape;
	float shallow;
	float deep;
	float large_mode;
	float extreme_mode;
	float extreme_opening;
	float activity;
};

vec2 cloud_shadow_rotate(vec2 value, float angle) {
	float sine = sin(angle);
	float cosine = cos(angle);
	return mat2(vec2(cosine, -sine), vec2(sine, cosine)) * value;
}

CloudShadowSample sample_cloud_shadow(vec2 world_position) {
	CloudShadowSample sample_data;
	sample_data.occlusion = 0.0;
	sample_data.shape = 0.0;
	sample_data.shallow = 0.0;
	sample_data.deep = 0.0;
	sample_data.large_mode = smoothstep(
		0.94,
		0.97,
		cloud_shadow_coverage);
	sample_data.extreme_mode = smoothstep(
		0.985,
		0.995,
		cloud_shadow_coverage);
	sample_data.extreme_opening = 0.0;
	sample_data.activity = smoothstep(
		0.001,
		0.08,
		cloud_shadow_direct_strength + cloud_shadow_ambient_strength);
	if (cloud_shadow_direct_strength <= 0.001
			&& cloud_shadow_ambient_strength <= 0.001) {
		return sample_data;
	}
	vec2 cloud_uv = project_ground_position(
		world_position + cloud_shadow_offset_px,
		cloud_shadow_y_compression)
		/ max(cloud_shadow_world_scale, 64.0);
	float broad = texture(
		cloud_shadow_noise_texture,
		cloud_shadow_rotate(cloud_uv * 0.47, 0.19)).r;
	float medium = texture(
		cloud_shadow_noise_texture,
		cloud_shadow_rotate(
			cloud_uv * 0.93 + vec2(0.41, 0.12),
			-0.37)).g;
	float fine = texture(
		cloud_shadow_noise_texture,
		cloud_shadow_rotate(
			cloud_uv * 1.57 + vec2(0.23, 0.67),
			1.11)).b;
	float shape = smoothstep(
		0.08,
		0.92,
		broad * 0.50 + medium * 0.36 + fine * 0.14);
	sample_data.shape = shape;
	float shallow_threshold = 1.0 - cloud_shadow_coverage;
	float deep_threshold = 1.0
		- cloud_shadow_coverage * cloud_shadow_coverage;
	float shallow_softness = max(cloud_shadow_softness * 1.35, 0.001);
	float deep_softness = max(cloud_shadow_softness * 0.95, 0.001);
	float shallow_cloud = smoothstep(
		shallow_threshold - shallow_softness,
		shallow_threshold + shallow_softness,
		shape);
	float deep_cloud = smoothstep(
		deep_threshold - deep_softness,
		deep_threshold + deep_softness,
		shape);
	sample_data.shallow = shallow_cloud;
	sample_data.deep = deep_cloud;
	float occlusion = shallow_cloud
		* mix(0.42, 1.0, smoothstep(0.0, 1.0, deep_cloud));
	float large_core = smoothstep(0.04, 0.16, shape);
	occlusion = max(
		occlusion,
		sample_data.large_mode * large_core * 0.94);
	vec2 hole_uv = cloud_uv
		* (1.4 / max(cloud_hole_size, 0.25))
		+ vec2(0.61, 0.27);
	float hole_noise = texture(
		cloud_shadow_noise_texture,
		hole_uv).b;
	float hole_threshold = mix(
		0.88,
		0.58,
		clamp(cloud_hole_amount, 0.0, 1.0));
	sample_data.extreme_opening = smoothstep(
		hole_threshold - 0.08,
		hole_threshold + 0.08,
		hole_noise);
	occlusion = max(
		occlusion,
		sample_data.extreme_mode * 0.985);
	occlusion *= 1.0
		- sample_data.extreme_mode * sample_data.extreme_opening * 0.98;
	sample_data.occlusion = clamp(occlusion, 0.0, 1.0);
	return sample_data;
}

float cloud_shadow_raw_attenuation(CloudShadowSample sample_data) {
	float attenuation = 1.0
		- sample_data.large_mode * sample_data.occlusion * 0.325;
	attenuation *= 1.0
		- sample_data.extreme_mode
			* (1.0 - sample_data.extreme_opening) * 0.39;
	return clamp(attenuation, 0.0, 1.0);
}

float cloud_shadow_final_attenuation(CloudShadowSample sample_data) {
	return mix(
		1.0,
		cloud_shadow_raw_attenuation(sample_data),
		sample_data.activity);
}
