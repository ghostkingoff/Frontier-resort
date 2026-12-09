class_name MoonCycle
extends RefCounted
## Eight-stage lunar cycle used by the clear-night moonlight module.
## The first game day is intentionally a new moon.

const CONFIG_PATH := "res://data/lighting_v2/moon_phases.json"
const DEFAULT_SYNODIC_DAYS := 29.530588
const PHASE_COUNT := 8
const MAX_MOON_ALTITUDE_DEG := 52.0

var document: Dictionary = {}
var phases: Array[Dictionary] = []
var synodic_days := DEFAULT_SYNODIC_DAYS


func _init(loaded_document: Dictionary = {}) -> void:
	document = loaded_document
	if document.is_empty():
		_load_document()
	_parse_document()


func phase_for_day(day: int) -> Dictionary:
	if phases.is_empty():
		return {}
	var cycle_day := fposmod(
		float(maxi(day, 1) - 1),
		maxf(synodic_days, 0.001))
	var phase_index := clampi(
		floori(cycle_day / _phase_length_days()),
		0,
		phases.size() - 1)
	var phase_start := float(phase_index) * _phase_length_days()
	var phase_progress := clampf(
		(cycle_day - phase_start) / _phase_length_days(),
		0.0,
		1.0)
	return _phase_record(phase_index, cycle_day, phase_progress)


func phase_for_index(phase_index: int) -> Dictionary:
	if phases.is_empty():
		return {}
	var resolved_index := clampi(
		phase_index,
		0,
		phases.size() - 1)
	var cycle_day := float(resolved_index) * _phase_length_days()
	return _phase_record(resolved_index, cycle_day, 0.0)


func _phase_record(
		phase_index: int,
		cycle_day: float,
		phase_progress: float) -> Dictionary:
	var phase := phases[phase_index].duplicate(true)
	phase["phase_index"] = phase_index
	phase["phase_progress"] = phase_progress
	phase["cycle_day"] = cycle_day
	phase["synodic_days"] = synodic_days
	return phase


func sample(
		day: int,
		hour: float,
		solar_noon_hour: float,
		snow_covered: bool = false,
		phase_override_index: int = -1) -> Dictionary:
	var phase := phase_for_index(phase_override_index) \
		if phase_override_index >= 0 else phase_for_day(day)
	if phase.is_empty():
		return {}
	var phase_index := int(phase["phase_index"])
	var normalized_noon := fposmod(
		solar_noon_hour if solar_noon_hour >= 0.0 else 12.0,
		24.0)
	var transit_hour := fposmod(
		normalized_noon + float(phase_index) * 3.0,
		24.0)
	var moonrise_hour := fposmod(transit_hour - 6.0, 24.0)
	var moonset_hour := fposmod(transit_hour + 6.0, 24.0)
	var normalized_hour := fposmod(hour, 24.0)
	var altitude := _moon_altitude_degrees(
		normalized_hour,
		moonrise_hour,
		moonset_hour)
	var horizon_factor := smoothstep(-2.0, 8.0, altitude)
	var altitude_mix := smoothstep(5.0, 25.0, altitude)
	var low_color := _color(phase, "moon_color_low", "#D6C7B7")
	var high_color := _color(phase, "moon_color_high", "#E8EFFA")
	var moon_color := low_color.lerp(high_color, altitude_mix)
	var phase_energy := float(phase.get("moon_energy", 0.0))
	var effective_energy := phase_energy * horizon_factor
	if altitude <= 0.0:
		effective_energy = 0.0
	var exposure_key := "exposure_snow" if snow_covered else "exposure_bare"
	var shadow_key := "shadow_alpha_snow" if snow_covered \
		else "shadow_alpha_bare"
	var bounce_key := "bounce_energy_snow" if snow_covered \
		else "bounce_energy_bare"
	var bounce_color_key := "bounce_color_snow" if snow_covered \
		else "bounce_color_bare"
	var shadow_alpha := float(phase.get(shadow_key, 0.0))
	if altitude <= 0.0:
		shadow_alpha = 0.0
	return {
		"night_moon_available": altitude > 0.0,
		"moon_phase_id": str(phase.get("id", "")),
		"moon_phase": str(phase.get("id", "")),
		"moon_phase_name": str(phase.get("name", "")),
		"moon_phase_index": phase_index,
		"moon_phase_progress": float(phase.get("phase_progress", 0.0)),
		"moon_illumination": float(phase.get(
			"moon_illumination",
			0.0)),
		"moon_energy": effective_energy,
		"moon_base_energy": phase_energy,
		"moon_altitude_deg": altitude,
		"moon_color": moon_color,
		"moon_color_low": low_color,
		"moon_color_high": high_color,
		"moonrise_hour": moonrise_hour,
		"moonset_hour": moonset_hour,
		"visible_start_hour": moonrise_hour,
		"visible_end_hour": moonset_hour,
		"moon_transit_hour": transit_hour,
		"moon_direction": _moon_screen_direction(
			normalized_hour,
			moonrise_hour,
			moonset_hour,
			altitude),
		"sky_color": _color(phase, "sky_color", "#071226"),
		"sky_energy": float(phase.get("sky_energy", 0.015)),
		"exposure": float(phase.get(exposure_key, 0.08)),
		"shadow_alpha": shadow_alpha,
		"shadow_softness": float(phase.get("shadow_softness", 1.0)),
		"bounce_color": _color(document, bounce_color_key, "#243549"),
		"bounce_energy": float(phase.get(bounce_key, 0.01)),
		"snow_covered": snow_covered,
	}


func phase_schedule(
		day: int,
		solar_noon_hour: float,
		phase_override_index: int = -1) -> Dictionary:
	var phase := phase_for_index(phase_override_index) \
		if phase_override_index >= 0 else phase_for_day(day)
	if phase.is_empty():
		return {}
	return schedule_for_phase_index(
		int(phase["phase_index"]),
		solar_noon_hour)


func schedule_for_phase_index(
		phase_index: int,
		solar_noon_hour: float) -> Dictionary:
	if phases.is_empty():
		return {}
	var normalized_noon := fposmod(
		solar_noon_hour if solar_noon_hour >= 0.0 else 12.0,
		24.0)
	var resolved_index := clampi(
		phase_index,
		0,
		phases.size() - 1)
	var transit_hour := fposmod(
		normalized_noon + float(resolved_index) * 3.0,
		24.0)
	return {
		"phase_index": resolved_index,
		"moonrise_hour": fposmod(transit_hour - 6.0, 24.0),
		"moon_transit_hour": transit_hour,
		"moonset_hour": fposmod(transit_hour + 6.0, 24.0),
	}


func _load_document() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		push_warning("[MoonCycle] Missing config: %s" % CONFIG_PATH)
		return
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(CONFIG_PATH))
	if parsed is Dictionary:
		document = parsed
	else:
		push_error("[MoonCycle] Invalid config: %s" % CONFIG_PATH)


func _parse_document() -> void:
	phases.clear()
	synodic_days = maxf(
		float(document.get("synodic_days", DEFAULT_SYNODIC_DAYS)),
		0.001)
	for source_value in document.get("phases", []):
		if not source_value is Dictionary:
			continue
		var source: Dictionary = source_value
		var phase := source.duplicate(true)
		phase["id"] = str(source.get("id", ""))
		phase["name"] = str(source.get("name", ""))
		if str(phase["id"]) == "":
			continue
		phases.append(phase)
	var configured_count := int(document.get("phase_count", PHASE_COUNT))
	if phases.size() != configured_count:
		push_error("[MoonCycle] Expected %d phases, got %d" % [
			configured_count,
			phases.size(),
		])
	var first_phase_id := str(document.get("day_one_phase_id", ""))
	if first_phase_id != "" \
			and str(phases[0].get("id", "")) != first_phase_id:
		push_warning("[MoonCycle] Day one phase is %s, expected %s" % [
			str(phases[0].get("id", "")),
			first_phase_id,
		])


func _phase_length_days() -> float:
	return maxf(
		synodic_days / float(maxi(phases.size(), 1)),
		0.001)


func _moon_altitude_degrees(
		hour: float,
		rise_hour: float,
		set_hour: float) -> float:
	var up_duration := fposmod(set_hour - rise_hour + 24.0, 24.0)
	if up_duration <= 0.001:
		return 0.0
	var elapsed := fposmod(hour - rise_hour + 24.0, 24.0)
	if elapsed > up_duration:
		return 0.0
	return sin(elapsed / up_duration * PI) * MAX_MOON_ALTITUDE_DEG


func _moon_screen_direction(
		hour: float,
		rise_hour: float,
		set_hour: float,
		altitude_degrees: float) -> Vector3:
	if altitude_degrees <= 0.0:
		return Vector3(0.0, 0.0, -1.0)
	var up_duration := fposmod(set_hour - rise_hour + 24.0, 24.0)
	var elapsed := fposmod(hour - rise_hour + 24.0, 24.0)
	var arc := clampf(
		elapsed / maxf(up_duration, 0.001),
		0.0,
		1.0)
	var azimuth_x := lerpf(-0.98, 0.98, arc)
	var south_component := sin(arc * PI) * 0.20
	var horizontal := Vector2(
		azimuth_x,
		south_component).normalized()
	var altitude := deg_to_rad(altitude_degrees)
	var horizontal_length := cos(altitude)
	return Vector3(
		horizontal.x * horizontal_length,
		horizontal.y * horizontal_length,
		sin(altitude)).normalized()


func _color(
		source: Dictionary,
		key: String,
		fallback: String) -> Color:
	return Color.from_string(
		str(source.get(key, fallback)),
		Color.from_string(fallback, Color.WHITE))
