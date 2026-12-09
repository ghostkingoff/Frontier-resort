extends Node
## Global outdoor wind used by grass, foliage and lightweight weather effects.

signal wind_changed(
	level_index: int,
	normalized_strength: float,
	effective_multiplier: float)

const LEVEL_COUNT := 5
const DEFAULT_LEVEL_INDEX := 3
const REFERENCE_FORCE := 3.0
const WIND_TIME_WRAP_SECONDS := 3600.0

const SEASON_FORCE_RANGES := {
	"spring": Vector2i(1, 3),
	"summer": Vector2i(1, 3),
	"autumn": Vector2i(1, 3),
	"winter": Vector2i(1, 4),
}
const SEASON_SPEED_RANGES := {
	"spring": Vector2(0.8, 4.0),
	"summer": Vector2(0.8, 4.2),
	"autumn": Vector2(1.0, 4.5),
	"winter": Vector2(1.0, 5.5),
}

var level_index := DEFAULT_LEVEL_INDEX
var manual_override := false
var base_force := float(DEFAULT_LEVEL_INDEX)
var base_speed_mps := 2.5
var weather_multiplier := 0.70
var gust_multiplier := 1.0
var weather_kind := "sunny"

var direction := Vector2(0.94, 0.34).normalized()
var speed := 0.16
var gust_speed := 0.04
var wavelength_px := 460.0

var _wind_time_seconds := 0.0
var _season_id := "spring"
var _day := 1
var _gust_target := 1.0
var _gust_timer_hours := 0.0
var _weather_gust_min := 0.90
var _weather_gust_max := 1.10
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_process(true)
	if not GameClock.time_skipped.is_connected(advance_game_hours):
		GameClock.time_skipped.connect(advance_game_hours)
	_refresh_weather_state()


func _process(delta: float) -> void:
	_refresh_weather_state()
	_advance_gust(delta)
	advance_time(delta)


func begin_day_plan(plan_day: int, season_id: String) -> void:
	_day = plan_day
	_season_id = _normalized_season(season_id)
	manual_override = false
	var force_range := SEASON_FORCE_RANGES.get(
		_season_id,
		SEASON_FORCE_RANGES["spring"]) as Vector2i
	var speed_range := SEASON_SPEED_RANGES.get(
		_season_id,
		SEASON_SPEED_RANGES["spring"]) as Vector2
	_rng.seed = _stable_seed(
		"wind-plan:%s:%d" % [_season_id, _day])
	base_force = float(_rng.randi_range(
		force_range.x,
		force_range.y))
	base_speed_mps = _rng.randf_range(
		speed_range.x,
		speed_range.y)
	level_index = clampi(roundi(base_force), 0, LEVEL_COUNT - 1)
	_gust_timer_hours = 0.0
	_emit_changed()


func set_level(index: int) -> void:
	var next_level := clampi(index, 0, LEVEL_COUNT - 1)
	var changed := next_level != level_index or not manual_override
	manual_override = true
	level_index = next_level
	base_force = float(level_index)
	var force_ratio := float(level_index) / float(LEVEL_COUNT - 1)
	base_speed_mps = lerpf(0.2, 5.5, force_ratio)
	if changed:
		_emit_changed()


func set_normalized_strength(value: float) -> void:
	set_level(roundi(clampf(value, 0.0, 1.0) * float(LEVEL_COUNT - 1)))


func reset_manual_override() -> void:
	if not manual_override:
		return
	begin_day_plan(_day, _season_id)


func normalized_strength() -> float:
	return float(level_index) / float(LEVEL_COUNT - 1)


func effective_force() -> float:
	return clampf(
		base_force * weather_multiplier * gust_multiplier,
		0.0,
		6.0)


func effective_speed_mps() -> float:
	return clampf(
		base_speed_mps * weather_multiplier * gust_multiplier,
		0.0,
		20.0)


func effective_multiplier() -> float:
	return effective_force() / REFERENCE_FORCE


func set_season(season_id: String) -> void:
	var next_season := _normalized_season(season_id)
	if next_season == _season_id:
		return
	_season_id = next_season
	_emit_changed()


func season_id() -> String:
	return _season_id


func is_winter() -> bool:
	return _season_id == "winter"


func is_active() -> bool:
	return effective_force() > 0.001


func wind_time_seconds() -> float:
	return _wind_time_seconds


func cloud_motion_multiplier() -> float:
	return 0.30 + effective_force() * 0.30


func rain_slant() -> float:
	return clampf(0.04 + effective_force() * 0.045, 0.04, 0.30)


func snow_wind_speed_px() -> float:
	return 8.0 + effective_force() * 7.0


func fog_drift_multiplier() -> float:
	return 0.20 + effective_force() * 0.25


func fog_evaporation_multiplier() -> float:
	return 0.70 + effective_force() * 0.30


func wet_dry_multiplier() -> float:
	return 1.0 + effective_force() * 0.16


func snow_melt_multiplier() -> float:
	return 1.0 + effective_force() * 0.10


func advance_time(delta: float) -> void:
	if not is_active() or GameClock.paused \
			or GameClock.phase == GameClock.Phase.SETTLEMENT:
		return
	_advance_time_seconds(maxf(delta, 0.0) * GameClock.time_scale())


func advance_game_hours(game_hours: float) -> void:
	_advance_time_seconds(
		maxf(game_hours, 0.0)
			* GameClock.cycle_length_seconds / 24.0)


func snapshot() -> Dictionary:
	return {
		"level": level_index,
		"manual_override": manual_override,
		"base_force": base_force,
		"base_speed_mps": base_speed_mps,
		"weather_multiplier": weather_multiplier,
		"gust_multiplier": gust_multiplier,
		"effective_force": effective_force(),
		"effective_speed_mps": effective_speed_mps(),
		"normalized": normalized_strength(),
		"multiplier": effective_multiplier(),
		"season": _season_id,
		"weather_kind": weather_kind,
		"direction": direction,
		"speed": speed,
		"gust_speed": gust_speed,
		"wavelength_px": wavelength_px,
		"time": _wind_time_seconds,
	}


func to_dict() -> Dictionary:
	return {
		"level": level_index,
		"manual_override": manual_override,
		"base_force": base_force,
		"base_speed_mps": base_speed_mps,
		"gust_multiplier": gust_multiplier,
		"gust_target": _gust_target,
		"gust_timer_hours": _gust_timer_hours,
		"time": _wind_time_seconds,
		"season": _season_id,
		"day": _day,
	}


func apply_dict(saved: Dictionary) -> void:
	_day = int(saved.get("day", _day))
	_season_id = _normalized_season(
		str(saved.get("season", _season_id)))
	level_index = clampi(
		int(saved.get("level", DEFAULT_LEVEL_INDEX)),
		0,
		LEVEL_COUNT - 1)
	manual_override = bool(saved.get("manual_override", false))
	base_force = clampf(
		float(saved.get("base_force", float(level_index))),
		0.0,
		6.0)
	base_speed_mps = clampf(
		float(saved.get("base_speed_mps", 2.5)),
		0.0,
		20.0)
	gust_multiplier = clampf(
		float(saved.get("gust_multiplier", 1.0)),
		0.5,
		1.5)
	_gust_target = clampf(
		float(saved.get("gust_target", gust_multiplier)),
		0.5,
		1.5)
	_gust_timer_hours = maxf(
		float(saved.get("gust_timer_hours", 0.0)),
		0.0)
	_wind_time_seconds = maxf(
		float(saved.get("time", 0.0)),
		0.0)
	_rng.seed = _stable_seed(
		"wind-plan:%s:%d" % [_season_id, _day])
	_refresh_weather_state()
	_emit_changed()


func _refresh_weather_state() -> void:
	var weather_state: Dictionary
	if WorldWeather != null and WorldWeather.has_method(
			"get_weather_wind_state"):
		weather_state = WorldWeather.get_weather_wind_state()
	if weather_state.is_empty():
		weather_state = {
			"kind": "sunny",
			"multiplier": 0.70,
			"gust_min": 0.90,
			"gust_max": 1.10,
		}
	weather_kind = str(weather_state.get("kind", "sunny"))
	weather_multiplier = clampf(
		float(weather_state.get("multiplier", 0.70)),
		0.0,
		2.0)
	_weather_gust_min = clampf(
		float(weather_state.get("gust_min", 0.90)),
		0.5,
		1.5)
	_weather_gust_max = maxf(
		_weather_gust_min,
		clampf(float(weather_state.get("gust_max", 1.10)), 0.5, 1.5))


func _advance_gust(delta: float) -> void:
	var game_hours := _game_hours_delta(delta)
	if game_hours <= 0.0:
		return
	_gust_timer_hours -= game_hours
	if _gust_timer_hours <= 0.0:
		_gust_timer_hours = _rng.randf_range(0.5, 1.5)
		_gust_target = _rng.randf_range(
			_weather_gust_min,
			_weather_gust_max)
	var blend := 1.0 - exp(-game_hours * 2.4)
	gust_multiplier = clampf(
		lerpf(gust_multiplier, _gust_target, blend),
		0.5,
		1.5)


func _advance_time_seconds(seconds: float) -> void:
	if not is_active() or seconds <= 0.0:
		return
	_wind_time_seconds = fposmod(
		_wind_time_seconds + seconds,
		WIND_TIME_WRAP_SECONDS)


func _game_hours_delta(delta: float) -> float:
	if GameClock.paused or GameClock.phase != GameClock.Phase.RUNNING:
		return 0.0
	return maxf(delta, 0.0) * GameClock.time_scale() * 24.0 \
		/ maxf(GameClock.cycle_length_seconds, 0.001)


func _emit_changed() -> void:
	wind_changed.emit(
		level_index,
		normalized_strength(),
		effective_multiplier())


func _normalized_season(season_id: String) -> String:
	return season_id if season_id in [
		"spring",
		"summer",
		"autumn",
		"winter",
	] else "spring"


func _stable_seed(key: String) -> int:
	var value := 2166136261
	for index in range(key.length()):
		value = value ^ key.unicode_at(index)
		value = int((value * 16777619) & 0x7fffffff)
	return value
