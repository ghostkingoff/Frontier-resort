extends Node
## Deterministic daily weather state for the spring prototype.
## Rain drives all-day visual VFX on the main map.

signal changed

const CONFIG_PATH := "res://data/lighting_v2/spring_weather.json"
const EVENT_CONFIG_PATH := "res://data/lighting_v2/weather_events.json"
const FORCE_AUTO := 0
const FORCE_ON := 1
const FORCE_OFF := -1
const AUTO_WEATHER_TYPES := ["rain", "fog", "cloud", "snow"]
const SAVE_VERSION := 2

var config: Dictionary = {}
var event_catalog: Dictionary = {}
var day := 1
var today_rain := false
var yesterday_rain := false
var fog_event := false
var cloud_event := false
var snow_event := false
var rain_chance := 0.24
var fog_chance := 0.18
var cloud_chance := 0.24
var snow_chance := 0.10
var active_weather_events: Dictionary = {}
var _scheduled_weather_events: Dictionary = {}

var _today_rain_force := FORCE_AUTO
var _yesterday_rain_force := FORCE_AUTO
var _fog_force := FORCE_AUTO
var _snow_force := FORCE_AUTO
var _planned_wind_day := -1
var _post_rain_wind_hours := 0.0
var _post_snow_wind_hours := 0.0


func _ready() -> void:
	config = _read_json(CONFIG_PATH)
	event_catalog = _read_json(EVENT_CONFIG_PATH)
	rain_chance = clampf(float(config.get("rain_chance", 0.24)), 0.0, 1.0)
	fog_chance = clampf(
		float(config.get("fog_chance", 0.18)),
		0.0,
		1.0)
	cloud_chance = clampf(
		float(config.get("cloud_chance", 0.24)),
		0.0,
		1.0)
	snow_chance = clampf(
		float(config.get("snow_chance", 0.10)),
		0.0,
		1.0)
	GameState.day_changed.connect(_on_day_changed)
	GameClock.morning_started.connect(_on_morning_started)
	GameClock.time_skipped.connect(_on_time_skipped)
	DevEvents.changed.connect(_on_dev_events_changed)
	refresh()


func _process(delta: float) -> void:
	if GameClock.paused or GameClock.phase != GameClock.Phase.RUNNING:
		return
	var cycle_seconds := maxf(GameClock.cycle_length_seconds, 0.001)
	var game_hours := delta * GameClock.time_scale() * 24.0 / cycle_seconds
	if game_hours <= 0.0:
		return
	_advance_weather_time(game_hours)


func _on_day_changed(_new_day: int) -> void:
	refresh()


func _on_morning_started() -> void:
	refresh()


func _on_dev_events_changed() -> void:
	refresh()


func _on_time_skipped(game_hours: float) -> void:
	var hours := maxf(game_hours, 0.0)
	var from_progress := GameClock.progress
	_advance_weather_time(
		hours,
		from_progress,
		from_progress + hours / 24.0)


func refresh() -> void:
	day = GameState.day
	var rain_roll := _daily_roll("rain", day)
	var effective_rain_chance := DevEvents.chance(
		"weather.rain",
		rain_chance)
	today_rain = _resolve_forced(
		_today_rain_force,
		rain_roll < effective_rain_chance)

	yesterday_rain = _rain_for_day(day - 1)
	if _yesterday_rain_force != FORCE_AUTO:
		yesterday_rain = _yesterday_rain_force == FORCE_ON

	var fog_roll := _daily_roll("fog", day)
	var effective_fog_chance := DevEvents.chance(
		"weather.fog",
		fog_chance)
	if today_rain or yesterday_rain:
		effective_fog_chance = clampf(
			effective_fog_chance * float(event_catalog.get(
				"fog_after_rain_chance_multiplier",
				1.35)),
			0.0,
			1.0)
	fog_event = fog_roll < effective_fog_chance
	fog_event = _resolve_forced(_fog_force, fog_event)
	var cloud_roll := _daily_roll("cloud", day)
	var effective_cloud_chance := DevEvents.chance(
		"weather.cloud",
		cloud_chance)
	cloud_event = cloud_roll < effective_cloud_chance
	var snow_roll := _daily_roll("snow", day)
	var effective_snow_chance := DevEvents.chance(
		"weather.snow",
		snow_chance)
	snow_event = snow_roll < effective_snow_chance
	snow_event = _resolve_forced(_snow_force, snow_event)
	if _snow_force == FORCE_AUTO \
			and not _snow_auto_allowed(SeasonCalendar.date_info(day)):
		snow_event = false
	if GameClock.progress <= 0.05:
		_rebuild_auto_weather_schedule()
	changed.emit()


func fog_strength(_at_hour: float = 0.0) -> float:
	return weather_event_visual_strength("fog")


func weather_event_envelope(type_id: String) -> float:
	var event := get_active_weather_event(type_id)
	if event.is_empty():
		return 0.0
	var duration := maxf(float(event.get("duration_hours", 0.0)), 0.001)
	var remaining := clampf(
		float(event.get("remaining_hours", 0.0)),
		0.0,
		duration)
	var elapsed := maxf(duration - remaining, 0.0)
	var spec: Dictionary = event.get("spec", {})
	var fade_in := clampf(
		float(spec.get("fade_in_hours", 0.75)),
		0.001,
		duration * 0.45)
	var fade_out := clampf(
		float(spec.get("fade_out_hours", 0.75)),
		0.001,
		duration * 0.45)
	var fade_in_weight := smoothstep(0.0, fade_in, elapsed)
	var fade_out_weight := smoothstep(0.0, fade_out, remaining)
	return minf(fade_in_weight, fade_out_weight)


func weather_event_visual_strength(type_id: String) -> float:
	var event := get_active_weather_event(type_id)
	if event.is_empty():
		return 0.0
	var spec: Dictionary = event.get("spec", {})
	return weather_event_envelope(type_id) * clampf(
		float(spec.get("intensity", 1.0)),
		0.0,
		1.0)


func set_today_rain_force(mode: int) -> void:
	_today_rain_force = _normalize_force(mode)
	refresh()


func set_yesterday_rain_force(mode: int) -> void:
	_yesterday_rain_force = _normalize_force(mode)
	refresh()


func set_fog_force(mode: int) -> void:
	_fog_force = _normalize_force(mode)
	refresh()


func set_snow_force(mode: int) -> void:
	_snow_force = _normalize_force(mode)
	refresh()


func get_today_rain_force() -> int:
	return _today_rain_force


func get_yesterday_rain_force() -> int:
	return _yesterday_rain_force


func get_fog_force() -> int:
	return _fog_force


func get_snow_force() -> int:
	return _snow_force


func clear_force_overrides() -> void:
	_today_rain_force = FORCE_AUTO
	_yesterday_rain_force = FORCE_AUTO
	_fog_force = FORCE_AUTO
	_snow_force = FORCE_AUTO
	refresh()


func weather_types() -> Array[String]:
	var types: Dictionary = event_catalog.get("types", {})
	var result: Array[String] = []
	for type_id in types.keys():
		result.append(str(type_id))
	result.sort()
	return result


func weather_sizes() -> Array[String]:
	var sizes: Dictionary = event_catalog.get("sizes", {})
	var result: Array[String] = []
	for size_id in sizes.keys():
		result.append(str(size_id))
	result.sort()
	return result


func weather_event_spec(type_id: String, size_id: String) -> Dictionary:
	var type_data: Dictionary = event_catalog.get(
		"types", {}).get(type_id, {})
	if type_data.is_empty():
		return {}
	var size_data: Variant = type_data.get(size_id, null)
	if not size_data is Dictionary:
		return {}
	var size_meta: Dictionary = event_catalog.get(
		"sizes", {}).get(size_id, {})
	var spec: Dictionary = (size_data as Dictionary).duplicate(true)
	for key in ["fade_in_hours", "fade_out_hours"]:
		if not spec.has(key) and type_data.has(key):
			spec[key] = float(type_data[key])
	spec["id"] = "%s.%s" % [type_id, size_id]
	spec["type"] = type_id
	spec["type_name"] = str(type_data.get("name", type_id))
	spec["size"] = size_id
	spec["size_name"] = str(size_meta.get("name", size_id))
	spec["rank"] = int(size_meta.get("rank", 0))
	return spec


func all_weather_event_specs() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for type_id in weather_types():
		for size_id in ["small", "medium", "large"]:
			var spec := weather_event_spec(type_id, size_id)
			if not spec.is_empty():
				result.append(spec)
	return result


func season_event_weights(
		season_id: String = "",
		type_id: String = "") -> Variant:
	if season_id == "":
		season_id = str(SeasonCalendar.current_date().get("season_id", "spring"))
	var weights: Dictionary = event_catalog.get(
		"season_event_weights", {}).get(season_id, {})
	if type_id == "":
		return weights.duplicate(true)
	return weights.get(type_id, []).duplicate()


func trigger_weather_event(
		type_id: String,
		size_id: String,
		duration_hours: float = -1.0) -> Dictionary:
	var spec := weather_event_spec(type_id, size_id)
	if spec.is_empty():
		push_warning("[WorldWeather] Unknown weather event: %s.%s" % [
			type_id,
			size_id,
		])
		return {}
	var duration := duration_hours
	if duration < 0.0:
		var range: Array = spec.get("duration_hours", [1.0, 1.0])
		if range.size() >= 2:
			duration = (float(range[0]) + float(range[1])) * 0.5
		else:
			duration = 1.0
	var event := {
		"id": spec["id"],
		"type": type_id,
		"size": size_id,
		"duration_hours": maxf(duration, 0.001),
		"remaining_hours": maxf(duration, 0.001),
		"started_day": GameState.day,
		"started_hour": GameClock.hour_of_day(),
		"spec": spec,
	}
	if type_id == "rain":
		_post_rain_wind_hours = 0.0
	elif type_id == "snow":
		_post_snow_wind_hours = 0.0
	active_weather_events[type_id] = event
	changed.emit()
	return event.duplicate(true)


func clear_weather_event(type_id: String) -> bool:
	if not active_weather_events.erase(type_id):
		return false
	changed.emit()
	return true


func clear_weather_events() -> void:
	if active_weather_events.is_empty():
		return
	active_weather_events.clear()
	changed.emit()


func set_weather_event_remaining_hours(
		type_id: String,
		remaining_hours: float) -> bool:
	if not active_weather_events.has(type_id):
		return false
	var event: Dictionary = active_weather_events[type_id]
	var duration := maxf(float(event.get("duration_hours", 0.001)), 0.001)
	event["remaining_hours"] = clampf(remaining_hours, 0.0, duration)
	if float(event["remaining_hours"]) <= 0.0:
		active_weather_events.erase(type_id)
	changed.emit()
	return true


func get_active_weather_event(type_id: String) -> Dictionary:
	return (active_weather_events.get(type_id, {}) as Dictionary).duplicate(true)


func get_active_weather_events() -> Dictionary:
	return active_weather_events.duplicate(true)


func get_scheduled_weather_events() -> Dictionary:
	return _scheduled_weather_events.duplicate(true)


func get_weather_event_effects() -> Dictionary:
	var effects := {
		"sky_energy_factor": 1.0,
		"sun_energy_factor": 1.0,
		"exposure_factor": 1.0,
		"shadow_alpha_factor": 1.0,
		"cloud_coverage": 0.0,
		"fog_density": 0.0,
		"intensity": 0.0,
	}
	for type_id in active_weather_events.keys():
		var event: Dictionary = active_weather_events[type_id]
		var spec: Dictionary = event.get("spec", {})
		var weight := weather_event_envelope(str(type_id))
		for key in [
			"sky_energy_factor",
			"sun_energy_factor",
			"exposure_factor",
			"shadow_alpha_factor",
		]:
			if spec.has(key):
				effects[key] = float(effects[key]) * lerpf(
					1.0,
					float(spec[key]),
					weight)
		for key in ["cloud_coverage", "fog_density", "intensity"]:
			if spec.has(key):
				effects[key] = maxf(
					float(effects[key]),
					float(spec[key]) * weight)
	for key in effects:
		effects[key] = float(effects[key])
	return effects


func get_weather_wind_state() -> Dictionary:
	var wind_config: Dictionary = event_catalog.get("wind_system", {})
	var result := {
		"kind": "sunny",
		"multiplier": float(wind_config.get("sunny_multiplier", 0.70)),
		"gust_min": float(wind_config.get("sunny_gust_min", 0.90)),
		"gust_max": float(wind_config.get("sunny_gust_max", 1.10)),
	}
	var strongest_active_multiplier := -1.0
	for type_id in active_weather_events.keys():
		var event: Dictionary = active_weather_events[type_id]
		var spec: Dictionary = event.get("spec", {})
		var multiplier := float(spec.get("weather_wind_multiplier", 0.0))
		if multiplier <= strongest_active_multiplier:
			continue
		strongest_active_multiplier = multiplier
		result = {
			"kind": "%s.%s" % [
				str(type_id),
				str(event.get("size", "small")),
			],
			"multiplier": multiplier,
			"gust_min": float(spec.get("gust_multiplier_min", 0.90)),
			"gust_max": float(spec.get("gust_multiplier_max", 1.10)),
		}
	if _post_rain_wind_hours > 0.0:
		var post_multiplier := float(wind_config.get(
			"post_rain_multiplier",
			0.85))
		if post_multiplier > float(result["multiplier"]):
			result = {
				"kind": "post_rain",
				"multiplier": post_multiplier,
				"gust_min": float(wind_config.get(
					"post_rain_gust_min",
					0.90)),
				"gust_max": float(wind_config.get(
					"post_rain_gust_max",
					1.10)),
			}
	if _post_snow_wind_hours > 0.0:
		var post_multiplier := float(wind_config.get(
			"post_snow_multiplier",
			0.80))
		if post_multiplier > float(result["multiplier"]):
			result = {
				"kind": "post_snow",
				"multiplier": post_multiplier,
				"gust_min": float(wind_config.get(
					"post_snow_gust_min",
					0.90)),
				"gust_max": float(wind_config.get(
					"post_snow_gust_max",
					1.10)),
			}
	return result


func _advance_weather_time(
		game_hours: float,
		from_progress: float = -1.0,
		to_progress: float = -1.0) -> void:
	var hours := maxf(game_hours, 0.0)
	if hours <= 0.0:
		return
	if from_progress < 0.0:
		from_progress = GameClock.progress - hours / 24.0
	if to_progress < 0.0:
		to_progress = from_progress + hours / 24.0
	var scheduled_starts: Array[Dictionary] = []
	for type_id in _scheduled_weather_events.keys():
		var entry: Dictionary = _scheduled_weather_events[type_id]
		if bool(entry.get("fired", false)):
			continue
		var start_progress := float(entry.get("start_progress", 0.0))
		if _progress_in_interval(start_progress, from_progress, to_progress):
			scheduled_starts.append({
				"type": str(type_id),
				"entry": entry,
				"start_progress": start_progress,
			})
	scheduled_starts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["start_progress"]) < float(b["start_progress"]))
	var expired: Array[String] = []
	var expired_remaining_before: Dictionary = {}
	_post_rain_wind_hours = maxf(_post_rain_wind_hours - hours, 0.0)
	_post_snow_wind_hours = maxf(_post_snow_wind_hours - hours, 0.0)
	for type_id in active_weather_events.keys():
		var event: Dictionary = active_weather_events[type_id]
		var remaining_before := float(event.get("remaining_hours", 0.0))
		event["remaining_hours"] = maxf(
			remaining_before - hours,
			0.0)
		if float(event["remaining_hours"]) <= 0.0:
			expired.append(str(type_id))
			expired_remaining_before[str(type_id)] = remaining_before
	for type_id in expired:
		_mark_weather_cleared(
			str(type_id),
			maxf(hours - float(expired_remaining_before.get(
				str(type_id),
				hours)), 0.0))
		active_weather_events.erase(type_id)
	for scheduled in scheduled_starts:
		var type_id := str(scheduled["type"])
		var entry: Dictionary = scheduled["entry"]
		entry["fired"] = true
		if active_weather_events.has(type_id):
			continue
		var start_progress := float(scheduled["start_progress"])
		var overshoot_hours := maxf(
			(to_progress - start_progress) * 24.0,
			0.0)
		var event := trigger_weather_event(
			type_id,
			str(entry.get("size", "small")),
			float(entry.get("duration_hours", 1.0)))
		event["remaining_hours"] = maxf(
			float(event.get("duration_hours", 0.0)) - overshoot_hours,
			0.0)
		if float(event["remaining_hours"]) <= 0.0:
			_mark_weather_cleared(type_id, overshoot_hours)
			active_weather_events.erase(type_id)
		elif active_weather_events.has(type_id):
			active_weather_events[type_id] = event
	if not expired.is_empty() or not scheduled_starts.is_empty():
		changed.emit()


func _mark_weather_cleared(
		type_id: String,
		elapsed_after_end_hours: float = 0.0) -> void:
	var wind_config: Dictionary = event_catalog.get("wind_system", {})
	if type_id == "rain":
		_post_rain_wind_hours = maxf(
			_post_rain_wind_hours,
			float(wind_config.get("post_rain_hours", 1.5))
				- maxf(elapsed_after_end_hours, 0.0))
	elif type_id == "snow":
		_post_snow_wind_hours = maxf(
			_post_snow_wind_hours,
			float(wind_config.get("post_snow_hours", 1.5))
				- maxf(elapsed_after_end_hours, 0.0))


func _progress_in_interval(
		value: float,
		from_progress: float,
		to_progress: float) -> bool:
	if to_progress <= 1.0:
		return value >= from_progress - 0.000001 \
			and value <= to_progress + 0.000001
	var wrapped := fmod(to_progress, 1.0)
	return value >= from_progress - 0.000001 \
		or value <= wrapped + 0.000001


func to_dict() -> Dictionary:
	# 只保存事件的运行参数，spec 会在读档时按当前配置重建，
	# 避免旧存档把后来调整过的天气数值覆盖回去。
	var active_save: Dictionary = {}
	for type_id in active_weather_events.keys():
		var event: Variant = active_weather_events[type_id]
		if not event is Dictionary:
			continue
		var record := _active_event_save_record(
			str(type_id),
			event as Dictionary)
		if not record.is_empty():
			active_save[str(type_id)] = record
	var scheduled_save: Dictionary = {}
	for type_id in _scheduled_weather_events.keys():
		var entry: Variant = _scheduled_weather_events[type_id]
		if not entry is Dictionary:
			continue
		var record := _scheduled_event_save_record(
			str(type_id),
			entry as Dictionary)
		if not record.is_empty():
			scheduled_save[str(type_id)] = record
	return {
		"version": SAVE_VERSION,
		"day": day,
		"today_rain": today_rain,
		"yesterday_rain": yesterday_rain,
		"fog_event": fog_event,
		"cloud_event": cloud_event,
		"snow_event": snow_event,
		"active_weather_events": active_save,
		"scheduled_weather_events": scheduled_save,
		"post_rain_wind_hours": _post_rain_wind_hours,
		"post_snow_wind_hours": _post_snow_wind_hours,
		"planned_wind_day": _planned_wind_day,
	}


func apply_dict(saved: Dictionary) -> void:
	# 先清空运行时状态，避免在标题界面反复读不同槽位时残留上一局的天气。
	active_weather_events.clear()
	_scheduled_weather_events.clear()
	_today_rain_force = FORCE_AUTO
	_yesterday_rain_force = FORCE_AUTO
	_fog_force = FORCE_AUTO
	_snow_force = FORCE_AUTO
	_post_rain_wind_hours = maxf(
		float(saved.get("post_rain_wind_hours", 0.0)),
		0.0)
	_post_snow_wind_hours = maxf(
		float(saved.get("post_snow_wind_hours", 0.0)),
		0.0)
	_planned_wind_day = int(saved.get("planned_wind_day", -1))
	var saved_day := int(saved.get("day", -1))
	var can_restore_daily_state: bool = not saved.is_empty() \
		and saved_day == GameState.day \
		and saved.has("today_rain") \
		and saved.has("yesterday_rain") \
		and saved.has("fog_event") \
		and saved.has("cloud_event") \
		and saved.has("snow_event")
	if can_restore_daily_state:
		day = saved_day
		today_rain = bool(saved.get("today_rain", false))
		yesterday_rain = bool(saved.get("yesterday_rain", false))
		fog_event = bool(saved.get("fog_event", false))
		cloud_event = bool(saved.get("cloud_event", false))
		snow_event = bool(saved.get("snow_event", false))
	else:
		# 旧存档没有天气字段时仍按当天种子生成一份合法计划。
		refresh()
	var active_saved: Variant = saved.get("active_weather_events", {})
	if active_saved is Dictionary:
		for type_id in AUTO_WEATHER_TYPES:
			var entry: Variant = (active_saved as Dictionary).get(type_id, {})
			if not entry is Dictionary:
				continue
			var restored := _restore_active_event(
				str(type_id),
				entry as Dictionary)
			if not restored.is_empty():
				active_weather_events[str(type_id)] = restored
	var scheduled_saved: Variant = saved.get(
		"scheduled_weather_events",
		{})
	if scheduled_saved is Dictionary:
		_scheduled_weather_events.clear()
		for type_id in AUTO_WEATHER_TYPES:
			var entry: Variant = (scheduled_saved as Dictionary).get(
				type_id,
				{})
			if not entry is Dictionary:
				continue
			var restored := _restore_scheduled_event(
				str(type_id),
				entry as Dictionary)
			if not restored.is_empty():
				_scheduled_weather_events[str(type_id)] = restored
	changed.emit()


func _active_event_save_record(
		type_id: String,
		event: Dictionary) -> Dictionary:
	var size_id := str(event.get("size", ""))
	if weather_event_spec(type_id, size_id).is_empty():
		return {}
	var duration := maxf(
		float(event.get("duration_hours", 0.001)),
		0.001)
	return {
		"type": type_id,
		"size": size_id,
		"duration_hours": duration,
		"remaining_hours": clampf(
			float(event.get("remaining_hours", duration)),
			0.0,
			duration),
		"started_day": int(event.get("started_day", day)),
		"started_hour": float(event.get(
			"started_hour",
			GameClock.hour_of_day())),
	}


func _scheduled_event_save_record(
		type_id: String,
		entry: Dictionary) -> Dictionary:
	var size_id := str(entry.get("size", ""))
	var spec := weather_event_spec(type_id, size_id)
	if spec.is_empty():
		return {}
	var duration_range: Array = spec.get(
		"duration_hours",
		[1.0, 1.0])
	var fallback_duration := _range_value(
		duration_range,
		0,
		1.0)
	return {
		"type": type_id,
		"size": size_id,
		"duration_hours": maxf(
			float(entry.get("duration_hours", fallback_duration)),
			0.001),
		"start_progress": clampf(
			float(entry.get("start_progress", 0.0)),
			0.0,
			1.0),
		"start_current_hour": float(entry.get(
			"start_current_hour",
			GameClock.DAY_START_HOUR
				+ float(entry.get("start_progress", 0.0)) * 24.0)),
		"fired": bool(entry.get("fired", false)),
	}


func _restore_active_event(
		type_id: String,
		saved: Dictionary) -> Dictionary:
	var size_id := str(saved.get("size", ""))
	var spec := weather_event_spec(type_id, size_id)
	if spec.is_empty():
		return {}
	var duration := maxf(
		float(saved.get("duration_hours", 0.001)),
		0.001)
	var remaining := clampf(
		float(saved.get("remaining_hours", duration)),
		0.0,
		duration)
	if remaining <= 0.0:
		return {}
	return {
		"id": spec["id"],
		"type": type_id,
		"size": size_id,
		"duration_hours": duration,
		"remaining_hours": remaining,
		"started_day": int(saved.get("started_day", day)),
		"started_hour": float(saved.get(
			"started_hour",
			GameClock.hour_of_day())),
		"spec": spec,
	}


func _restore_scheduled_event(
		type_id: String,
		saved: Dictionary) -> Dictionary:
	var size_id := str(saved.get("size", ""))
	var spec := weather_event_spec(type_id, size_id)
	if spec.is_empty():
		return {}
	var duration_range: Array = spec.get(
		"duration_hours",
		[1.0, 1.0])
	var fallback_duration := _range_value(
		duration_range,
		0,
		1.0)
	return {
		"type": type_id,
		"size": size_id,
		"duration_hours": maxf(
			float(saved.get("duration_hours", fallback_duration)),
			0.001),
		"start_progress": clampf(
			float(saved.get("start_progress", 0.0)),
			0.0,
			1.0),
		"start_current_hour": float(saved.get(
			"start_current_hour",
			GameClock.DAY_START_HOUR
				+ float(saved.get("start_progress", 0.0)) * 24.0)),
		"fired": bool(saved.get("fired", false)),
	}


func _rebuild_auto_weather_schedule() -> void:
	_scheduled_weather_events.clear()
	var date_info := SeasonCalendar.date_info(day)
	var season_id := str(date_info.get("season_id", "spring"))
	if _planned_wind_day != day:
		_planned_wind_day = day
		WindField.begin_day_plan(day, season_id)
	var rain_entry: Dictionary = {}
	if today_rain:
		rain_entry = _build_auto_event_entry("rain", season_id)
	var snow_entry: Dictionary = {}
	if snow_event and _snow_auto_allowed(date_info):
		snow_entry = _build_auto_event_entry("snow", season_id)
	if not rain_entry.is_empty() and not snow_entry.is_empty():
		var snow_priority := season_id == "winter" \
			or (season_id == "autumn" \
				and int(date_info.get("day_in_season", 0)) >= 24)
		if snow_priority:
			rain_entry.clear()
		else:
			snow_entry.clear()
	if not rain_entry.is_empty():
		_scheduled_weather_events["rain"] = rain_entry
	if not snow_entry.is_empty():
		_scheduled_weather_events["snow"] = snow_entry

	var precipitation: Dictionary = snow_entry \
		if not snow_entry.is_empty() else rain_entry
	var fog_entry: Dictionary = {}
	if fog_event and _auto_fog_allowed_by_wind():
		fog_entry = _build_auto_event_entry("fog", season_id)
		if not fog_entry.is_empty() and not precipitation.is_empty():
			var rain_end := float(precipitation.get(
				"start_current_hour",
				6.0)) + float(precipitation.get(
					"duration_hours",
					1.0))
			var rng := _weather_plan_rng("fog-after-precip")
			var fog_start := minf(
				rain_end + rng.randf_range(0.5, 2.0),
				29.5)
			fog_entry["start_current_hour"] = fog_start
			fog_entry["start_progress"] = _progress_from_current_hour(
				fog_start)
		if not fog_entry.is_empty() \
				and not snow_entry.is_empty() \
				and str(snow_entry.get("size", "")) == "large" \
				and str(fog_entry.get("size", "")) == "large":
			fog_entry = _auto_event_entry_with_size(
				"fog",
				"medium",
				float(fog_entry.get("start_current_hour", 6.0)))
	if not fog_entry.is_empty():
		_scheduled_weather_events["fog"] = fog_entry

	var cloud_entry: Dictionary = {}
	if cloud_event:
		cloud_entry = _build_auto_event_entry("cloud", season_id)
	if not precipitation.is_empty():
		var required_cloud := _required_cloud_for_precipitation(
			precipitation,
			season_id)
		cloud_entry = _merge_cloud_entries(cloud_entry, required_cloud)
	if not cloud_entry.is_empty():
		_scheduled_weather_events["cloud"] = cloud_entry
	today_rain = not rain_entry.is_empty()
	snow_event = not snow_entry.is_empty()
	fog_event = not fog_entry.is_empty()
	cloud_event = not cloud_entry.is_empty()


func _build_auto_event_entry(
		type_id: String,
		season_id: String) -> Dictionary:
	var start_hour := _auto_start_current_hour(
		type_id,
		season_id)
	if start_hour < 0.0:
		return {}
	var rng := _weather_plan_rng(type_id)
	var weights: Array = season_event_weights(season_id, type_id)
	var size_id := _weighted_event_size(weights, rng.randf())
	if size_id == "":
		return {}
	var duration_hours := -1.0
	var duration_override: Variant = event_catalog.get(
		"season_duration_overrides",
		{}).get(season_id, {}).get(type_id, {}).get(size_id, [])
	if duration_override is Array and duration_override.size() >= 2:
		var duration_rng := _weather_plan_rng(
			"%s-%s-duration-override" % [type_id, size_id])
		duration_hours = duration_rng.randf_range(
			float(duration_override[0]),
			maxf(float(duration_override[1]), float(duration_override[0])))
	return _auto_event_entry_with_size(
		type_id,
		size_id,
		start_hour,
		duration_hours)


func _auto_event_entry_with_size(
		type_id: String,
		size_id: String,
		start_hour: float,
		duration_hours: float = -1.0) -> Dictionary:
	var spec := weather_event_spec(type_id, size_id)
	if spec.is_empty():
		return {}
	var duration_range: Array = spec.get(
		"duration_hours",
		[1.0, 1.0])
	var minimum_duration := _range_value(
		duration_range,
		0,
		1.0)
	var maximum_duration := maxf(
		_range_value(duration_range, 1, minimum_duration),
		minimum_duration)
	var rng := _weather_plan_rng("%s-duration" % type_id)
	var duration := duration_hours
	if duration < 0.0:
		duration = rng.randf_range(
			minimum_duration,
			maximum_duration)
	return {
		"type": type_id,
		"size": size_id,
		"duration_hours": maxf(duration, 0.001),
		"start_current_hour": start_hour,
		"start_progress": _progress_from_current_hour(start_hour),
		"fired": false,
	}


func _auto_start_current_hour(
		type_id: String,
		season_id: String) -> float:
	var windows: Array = event_catalog.get(
		"auto_windows", {}).get(season_id, {}).get(type_id, [])
	if windows.is_empty():
		return -1.0
	var total_length := 0.0
	for window_value in windows:
		if window_value is Array and window_value.size() >= 2:
			total_length += maxf(
				float(window_value[1]) - float(window_value[0]),
				0.0)
	if total_length <= 0.0:
		return -1.0
	var rng := _weather_plan_rng("%s-window" % type_id)
	var roll := rng.randf() * total_length
	for window_value in windows:
		if not window_value is Array or window_value.size() < 2:
			continue
		var window_start := float(window_value[0])
		var window_end := float(window_value[1])
		var length := maxf(window_end - window_start, 0.0)
		if roll <= length:
			return rng.randf_range(window_start, window_end)
		roll -= length
	return float(windows[0][0])


func _snow_auto_allowed(date_info: Dictionary) -> bool:
	var season_id := str(date_info.get("season_id", "spring"))
	var day_in_season := int(date_info.get("day_in_season", 0))
	var limits: Dictionary = event_catalog.get(
		"season_snow_limits",
		{}).get(season_id, {})
	if season_id == "summer":
		return false
	if limits.has("max_day") \
			and day_in_season > int(limits["max_day"]):
		return false
	if limits.has("min_day") \
			and day_in_season < int(limits["min_day"]):
		return false
	return true


func _auto_fog_allowed_by_wind() -> bool:
	if WindField.base_force >= 4.0:
		return false
	if WindField.base_force < 3.0:
		return true
	return _weather_plan_rng("fog-wind-gate").randf() < 0.5


func _required_cloud_for_precipitation(
		precipitation: Dictionary,
		season_id: String) -> Dictionary:
	var precip_size := str(precipitation.get("size", "small"))
	var cloud_size := "medium" if precip_size == "small" else precip_size
	var lead_hours := 1.0
	var lag_hours := 0.5 if season_id == "summer" else 1.0
	var precip_start := float(precipitation.get(
		"start_current_hour",
		6.0))
	var precip_duration := float(precipitation.get(
		"duration_hours",
		1.0))
	var cloud_start := maxf(precip_start - lead_hours, 6.0)
	var cloud_duration := lead_hours + precip_duration + lag_hours
	return _auto_event_entry_with_size(
		"cloud",
		cloud_size,
		cloud_start,
		cloud_duration)


func _merge_cloud_entries(
		first: Dictionary,
		second: Dictionary) -> Dictionary:
	if first.is_empty():
		return second
	if second.is_empty():
		return first
	var first_start := float(first.get("start_current_hour", 6.0))
	var second_start := float(second.get("start_current_hour", 6.0))
	var start_hour := minf(first_start, second_start)
	var end_hour := maxf(
		first_start + float(first.get("duration_hours", 1.0)),
		second_start + float(second.get("duration_hours", 1.0)))
	var first_rank := int(weather_event_spec(
		"cloud",
		str(first.get("size", "small"))).get("rank", 1))
	var second_rank := int(weather_event_spec(
		"cloud",
		str(second.get("size", "small"))).get("rank", 1))
	var cloud_size := str(second.get(
		"size",
		"small")) if second_rank >= first_rank else str(first.get(
			"size",
			"small"))
	return _auto_event_entry_with_size(
		"cloud",
		cloud_size,
		start_hour,
		end_hour - start_hour)


func _progress_from_current_hour(current_hour: float) -> float:
	var normalized_hour := current_hour
	if normalized_hour < GameClock.DAY_START_HOUR:
		normalized_hour += 24.0
	return clampf(
		(normalized_hour - GameClock.DAY_START_HOUR) / 24.0,
		0.0,
		0.99999)


func _weather_plan_rng(kind: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = _stable_seed("auto-weather:%s" % kind, day)
	return rng


func _start_scheduled_weather_events() -> void:
	if _scheduled_weather_events.is_empty():
		return
	var progress := clampf(GameClock.progress, 0.0, 1.0)
	for type_id in AUTO_WEATHER_TYPES:
		if not _scheduled_weather_events.has(type_id):
			continue
		var entry: Dictionary = _scheduled_weather_events[type_id]
		if bool(entry.get("fired", false)):
			continue
		if progress + 0.00001 < float(entry.get("start_progress", 0.0)):
			continue
		entry["fired"] = true
		if active_weather_events.has(type_id):
			continue
		trigger_weather_event(
			str(type_id),
			str(entry.get("size", "small")),
			float(entry.get("duration_hours", 1.0)))


func _auto_weather_enabled(type_id: String) -> bool:
	match type_id:
		"rain":
			return today_rain
		"fog":
			return fog_event
		"cloud":
			return cloud_event
		"snow":
			return snow_event
	return false


func _weighted_event_size(weights: Array, roll: float) -> String:
	var sizes := ["small", "medium", "large"]
	var cumulative := 0.0
	for index in range(mini(weights.size(), sizes.size())):
		cumulative += maxf(float(weights[index]), 0.0)
		if roll <= cumulative:
			return sizes[index]
	return "small" if cumulative > 0.0 else ""


func _range_value(array: Array, index: int, fallback: float) -> float:
	if index < 0 or index >= array.size():
		return fallback
	return float(array[index])


func snapshot() -> Dictionary:
	var calendar := SeasonCalendar.date_info(day)
	return {
		"day": day,
		"year": int(calendar["year"]),
		"season_id": str(calendar["season_id"]),
		"season_name": str(calendar["season_name"]),
		"day_in_season": int(calendar["day_in_season"]),
		"day_in_year": int(calendar["day_in_year"]),
		"today_rain": today_rain,
		"yesterday_rain": yesterday_rain,
		"fog_event": fog_event,
		"cloud_event": cloud_event,
		"snow_event": snow_event,
		"fog_strength": fog_strength(GameClock.hour_of_day()),
		"rain_chance": rain_chance,
		"fog_chance": fog_chance,
		"cloud_chance": cloud_chance,
		"snow_chance": snow_chance,
		"today_rain_force": _today_rain_force,
		"yesterday_rain_force": _yesterday_rain_force,
		"fog_force": _fog_force,
		"snow_force": _snow_force,
		"active_weather_events": get_active_weather_events(),
		"scheduled_weather_events": get_scheduled_weather_events(),
		"weather_event_effects": get_weather_event_effects(),
		"wind": WindField.snapshot(),
		"post_rain_wind_hours": _post_rain_wind_hours,
		"post_snow_wind_hours": _post_snow_wind_hours,
	}


func _rain_for_day(target_day: int) -> bool:
	if target_day < 1:
		return false
	var effective := DevEvents.chance("weather.rain", rain_chance)
	return _daily_roll("rain", target_day) < effective


func _daily_roll(kind: String, target_day: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = _stable_seed(kind, target_day)
	return rng.randf()


func _stable_seed(kind: String, target_day: int) -> int:
	var key := "spring:%s:%d" % [kind, target_day]
	var value := 2166136261
	for index in range(key.length()):
		value = value ^ key.unicode_at(index)
		value = int((value * 16777619) & 0x7fffffff)
	return value


func _resolve_forced(mode: int, automatic: bool) -> bool:
	if mode == FORCE_ON:
		return true
	if mode == FORCE_OFF:
		return false
	return automatic


func _normalize_force(mode: int) -> int:
	if mode > 0:
		return FORCE_ON
	if mode < 0:
		return FORCE_OFF
	return FORCE_AUTO


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("[WorldWeather] Missing config: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}
