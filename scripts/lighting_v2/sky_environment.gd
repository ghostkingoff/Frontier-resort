class_name SkyEnvironment
extends RefCounted
## Converts the existing lighting, moon and weather states into one shared
## sky-reflection state for every dynamic water surface.

const CONFIG_PATH := "res://data/lighting_v2/sky_environment.json"
const COLOR_KEYS := [
	"zenith_color",
	"upper_sky_color",
	"horizon_color",
	"lower_haze_color",
	"celestial_glow_color",
]
const NUMERIC_KEYS := [
	"celestial_glow_strength",
	"star_visibility",
	"reflection_strength",
	"reflection_contrast",
	"reflection_blur",
	"wave_distortion",
	"horizon_reflection_boost",
]

var document: Dictionary = {}


func _init(loaded_document: Dictionary = {}) -> void:
	document = loaded_document
	if document.is_empty():
		_load_document()


func sample(
		light_state: Dictionary,
		moon_state: Dictionary,
		weather_state: Dictionary,
		hour: float,
		season_id: String,
		sunrise_hour: float) -> Dictionary:
	if light_state.is_empty():
		return {}
	var phase_id := _sky_phase_id(
		str(light_state.get("phase_id", "night")),
		hour,
		sunrise_hour)
	var phase: Dictionary = document.get(
		"phases",
		{}).get(phase_id, {})
	if phase.is_empty():
		return {}
	var state := phase.duplicate(true)
	for key in COLOR_KEYS:
		state[key] = _color(state, key, "#000000")
	for key in NUMERIC_KEYS:
		state[key] = float(state.get(key, 0.0))
	state["sky_phase_id"] = phase_id
	state["weather_id"] = ""
	state["cloud_shape_strength"] = 0.0
	state["cloud_shape_coverage"] = 0.0
	state["cloud_shape_softness"] = 0.12
	state["cloud_shape_rim_strength"] = 0.0
	state["cloud_shape_scale"] = 1.0
	state["moon_water_reflection"] = 0.0

	var is_night := float(light_state.get("sun_energy", 0.0)) <= 0.001
	state["night_factor"] = clampf(
		1.0 - float(light_state.get("sun_energy", 0.0)) * 5.0,
		0.0,
		1.0)
	if is_night and not moon_state.is_empty():
		_apply_moon(state, moon_state)
	_apply_season_tint(state, season_id)
	_apply_weather(state, weather_state, is_night)

	var direct_color: Color = light_state.get(
		"direct_color",
		light_state.get("sun_color", state["celestial_glow_color"]))
	var direct_energy := float(light_state.get(
		"direct_energy",
		light_state.get("sun_energy", 0.0)))
	if float(moon_state.get("moon_energy", 0.0)) > 0.0001:
		direct_color = moon_state.get(
			"moon_color",
			state["celestial_glow_color"])
		direct_energy = float(moon_state.get("moon_energy", direct_energy))
	state["celestial_color"] = direct_color
	state["celestial_energy"] = direct_energy
	var direct_direction: Vector3 = light_state.get(
		"direct_screen_direction",
		Vector3(0.0, 0.0, 1.0))
	state["celestial_direction"] = Vector2(
		direct_direction.x,
		direct_direction.y).normalized()
	var moon_direction: Vector3 = moon_state.get(
		"moon_direction",
		Vector3.ZERO)
	var moon_visibility := clampf(
		float(moon_state.get("moon_energy", 0.0)) * 3.0,
		0.0,
		1.0)
	state["moon_disc_visibility"] = moon_visibility
	state["moon_disc_position"] = Vector2(
		clampf(0.5 + moon_direction.x * 0.46, 0.06, 0.94),
		clampf(0.60 - moon_direction.z * 0.22, 0.32, 0.58))
	state["moon_disc_color"] = moon_state.get(
		"moon_color",
		Color("#E8EFFA"))
	state["season_id"] = season_id
	return state


func water_type(water_type_id: String) -> Dictionary:
	var source: Dictionary = document.get(
		"water_types",
		{}).get(water_type_id, {})
	if source.is_empty():
		source = document.get(
			"water_types",
			{}).get("flowing_channel", {})
	return {
		"strength_scale": float(source.get("strength_scale", 1.0)),
		"blur_scale": float(source.get("blur_scale", 1.0)),
		"contrast_scale": float(source.get("contrast_scale", 1.0)),
		"wave_scale": float(source.get("wave_scale", 1.0)),
		"tint": Color.from_string(
			str(source.get("tint", "#6F8588")),
			Color("#6F8588")),
	}


func _apply_moon(state: Dictionary, moon_state: Dictionary) -> void:
	var moon_visibility := clampf(
		float(moon_state.get("moon_visibility", 1.0)),
		0.0,
		1.0)
	if moon_visibility <= 0.0001:
		return
	var moon_config: Dictionary = document.get("moon_sky", {})
	if moon_config.is_empty():
		return
	var phase_index := clampi(
		int(moon_state.get("moon_phase_index", 0)),
		0,
		7)
	var glow_factor := _array_value(
		moon_config.get("glow_factors", []),
		phase_index,
		0.0)
	var horizon_boost := _array_value(
		moon_config.get("horizon_boosts", []),
		phase_index,
		0.0)
	var reflection_factor := _array_value(
		moon_config.get("reflection_factors", []),
		phase_index,
		0.0)
	var target_stars := _array_value(
		moon_config.get("star_visibility", []),
		phase_index,
		float(state.get("star_visibility", 0.0)))
	target_stars = maxf(target_stars, 0.18)
	var moon_mix := moon_visibility * clampf(
		0.18 + glow_factor * 0.82,
		0.0,
		1.0)
	state["zenith_color"] = (state["zenith_color"] as Color).lerp(
		_color(moon_config, "zenith_color", "#0E203A"),
		moon_mix)
	state["upper_sky_color"] = (state["upper_sky_color"] as Color).lerp(
		_color(moon_config, "upper_sky_color", "#142943"),
		moon_mix)
	var horizon_low := _color(
		moon_config,
		"horizon_color",
		"#203650")
	var horizon_high := _color(
		moon_config,
		"horizon_color_high",
		"#34536F")
	var haze_low := _color(
		moon_config,
		"lower_haze_color",
		"#2A4058")
	var haze_high := _color(
		moon_config,
		"lower_haze_color_high",
		"#49647C")
	var moon_horizon := horizon_low.lerp(
		horizon_high,
		clampf(horizon_boost / 0.22, 0.0, 1.0))
	var moon_haze := haze_low.lerp(
		haze_high,
		clampf(horizon_boost / 0.22, 0.0, 1.0))
	state["horizon_color"] = (state["horizon_color"] as Color).lerp(
		moon_horizon,
		moon_visibility)
	state["lower_haze_color"] = (
		state["lower_haze_color"] as Color).lerp(
			moon_haze,
			moon_visibility)
	state["star_visibility"] = lerpf(
		float(state["star_visibility"]),
		target_stars,
		moon_visibility)
	state["celestial_glow_color"] = _color(
		moon_config,
		"celestial_glow_color",
		"#DDE8F6")
	state["celestial_glow_strength"] = lerpf(
		float(state["celestial_glow_strength"]),
		glow_factor * 0.72,
		moon_visibility)
	state["moon_water_reflection"] = float(
		moon_state.get("moon_energy", 0.0)) \
		* float(state["reflection_strength"]) \
		* reflection_factor


func _apply_season_tint(state: Dictionary, season_id: String) -> void:
	var tint: Dictionary = document.get(
		"season_tints",
		{}).get(season_id, {})
	if tint.is_empty():
		return
	var strength := clampf(float(tint.get("strength", 0.0)), 0.0, 0.2)
	state["zenith_color"] = (state["zenith_color"] as Color).lerp(
		_color(tint, "zenith_tint", "#FFFFFF"),
		strength)
	state["horizon_color"] = (state["horizon_color"] as Color).lerp(
		_color(tint, "horizon_tint", "#FFFFFF"),
		strength)


func _apply_weather(
		state: Dictionary,
		weather_state: Dictionary,
		is_night: bool) -> void:
	var table: Dictionary = document.get(
		"weather",
		{}).get("night" if is_night else "day", {})
	if table.is_empty():
		return
	var weather_peak := 0.0
	for type_id in ["cloud", "fog", "rain", "snow"]:
		var active: Dictionary = weather_state.get(type_id, {})
		var strength := clampf(
			float(active.get("strength", 0.0)),
			0.0,
			1.0)
		if strength <= 0.0001:
			continue
		if type_id != "cloud":
			weather_peak = maxf(weather_peak, strength)
		var overlay_id := _weather_overlay_id(
			type_id,
			str(active.get("size", "medium")))
		var overlay: Dictionary = table.get(overlay_id, {})
		if overlay.is_empty():
			continue
		_apply_weather_overlay(state, overlay, strength)
		state["weather_id"] = overlay_id
		var shape_source := clampf(
			float(active.get("envelope", strength)),
			0.0,
			1.0)
		var cloud_parameters := _reflected_cloud_parameters(
			type_id,
			str(active.get("size", "medium")))
		state["cloud_shape_strength"] = maxf(
			float(state["cloud_shape_strength"]),
			shape_source * float(cloud_parameters.get(
				"strength",
				0.0)))
		state["cloud_shape_coverage"] = maxf(
			float(state["cloud_shape_coverage"]),
			float(cloud_parameters.get("coverage", 0.0)))
		state["cloud_shape_scale"] = minf(
			float(state["cloud_shape_scale"]),
			lerpf(1.0, 0.72, strength))
	state["cloud_shape_strength"] = clampf(
		float(state["cloud_shape_strength"]),
		0.0,
		1.0)
	state["cloud_shape_softness"] = clampf(
		0.025 + float(state["reflection_blur"]) * 0.05,
		0.025,
		0.08)
	state["cloud_shape_rim_strength"] = clampf(
		float(state["celestial_glow_strength"]) * 0.32,
		0.0,
		0.18)
	state["moon_water_reflection"] = float(
		state["moon_water_reflection"]) * (1.0 - weather_peak * 0.92)


func _reflected_cloud_parameters(
		type_id: String,
		size_id: String) -> Dictionary:
	match type_id:
		"cloud":
			match size_id:
				"small":
					return {"coverage": 0.28, "strength": 0.38}
				"medium":
					return {"coverage": 0.58, "strength": 0.72}
				_:
					return {"coverage": 0.88, "strength": 1.0}
		"rain":
			match size_id:
				"small":
					return {"coverage": 0.34, "strength": 0.26}
				"medium":
					return {"coverage": 0.64, "strength": 0.52}
				_:
					return {"coverage": 0.84, "strength": 0.72}
		"snow":
			match size_id:
				"small":
					return {"coverage": 0.42, "strength": 0.24}
				"medium":
					return {"coverage": 0.70, "strength": 0.44}
				_:
					return {"coverage": 0.92, "strength": 0.64}
		"fog":
			match size_id:
				"small":
					return {"coverage": 0.20, "strength": 0.14}
				"medium":
					return {"coverage": 0.36, "strength": 0.18}
				_:
					return {"coverage": 0.54, "strength": 0.22}
	return {"coverage": 0.0, "strength": 0.0}


func _apply_weather_overlay(
		state: Dictionary,
		overlay: Dictionary,
		strength: float) -> void:
	var blend := clampf(
		float(overlay.get("blend", 0.0)) * strength,
		0.0,
		1.0)
	var weather_zenith := _color(overlay, "zenith_color", "#7B8790")
	var weather_horizon := _color(overlay, "horizon_color", "#AEB7B8")
	state["zenith_color"] = (state["zenith_color"] as Color).lerp(
		weather_zenith,
		blend)
	state["upper_sky_color"] = (
		state["upper_sky_color"] as Color).lerp(
			state["zenith_color"],
			blend * 0.58)
	state["horizon_color"] = (state["horizon_color"] as Color).lerp(
		weather_horizon,
		blend)
	state["lower_haze_color"] = (
		state["lower_haze_color"] as Color).lerp(
			weather_horizon,
			blend * 0.72)
	state["star_visibility"] = lerpf(
		float(state["star_visibility"]),
		float(state["star_visibility"]) * float(overlay.get(
			"star_factor",
			1.0)),
		strength)
	state["celestial_glow_strength"] = lerpf(
		float(state["celestial_glow_strength"]),
		float(state["celestial_glow_strength"]) * float(overlay.get(
			"glow_factor",
			1.0)),
		strength)
	state["reflection_strength"] = float(
		state["reflection_strength"]) * lerpf(
			1.0,
			float(overlay.get("reflection_multiplier", 1.0)),
			strength)
	state["reflection_contrast"] = float(
		state["reflection_contrast"]) * lerpf(
			1.0,
			float(overlay.get("contrast_multiplier", 1.0)),
			strength)
	state["reflection_blur"] = clampf(
		float(state["reflection_blur"])
			+ float(overlay.get("blur_add", 0.0)) * strength,
		0.0,
		1.0)
	state["wave_distortion"] = float(
		state["wave_distortion"]) * lerpf(
			1.0,
			float(overlay.get("wave_multiplier", 1.0)),
			strength)


func _sky_phase_id(
		lighting_phase_id: String,
		hour: float,
		sunrise_hour: float) -> String:
	if lighting_phase_id != "night":
		if lighting_phase_id in [
			"blue_hour",
			"sunrise",
			"morning",
			"noon",
			"afternoon",
			"sunset",
			"dusk",
		]:
			return lighting_phase_id
		return "noon"
	var normalized_hour := fposmod(hour, 24.0)
	if normalized_hour >= 20.0 and normalized_hour < 23.0:
		return "night_early"
	if normalized_hour >= 4.0 and normalized_hour < sunrise_hour:
		return "pre_dawn"
	return "night_deep"


func _weather_overlay_id(type_id: String, size_id: String) -> String:
	match type_id:
		"cloud":
			return "cloud_%s" % (
				"large" if size_id == "large"
				else "medium" if size_id == "medium"
				else "small")
		"fog":
			return "fog_dense" if size_id == "large" else "fog_thin"
		"rain", "snow":
			return "%s_%s" % [
				type_id,
				"heavy" if size_id in ["medium", "large"] else "light",
			]
	return ""


func _array_value(
		values: Array,
		index: int,
		fallback: float) -> float:
	if index < 0 or index >= values.size():
		return fallback
	return float(values[index])


func _color(
		source: Dictionary,
		key: String,
		fallback: String) -> Color:
	return Color.from_string(
		str(source.get(key, fallback)),
		Color.from_string(fallback, Color.WHITE))


func _load_document() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		push_warning("[SkyEnvironment] Missing config: %s" % CONFIG_PATH)
		return
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(CONFIG_PATH))
	if parsed is Dictionary:
		document = parsed
	else:
		push_error("[SkyEnvironment] Invalid config: %s" % CONFIG_PATH)
