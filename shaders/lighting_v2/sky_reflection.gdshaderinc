uniform sampler2D sky_reflect_cloud_texture : filter_linear, repeat_enable;
uniform sampler2D sky_reflect_ripple_texture : filter_linear, repeat_enable;
uniform vec3 sky_reflect_zenith_color : source_color = vec3(0.27, 0.40, 0.54);
uniform vec3 sky_reflect_upper_color : source_color = vec3(0.58, 0.72, 0.80);
uniform vec3 sky_reflect_horizon_color : source_color = vec3(0.77, 0.84, 0.86);
uniform vec3 sky_reflect_lower_haze_color : source_color = vec3(0.82, 0.84, 0.83);
uniform vec3 sky_reflect_celestial_color : source_color = vec3(0.97, 0.94, 0.84);
uniform vec2 sky_reflect_celestial_direction = vec2(0.0, 0.0);
uniform vec3 sky_reflect_moon_color : source_color = vec3(0.91, 0.94, 0.98);
uniform vec2 sky_reflect_moon_position = vec2(0.5, 0.2);
uniform float sky_reflect_moon_visibility : hint_range(0.0, 1.0) = 0.0;
uniform float sky_reflect_celestial_glow : hint_range(0.0, 1.0) = 0.35;
uniform float sky_reflect_star_visibility : hint_range(0.0, 1.0) = 0.0;
uniform float sky_reflect_night_factor : hint_range(0.0, 1.0) = 0.0;
uniform float sky_reflect_moon_reflection : hint_range(0.0, 1.0) = 0.0;
uniform float sky_reflect_strength : hint_range(0.0, 1.0) = 0.75;
uniform float sky_reflect_contrast : hint_range(0.0, 1.5) = 0.55;
uniform float sky_reflect_blur : hint_range(0.0, 1.0) = 0.28;
uniform float sky_reflect_wave_world_px = 12.0;
uniform vec2 sky_reflect_wave_screen_scale = vec2(
	0.00078125,
	0.0013888889);
uniform vec2 sky_reflect_ripple_scale_px = vec2(900.0, 420.0);
uniform float sky_reflect_ripple_speed = 0.85;
uniform float sky_reflect_ripple_vertical_ratio : hint_range(0.0, 0.5) = 0.15;
uniform float sky_reflect_horizon_boost : hint_range(0.0, 0.4) = 0.15;
uniform float sky_reflect_time_seconds = 0.0;
uniform vec2 sky_reflect_cloud_offset_px = vec2(0.0);
uniform float sky_reflect_cloud_scale_px = 1600.0;
uniform float sky_reflect_cloud_y_compression : hint_range(0.5, 2.5) = 1.414214;
uniform float sky_reflect_cloud_coverage : hint_range(0.0, 1.0) = 0.0;
uniform float sky_reflect_cloud_strength : hint_range(0.0, 1.0) = 0.0;
uniform float sky_reflect_cloud_softness : hint_range(0.01, 0.5) = 0.12;
uniform float sky_reflect_cloud_rim_strength : hint_range(0.0, 0.3) = 0.0;
uniform float sky_reflect_cloud_scale_factor : hint_range(0.4, 1.5) = 1.0;
uniform float sky_reflect_view_reflection_mix : hint_range(0.0, 0.8) = 0.12;
uniform vec3 sky_water_channel_tint : source_color = vec3(0.33, 0.44, 0.47);
uniform vec3 sky_water_deep_tint : source_color = vec3(0.31, 0.42, 0.45);
uniform vec3 sky_water_shallow_tint : source_color = vec3(0.44, 0.52, 0.53);
uniform vec3 sky_water_snowmelt_tint : source_color = vec3(0.52, 0.61, 0.65);
uniform float sky_water_channel_strength : hint_range(0.0, 1.5) = 0.78;
uniform float sky_water_deep_strength : hint_range(0.0, 1.5) = 1.05;
uniform float sky_water_shallow_strength : hint_range(0.0, 1.5) = 0.65;
uniform float sky_water_snowmelt_strength : hint_range(0.0, 1.5) = 0.42;
uniform float sky_water_channel_blur : hint_range(0.0, 2.0) = 1.15;
uniform float sky_water_deep_blur : hint_range(0.0, 2.0) = 0.90;
uniform float sky_water_shallow_blur : hint_range(0.0, 2.0) = 1.20;
uniform float sky_water_snowmelt_blur : hint_range(0.0, 2.0) = 1.50;
uniform float sky_water_channel_contrast : hint_range(0.0, 1.5) = 0.90;
uniform float sky_water_deep_contrast : hint_range(0.0, 1.5) = 0.98;
uniform float sky_water_shallow_contrast : hint_range(0.0, 1.5) = 0.88;
uniform float sky_water_snowmelt_contrast : hint_range(0.0, 1.5) = 0.72;
uniform float sky_water_channel_wave : hint_range(0.0, 2.0) = 1.35;
uniform float sky_water_deep_wave : hint_range(0.0, 2.0) = 0.80;
uniform float sky_water_shallow_wave : hint_range(0.0, 2.0) = 1.00;
uniform float sky_water_snowmelt_wave : hint_range(0.0, 2.0) = 0.70;

float sky_reflect_hash(vec2 value) {
	vec3 p3 = fract(vec3(value.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec2 sky_reflect_rotate(vec2 value, float angle) {
	float sine = sin(angle);
	float cosine = cos(angle);
	return mat2(vec2(cosine, -sine), vec2(sine, cosine)) * value;
}

float sky_reflect_cloud_density(
		vec2 world_position,
		vec2 warp) {
	vec2 compressed = vec2(
		world_position.x,
		world_position.y * max(sky_reflect_cloud_y_compression, 0.5));
	vec2 uv = (
		compressed
		+ sky_reflect_cloud_offset_px
		+ warp * 22.0
		+ vec2(
			sky_reflect_time_seconds * 4.5,
			sky_reflect_time_seconds * 2.4))
		/ max(
			sky_reflect_cloud_scale_px
				* sky_reflect_cloud_scale_factor,
			128.0);
	float broad = texture(
		sky_reflect_cloud_texture,
		sky_reflect_rotate(uv * 0.47, 0.19)).r;
	float medium = texture(
		sky_reflect_cloud_texture,
		sky_reflect_rotate(
			uv * 0.93 + vec2(0.41, 0.12),
			-0.37)).g;
	float detail = texture(
		sky_reflect_cloud_texture,
		sky_reflect_rotate(
			uv * 1.57 + vec2(0.23, 0.67),
			1.11)).b;
	return broad * 0.50 + medium * 0.36 + detail * 0.14;
}

vec2 water_ripple_warp(
		vec2 world_position,
		float time_seconds,
		vec2 scale_px,
		float speed,
		float vertical_ratio) {
	vec2 safe_scale = max(scale_px, vec2(1.0));
	vec2 ripple_uv = world_position / safe_scale
		+ vec2(
			time_seconds * 0.012,
			-time_seconds * 0.007)
			* speed;
	vec2 detail_uv = world_position
		/ max(safe_scale * vec2(1.73, 0.72), vec2(1.0))
		+ vec2(
			-time_seconds * 0.009,
			time_seconds * 0.005)
			* speed
		+ vec2(0.31, 0.17);
	float broad = texture(
		sky_reflect_ripple_texture,
		ripple_uv).r - 0.5;
	float fine = texture(
		sky_reflect_ripple_texture,
		detail_uv).b - 0.5;
	float crest = texture(
		sky_reflect_ripple_texture,
		ripple_uv * 1.37 + vec2(0.41, 0.23)).g - 0.5;
	return vec2(
		broad * 0.76 + fine * 0.34 + crest * 0.16,
		(broad * 0.27 + fine * 0.13) * vertical_ratio);
}

vec2 sky_reflect_wave_warp(vec2 world_position) {
	return water_ripple_warp(
		world_position,
		sky_reflect_time_seconds,
		sky_reflect_ripple_scale_px,
		sky_reflect_ripple_speed,
		sky_reflect_ripple_vertical_ratio);
}

float sky_reflect_cloud_mask(
		vec2 world_position,
		vec2 wave_warp,
		float blur,
		float coverage) {
	float cloud_density = sky_reflect_cloud_density(
		world_position,
		wave_warp);
	float dense_shape = smoothstep(0.16, 0.84, cloud_density);
	float threshold = 1.0 - clamp(coverage, 0.0, 1.0);
	float core_threshold = 1.0 - clamp(coverage, 0.0, 1.0)
		* clamp(coverage, 0.0, 1.0);
	float softness = sky_reflect_cloud_softness
		* mix(0.82, 1.18, clamp(blur, 0.0, 1.0));
	float cloud_edge = smoothstep(
		threshold - softness,
		threshold + softness,
		dense_shape);
	float cloud_core = smoothstep(
		core_threshold - softness * 0.72,
		core_threshold + softness * 0.72,
		dense_shape);
	return clamp(cloud_edge * (0.72 + cloud_core * 0.28), 0.0, 1.0);
}

vec3 build_sky_reflection(
		vec2 world_position,
		vec2 screen_uv,
		vec3 water_tint,
		float strength_scale,
		float blur_scale,
		float contrast_scale,
		float wave_scale,
		vec3 view_reflection,
		float view_mix) {
	vec3 effective_water_tint = mix(
		water_tint,
		water_tint * 0.22
			+ sky_reflect_zenith_color * 0.08,
		sky_reflect_night_factor);
	vec2 wave_warp = sky_reflect_wave_warp(world_position);
	vec2 wave_screen_offset = wave_warp
		* sky_reflect_wave_world_px
		* max(wave_scale, 0.05)
		* sky_reflect_wave_screen_scale;
	float vertical = clamp(
		screen_uv.y
			+ wave_screen_offset.y
			+ wave_screen_offset.x * 0.22,
		0.0,
		1.0);
	float blur = clamp(
		sky_reflect_blur * max(blur_scale, 0.1),
		0.0,
		1.0);
	float softness = mix(0.10, 0.34, blur);
	float upper_mix = smoothstep(
		max(0.0, 0.42 - softness),
		0.42 + softness,
		vertical);
	float horizon_mix = smoothstep(
		max(0.0, 0.73 - softness),
		min(1.0, 0.73 + softness),
		vertical);
	float haze_mix = smoothstep(
		max(0.0, 0.91 - softness * 0.5),
		1.0,
		vertical);
	vec3 color = mix(
		sky_reflect_zenith_color,
		sky_reflect_upper_color,
		upper_mix);
	color = mix(color, sky_reflect_horizon_color, horizon_mix);
	color = mix(
		color,
		sky_reflect_lower_haze_color,
		haze_mix * mix(0.18, 0.46, sky_reflect_horizon_boost
			/ 0.22));

	float contrast = clamp(
		sky_reflect_contrast * max(contrast_scale, 0.1),
		0.0,
		1.35);
	float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(
		vec3(luminance),
		color,
		clamp(0.88 + contrast * 0.10, 0.88, 1.0));
	color = clamp(
		(color - vec3(0.5))
			* mix(0.82, 1.18, contrast)
			+ vec3(0.5),
		vec3(0.0),
		vec3(1.0));

	float cloud_shape = sky_reflect_cloud_mask(
		world_position,
		wave_warp,
		blur,
		sky_reflect_cloud_coverage);
	float cloud_rim = cloud_shape
		* (1.0 - cloud_shape)
		* 4.0;
	vec3 day_cloud_body = mix(
		sky_reflect_upper_color,
		sky_reflect_horizon_color,
		0.48) * mix(1.12, 1.04, blur);
	day_cloud_body += sky_reflect_celestial_color
		* sky_reflect_celestial_glow
		* 0.055;
	vec3 night_cloud_body = mix(
		sky_reflect_zenith_color,
		sky_reflect_upper_color,
		0.42) * 0.72;
	vec3 cloud_body = mix(
		day_cloud_body,
		night_cloud_body,
		sky_reflect_night_factor);

	vec2 star_uv = screen_uv * vec2(360.0, 220.0)
		+ world_position / 4096.0
		+ sky_reflect_celestial_direction * 4.0;
	vec2 star_cell = floor(star_uv);
	vec2 star_local = fract(star_uv) - 0.5;
	float star_roll = sky_reflect_hash(star_cell);
	float star = step(0.9915, star_roll)
		* (1.0 - smoothstep(0.07, 0.25, length(star_local)));
	color += sky_reflect_moon_color * star
		* sky_reflect_star_visibility
		* mix(1.05, 0.38, vertical);

	vec2 celestial_side = normalize(
		sky_reflect_celestial_direction + vec2(0.0001, 0.0));
	float celestial_alignment = smoothstep(
		-0.30,
		0.96,
		dot(screen_uv - vec2(0.5), celestial_side));
	float celestial_band = celestial_alignment
		* mix(1.0, 0.42, vertical);
	color += sky_reflect_celestial_color
		* celestial_band
		* sky_reflect_celestial_glow
		* 0.13;

	vec2 moon_delta = screen_uv - sky_reflect_moon_position;
	moon_delta.x *= 1.7777778;
	float moon_distance = length(moon_delta);
	float moon_disc = 1.0 - smoothstep(0.030, 0.038, moon_distance);
	float moon_halo = 1.0 - smoothstep(0.040, 0.145, moon_distance);
	color = mix(
		color,
		sky_reflect_moon_color,
		moon_disc * sky_reflect_moon_visibility * 0.94);
	color += sky_reflect_moon_color
		* moon_halo
		* sky_reflect_moon_visibility
		* 0.16;

	color = mix(
		color,
		cloud_body,
		clamp(
			cloud_shape * sky_reflect_cloud_strength
				* mix(1.62, 1.08, blur),
			0.0,
			1.0));
	vec3 cloud_light = mix(
		sky_reflect_horizon_color,
		sky_reflect_celestial_color,
		0.48);
	color += cloud_light * cloud_rim
		* sky_reflect_cloud_rim_strength
		* sky_reflect_cloud_strength;

	float moon_glint = smoothstep(
		0.48,
		0.88,
		sky_reflect_hash(floor(star_uv * 0.42))
			* 0.42
			+ (wave_warp.x + 0.5) * 0.58);
	color += sky_reflect_celestial_color
		* sky_reflect_moon_reflection
		* moon_glint
		* celestial_band
		* 0.22;

	float final_strength = clamp(
		sky_reflect_strength * max(strength_scale, 0.0),
		0.0,
		1.0);
	final_strength = max(
		final_strength,
		sky_reflect_night_factor * 0.48);
	vec3 reflected = mix(effective_water_tint, color, final_strength);
	return mix(
		reflected,
		view_reflection,
		clamp(view_mix, 0.0, 1.0));
}
