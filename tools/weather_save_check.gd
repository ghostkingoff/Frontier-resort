extends Node
## Focused regression for weather runtime state save/load.
## Run: godot --headless --path . res://tools/weather_save_check.tscn

var main: Node
var spring: SpringWorldLighting
var hold_seconds := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hold-seconds="):
			hold_seconds = maxf(
				float(arg.trim_prefix("--hold-seconds=")),
				0.0)
	# 该测试会真实写盘，但始终只使用测试目录。
	SaveManager.save_dir = SaveManager._best_test_dir()
	SaveManager.read_only = false
	SaveManager.active_slot = 1
	SaveManager.wipe_test_saves()
	var packed := load("res://scenes/main.tscn") as PackedScene
	main = packed.instantiate()
	add_child(main)
	_run_roundtrip()


func _run_roundtrip() -> void:
	for _index in range(8):
		await get_tree().process_frame
	spring = main.get_node_or_null(
		"SpringWorldLighting") as SpringWorldLighting
	var failed := 0
	if spring == null:
		print("[weather-save-check] SpringWorldLighting 不存在：FAIL")
		get_tree().quit(1)
		return
	WorldWeather.clear_force_overrides()
	WorldWeather.clear_weather_events()
	GameState.day = 12
	GameState.day_changed.emit(GameState.day)
	WorldWeather.trigger_weather_event("rain", "large", 8.0)
	WorldWeather.set_weather_event_remaining_hours("rain", 5.25)
	WorldWeather.trigger_weather_event("fog", "medium", 4.0)
	WorldWeather.set_weather_event_remaining_hours("fog", 2.25)
	WorldWeather.trigger_weather_event("cloud", "large", 10.0)
	WorldWeather.set_weather_event_remaining_hours("cloud", 7.5)
	WorldWeather.trigger_weather_event("snow", "medium", 6.0)
	WorldWeather.set_weather_event_remaining_hours("snow", 1.5)
	WorldWeather._scheduled_weather_events = {
		"rain": {
			"type": "rain",
			"size": "large",
			"duration_hours": 8.0,
			"start_progress": 0.18,
			"fired": true,
		},
		"cloud": {
			"type": "cloud",
			"size": "large",
			"duration_hours": 10.0,
			"start_progress": 0.61,
			"fired": false,
		},
	}
	spring._rain_visual_strength = 0.82
	spring._rain_wetness = 0.43
	spring._rain_puddle_strength = 0.67
	spring._rain_puddle_was_raining = true
	spring._rain_puddle_linger_remaining_hours = 1.4
	spring._rain_size_id = "large"
	spring._puddle_size_id = "large"
	spring._rain_size_profile = spring._weather_size_profile(
		"rain",
		"large")
	spring._puddle_size_profile = spring._weather_size_profile(
		"puddle",
		"large")
	spring._snow_visual_strength = 0.58
	spring._snow_cover_amount = 0.64
	spring._snow_slush_amount = 0.37
	spring._snow_size_id = "medium"
	spring._snow_fall_profile = spring._weather_size_profile(
		"snow_fall",
		"medium")
	spring._snow_ground_profile = spring._weather_size_profile(
		"snow_ground",
		"medium")
	WindField.set_level(2)
	WindField.gust_multiplier = 1.12
	WindField._wind_time_seconds = 321.0
	GameClock.paused = true
	var saved_ok := SaveManager.save_game(1)
	var data := SaveManager.load_game(1)
	var weather_saved: Variant = data.get("weather", {})
	var world_weather_saved: Dictionary = {}
	var visual_weather_saved: Dictionary = {}
	var wind_weather_saved: Dictionary = {}
	if weather_saved is Dictionary:
		var world_value: Variant = (weather_saved as Dictionary).get(
			"world",
			{})
		var visual_value: Variant = (weather_saved as Dictionary).get(
			"visuals",
			{})
		var wind_value: Variant = (weather_saved as Dictionary).get(
			"wind",
			{})
		if world_value is Dictionary:
			world_weather_saved = world_value as Dictionary
		if visual_value is Dictionary:
			visual_weather_saved = visual_value as Dictionary
		if wind_value is Dictionary:
			wind_weather_saved = wind_value as Dictionary
	var active_saved: Dictionary = world_weather_saved.get(
		"active_weather_events",
		{})
	var scheduled_saved: Dictionary = world_weather_saved.get(
		"scheduled_weather_events",
		{})
	var rain_record: Dictionary = active_saved.get("rain", {})
	var rain_payload_has_spec: bool = rain_record.has("spec")
	failed += _check(
		"写盘",
		saved_ok and data.get("version", 0) >= 3
			and not active_saved.is_empty(),
		"slot=%d version=%d active=%d" % [
			SaveManager.active_slot,
			int(data.get("version", 0)),
			active_saved.size(),
		])
	failed += _check(
		"事件只保存运行态",
		not rain_payload_has_spec
			and is_equal_approx(
				float(rain_record.get("remaining_hours", 0.0)),
				5.25),
		"spec=%s remaining=%.2f" % [
			str(rain_payload_has_spec),
			float(rain_record.get("remaining_hours", 0.0)),
		])

	WorldWeather.clear_weather_events()
	WorldWeather._scheduled_weather_events.clear()
	spring.apply_weather_visual_state({})
	SaveManager.apply_save(data)
	var rain := WorldWeather.get_active_weather_event("rain")
	var fog := WorldWeather.get_active_weather_event("fog")
	var cloud := WorldWeather.get_active_weather_event("cloud")
	var snow := WorldWeather.get_active_weather_event("snow")
	var scheduled := WorldWeather.get_scheduled_weather_events()
	var restored_schedule_rain: Dictionary = scheduled.get("rain", {})
	var restored_schedule_cloud: Dictionary = scheduled.get("cloud", {})
	failed += _check(
		"四类活动事件恢复",
		rain.get("size", "") == "large"
			and is_equal_approx(
				float(rain.get("remaining_hours", 0.0)),
				5.25)
			and is_equal_approx(
				float(fog.get("remaining_hours", 0.0)),
				2.25)
			and is_equal_approx(
				float(cloud.get("remaining_hours", 0.0)),
				7.5)
			and is_equal_approx(
				float(snow.get("remaining_hours", 0.0)),
				1.5),
		"rain=%.2f fog=%.2f cloud=%.2f snow=%.2f" % [
			float(rain.get("remaining_hours", 0.0)),
			float(fog.get("remaining_hours", 0.0)),
			float(cloud.get("remaining_hours", 0.0)),
			float(snow.get("remaining_hours", 0.0)),
		])
	failed += _check(
		"天气 spec 按当前配置重建",
		str(rain.get("spec", {}).get("id", "")) == "rain.large",
		str(rain.get("spec", {}).get("id", "")))
	failed += _check(
		"全局风与湿地面状态恢复",
		int(wind_weather_saved.get("level", -1)) == 2
			and is_equal_approx(
				float(wind_weather_saved.get("gust_multiplier", 0.0)),
				1.12)
			and is_equal_approx(
				WindField._wind_time_seconds,
				321.0)
			and is_equal_approx(spring._rain_wetness, 0.43),
		"wind=%s wetness=%.2f" % [
			JSON.stringify(wind_weather_saved),
			spring._rain_wetness,
		])
	failed += _check(
		"当天自动天气计划恢复",
		bool(restored_schedule_rain.get("fired", false))
			and is_equal_approx(
				float(restored_schedule_rain.get(
					"start_progress",
					0.0)),
				0.18)
			and not bool(restored_schedule_cloud.get(
				"fired",
				true))
			and is_equal_approx(
				float(restored_schedule_cloud.get(
					"start_progress",
					0.0)),
				0.61),
		JSON.stringify(scheduled))
	failed += _check(
		"积水 / 雨后残留 / 积雪视觉恢复",
		is_equal_approx(spring._rain_puddle_strength, 0.67)
			and spring._rain_puddle_was_raining
			and is_equal_approx(
				spring._rain_puddle_linger_remaining_hours,
				1.4)
			and spring._rain_size_id == "large"
			and spring._puddle_size_id == "large"
			and is_equal_approx(spring._snow_cover_amount, 0.64)
			and is_equal_approx(spring._snow_slush_amount, 0.37)
			and spring._snow_size_id == "medium",
		"wetness=%.2f puddle=%.2f linger=%.2f snow=%.2f slush=%.2f" % [
			spring._rain_wetness,
			spring._rain_puddle_strength,
			spring._rain_puddle_linger_remaining_hours,
			spring._snow_cover_amount,
			spring._snow_slush_amount,
		])
	failed += _check(
		"雨雪粒子可视强度即时恢复",
		is_equal_approx(spring._rain_visual_strength, 0.82)
			and is_equal_approx(spring._snow_visual_strength, 0.58),
		"rain=%.2f snow=%.2f" % [
			spring._rain_visual_strength,
			spring._snow_visual_strength,
		])
	var legacy_data := data.duplicate(true)
	legacy_data.erase("weather")
	SaveManager.apply_save(legacy_data)
	failed += _check(
		"旧存档无天气字段可继续读取",
		WorldWeather.get_active_weather_events().is_empty()
			and is_zero_approx(spring._rain_puddle_strength)
			and is_zero_approx(spring._rain_wetness)
			and is_zero_approx(spring._snow_cover_amount),
		"active=%d wetness=%.2f puddle=%.2f snow=%.2f" % [
			WorldWeather.get_active_weather_events().size(),
			spring._rain_wetness,
			spring._rain_puddle_strength,
			spring._snow_cover_amount,
		])
	# 恢复新格式存档，供后面的真实窗口截图检查。
	SaveManager.apply_save(data)
	print("[weather-save-check] result: %s (failed %d)" % [
		"PASS" if failed == 0 else "FAIL",
		failed,
	])
	if failed != 0:
		get_tree().quit(1)
		return
	if hold_seconds > 0.0:
		await _hold_restored_visuals()
	get_tree().quit(0)


func _hold_restored_visuals() -> void:
	# 截图模式只保留大雨和湿地，避免四类天气同时叠加影响画面判断。
	WorldWeather.clear_weather_event("fog")
	WorldWeather.clear_weather_event("cloud")
	WorldWeather.clear_weather_event("snow")
	var hud := main.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	var world := get_tree().get_first_node_in_group("world") as Node2D
	var camera := get_viewport().get_camera_2d()
	if world != null and camera != null:
		camera.set_process(false)
		camera.zoom = Vector2(1.6, 1.6)
		camera.position = world.cell_center(Vector2i(64, 68))
	GameClock.progress = 0.25
	GameClock.phase = GameClock.Phase.RUNNING
	GameClock.paused = false
	GameClock.cycle_length_seconds = 1000000000.0
	for _index in range(8):
		await get_tree().process_frame
	_create_marker()
	var out_dir := "res://.tmp/weather_save_check"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var ready_path := "%s/os_hold_ready.json" % out_dir
	var ready_file := FileAccess.open(ready_path, FileAccess.WRITE)
	if ready_file != null:
		ready_file.store_string(JSON.stringify({
			"pid": OS.get_process_id(),
			"rain_visual_strength": spring._rain_visual_strength,
			"rain_puddle_strength": spring._rain_puddle_strength,
			"snow_cover_amount": spring._snow_cover_amount,
		}, "\t"))
		ready_file.close()
	print("[weather-save-check] OS_HOLD_READY %s" % ready_path)
	await get_tree().create_timer(hold_seconds).timeout


func _create_marker() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 200
	add_child(layer)
	var label := Label.new()
	label.position = Vector2(18.0, 16.0)
	label.text = \
		"WEATHER SAVE / LOAD ROUNDTRIP  PASS\nRESTORED RAIN + PUDDLE  ·  PID %d" % \
			OS.get_process_id()
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.94, 0.74))
	label.add_theme_color_override(
		"font_outline_color",
		Color(0.02, 0.02, 0.04, 0.96))
	label.add_theme_constant_override("outline_size", 5)
	layer.add_child(label)


func _check(label: String, ok: bool, detail: String) -> int:
	print("[weather-save-check] %s：%s（%s）" % [
		label,
		"PASS" if ok else "FAIL",
		detail,
	])
	return 0 if ok else 1
