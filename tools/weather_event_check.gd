extends Node
## Focused regression check for weather timing, probability overrides and F10 UI.

func _ready() -> void:
	var checks: Array[String] = []
	DevEvents.reset_all()
	WorldWeather.clear_force_overrides()
	WorldWeather.clear_weather_events()
	WorldWeather.trigger_weather_event("fog", "small", 4.0)
	WorldWeather.set_weather_event_remaining_hours("fog", 4.0)
	var fade_in_start := WorldWeather.weather_event_envelope("fog")
	WorldWeather.set_weather_event_remaining_hours("fog", 3.625)
	var fade_in_mid := WorldWeather.weather_event_envelope("fog")
	WorldWeather.set_weather_event_remaining_hours("fog", 1.5)
	var fade_full := WorldWeather.weather_event_envelope("fog")
	var all_day_strength := WorldWeather.fog_strength(20.0)
	WorldWeather.set_weather_event_remaining_hours("fog", 0.375)
	var fade_out_mid := WorldWeather.weather_event_envelope("fog")
	WorldWeather.set_weather_event_remaining_hours("fog", 0.0)
	checks.append("雾事件独立淡入：%s（%.3f → %.3f → %.3f）" % [
		str(
			is_zero_approx(fade_in_start)
			and absf(fade_in_mid - 0.5) < 0.03
			and is_equal_approx(fade_full, 1.0)),
		fade_in_start,
		fade_in_mid,
		fade_full,
	])
	checks.append("雾事件淡出且不依赖清晨时段：%s（%.3f / %.3f）" % [
		str(
			absf(fade_out_mid - 0.5) < 0.03
			and WorldWeather.get_active_weather_event("fog").is_empty()
			and all_day_strength > 0.30
			and is_zero_approx(WorldWeather.fog_strength(20.0))),
		fade_out_mid,
		all_day_strength,
	])

	WorldWeather.clear_force_overrides()
	WorldWeather.set_yesterday_rain_force(0)
	DevEvents.set_chance_override("weather.rain", 0.0)
	DevEvents.set_chance_override("weather.fog", 1.0)
	DevEvents.set_chance_override("weather.cloud", 0.0)
	DevEvents.set_chance_override("weather.snow", 0.0)
	WorldWeather.refresh()
	WorldWeather.call("_rebuild_auto_weather_schedule")
	var scheduled_fog := WorldWeather.get_scheduled_weather_events()
	checks.append("雨雾云雪自动事件独立判定：%s" % [
		str(
			WorldWeather.fog_event
			and not WorldWeather.today_rain
			and not WorldWeather.cloud_event
			and scheduled_fog.has("fog")
			and not scheduled_fog.has("rain")
			and not scheduled_fog.has("cloud")
			and not scheduled_fog.has("snow"))])
	DevEvents.clear_chance_override("weather.rain")
	DevEvents.clear_chance_override("weather.fog")
	DevEvents.clear_chance_override("weather.cloud")
	DevEvents.clear_chance_override("weather.snow")
	WorldWeather.clear_force_overrides()
	var schedule_test_day := GameState.day
	DevEvents.set_chance_override("weather.rain", 1.0)
	DevEvents.set_chance_override("weather.fog", 1.0)
	DevEvents.set_chance_override("weather.cloud", 1.0)
	DevEvents.set_chance_override("weather.snow", 1.0)
	var schedule_windows_ok := true
	var cloud_sequence_ok := true
	var summer_snow_disabled := true
	var summer_rain_duration_ok := true
	for test_day in [2, 32, 62, 92]:
		GameState.day = test_day
		WorldWeather.refresh()
		WorldWeather.call("_rebuild_auto_weather_schedule")
		var schedule_test: Dictionary = \
			WorldWeather.get_scheduled_weather_events()
		var season_id := str(SeasonCalendar.date_info(test_day).get(
			"season_id",
			"spring"))
		if not schedule_test.has("cloud"):
			schedule_windows_ok = false
		if season_id == "summer" and schedule_test.has("snow"):
			summer_snow_disabled = false
		if season_id == "summer" and schedule_test.has("rain"):
			var summer_rain: Dictionary = schedule_test["rain"]
			var summer_duration := float(summer_rain.get(
				"duration_hours",
				999.0))
			summer_rain_duration_ok = summer_rain_duration_ok \
				and summer_duration >= 0.49 \
				and summer_duration <= 2.01
		var precipitation: Dictionary = schedule_test.get(
			"snow",
			schedule_test.get("rain", {}))
		for type_id in ["rain", "snow", "fog"]:
			if not schedule_test.has(type_id):
				continue
			if type_id == "fog" and not precipitation.is_empty():
				continue
			var entry: Dictionary = schedule_test[type_id]
			var start_hour := float(entry.get("start_current_hour", -1.0))
			var windows: Array = WorldWeather.event_catalog.get(
				"auto_windows",
				{}).get(season_id, {}).get(type_id, [])
			var in_window := false
			for window in windows:
				if window is Array and window.size() >= 2 \
						and start_hour >= float(window[0]) - 0.0001 \
						and start_hour <= float(window[1]) + 0.0001:
					in_window = true
					break
			schedule_windows_ok = schedule_windows_ok and in_window
		if not precipitation.is_empty() and schedule_test.has("cloud"):
			var cloud: Dictionary = schedule_test["cloud"]
			var precip_start := float(precipitation.get(
				"start_current_hour",
				6.0))
			var cloud_start := float(cloud.get(
				"start_current_hour",
				6.0))
			var precip_end := precip_start + float(precipitation.get(
				"duration_hours",
				1.0))
			var cloud_end := cloud_start + float(cloud.get(
				"duration_hours",
				1.0))
			cloud_sequence_ok = cloud_sequence_ok \
				and cloud_start <= precip_start + 0.0001 \
				and cloud_end >= precip_end - 0.0001
	GameState.day = schedule_test_day
	DevEvents.clear_chance_override("weather.rain")
	DevEvents.clear_chance_override("weather.fog")
	DevEvents.clear_chance_override("weather.cloud")
	DevEvents.clear_chance_override("weather.snow")
	WorldWeather.refresh()
	WorldWeather.call("_rebuild_auto_weather_schedule")
	checks.append("自动天气遵循季节窗口、云层前后置、夏季禁雪与短时阵雨：%s｜%s｜%s｜%s" % [
		str(schedule_windows_ok),
		str(cloud_sequence_ok),
		str(summer_snow_disabled),
		str(summer_rain_duration_ok),
	])
	WorldWeather.clear_weather_events()
	WorldWeather._scheduled_weather_events = {
		"rain": {
			"type": "rain", "size": "small",
			"duration_hours": 2.0, "start_progress": 0.0, "fired": false,
		},
		"fog": {
			"type": "fog", "size": "small",
			"duration_hours": 2.0, "start_progress": 0.0, "fired": false,
		},
		"cloud": {
			"type": "cloud", "size": "small",
			"duration_hours": 2.0, "start_progress": 0.0, "fired": false,
		},
		"snow": {
			"type": "snow", "size": "small",
			"duration_hours": 2.0, "start_progress": 0.0, "fired": false,
		},
	}
	WorldWeather.call("_start_scheduled_weather_events")
	var concurrent_events := WorldWeather.get_active_weather_events()
	checks.append("雨雾云雪自动事件可独立同时启动：%s" % [
		str(concurrent_events.has("rain")
			and concurrent_events.has("fog")
			and concurrent_events.has("cloud")
			and concurrent_events.has("snow"))])
	WorldWeather.clear_weather_events()

	checks.append("天气事件接口类型：%s" % [
		str(WorldWeather.weather_types() == [
			"cloud",
			"fog",
			"rain",
			"snow",
		])])
	checks.append("天气事件接口尺寸：%s" % [
		str(WorldWeather.weather_sizes() == [
			"large",
			"medium",
			"small",
		])])
	var event_specs: Array = WorldWeather.all_weather_event_specs()
	checks.append("雨雪云雾三级接口完整：%s（%d 项）" % [
		str(event_specs.size() == 12),
		event_specs.size(),
	])
	var wind_backup := WindField.to_dict()
	WorldWeather.clear_weather_events()
	WorldWeather.trigger_weather_event("rain", "large", 2.0)
	WorldWeather.trigger_weather_event("fog", "large", 2.0)
	WindField.set_level(3)
	WindField.gust_multiplier = 1.0
	WindField.call("_refresh_weather_state")
	var expected_force := 3.0 * 1.45
	var weather_wind_ok := is_equal_approx(
		WindField.effective_force(),
		expected_force) \
		and is_equal_approx(
			WindField.cloud_motion_multiplier(),
			0.30 + expected_force * 0.30) \
		and is_equal_approx(
			WindField.rain_slant(),
			clampf(0.04 + expected_force * 0.045, 0.04, 0.30)) \
		and is_equal_approx(
			WindField.snow_wind_speed_px(),
			8.0 + expected_force * 7.0) \
		and is_equal_approx(
			WindField.wet_dry_multiplier(),
			1.0 + expected_force * 0.16) \
		and is_equal_approx(
			WindField.snow_melt_multiplier(),
			1.0 + expected_force * 0.10)
	checks.append("天气最大风力倍率驱动有效风速与视觉系数：%s" % [
		str(weather_wind_ok),
	])
	WorldWeather.clear_weather_events()
	WorldWeather.trigger_weather_event("fog", "small", 2.0)
	WindField.set_level(3)
	WindField.gust_multiplier = 1.0
	WindField.call("_refresh_weather_state")
	var expected_fog_force := 3.0 * 0.45
	checks.append("薄雾把有效风力降到天气倍率档：%s（%.2f）" % [
		str(is_equal_approx(
			WindField.effective_force(),
			expected_fog_force)),
		WindField.effective_force(),
	])
	WorldWeather.clear_weather_events()
	WindField.set_level(0)
	WindField.begin_day_plan(40, "winter")
	var winter_plan_ok := not WindField.manual_override \
		and WindField.base_force >= 1.0 \
		and WindField.base_force <= 4.0 \
		and WindField.base_speed_mps >= 1.0 \
		and WindField.base_speed_mps <= 5.5
	checks.append("每日基础风按季节抽取且清除当天手动覆盖：%s（%.1f级 / %.1fm/s）" % [
		str(winter_plan_ok),
		WindField.base_force,
		WindField.base_speed_mps,
	])
	WorldWeather._post_rain_wind_hours = 0.0
	WorldWeather._post_snow_wind_hours = 0.0
	WorldWeather._scheduled_weather_events.clear()
	WorldWeather.trigger_weather_event("rain", "small", 1.0)
	WorldWeather.call("_advance_weather_time", 2.0, 0.0, 2.0 / 24.0)
	var skipped_post_rain_ok := \
		WorldWeather.get_active_weather_event("rain").is_empty() \
		and is_equal_approx(
			float(WorldWeather._post_rain_wind_hours),
			0.5)
	checks.append("跨时推进保留雨后风力且按结束时刻计算：%s" % [
		str(skipped_post_rain_ok),
	])
	WorldWeather._post_rain_wind_hours = 0.0
	WorldWeather._post_snow_wind_hours = 0.0
	WindField.apply_dict(wind_backup)
	var event_fades_ok := true
	for type_id in ["rain", "fog", "cloud", "snow"]:
		for size_id in ["small", "medium", "large"]:
			var spec := WorldWeather.weather_event_spec(type_id, size_id)
			if float(spec.get("fade_in_hours", 0.0)) <= 0.0 \
					or float(spec.get("fade_out_hours", 0.0)) <= 0.0:
				event_fades_ok = false
				break
		if not event_fades_ok:
			break
	checks.append("雨雾云雪事件均配置淡入淡出：%s" % [
		str(event_fades_ok)])
	var cloud_tier_specs_ok := true
	for tier in [
		["small", 0.78],
		["medium", 0.97],
		["large", 0.995],
	]:
		var tier_spec: Dictionary = WorldWeather.weather_event_spec(
			"cloud",
			str(tier[0]))
		if not is_equal_approx(
				float(tier_spec.get("cloud_coverage", 0.0)),
				float(tier[1])):
			cloud_tier_specs_ok = false
			break
	checks.append("云接口效果整体上移一档：%s" % [
		str(cloud_tier_specs_ok)])
	var rain_visible_before := WorldWeather.today_rain
	var snow_event: Dictionary = WorldWeather.trigger_weather_event(
		"snow",
		"medium",
		2.0)
	WorldWeather.set_weather_event_remaining_hours("snow", 1.0)
	var snow_effects: Dictionary = WorldWeather.get_weather_event_effects()
	var active_snow: Dictionary = WorldWeather.get_active_weather_event("snow")
	checks.append("中雪事件触发与生效参数：%s（剩余 %.2f 小时）" % [
		str(
			not snow_event.is_empty()
			and not active_snow.is_empty()
			and is_equal_approx(
				float(active_snow.get("remaining_hours", 0.0)),
				1.0)
			and float(snow_effects.get("sun_energy_factor", 1.0)) < 0.2
			and float(snow_effects.get("cloud_coverage", 0.0)) >= 0.7),
		float(active_snow.get("remaining_hours", 0.0)),
	])
	checks.append("雪事件不会改动降雨日标记：%s" % [
		str(WorldWeather.today_rain == rain_visible_before)])
	WorldWeather.clear_weather_event("snow")
	checks.append("天气事件清理接口：%s" % [
		str(WorldWeather.get_active_weather_event("snow").is_empty())])

	DevEvents.set_chance_override("visitor.lodge_priority", 0.25)
	checks.append("通用概率接管生效：%s" % [
		str(is_equal_approx(
			DevEvents.chance("visitor.lodge_priority", 0.85),
			0.25))])
	DevEvents.set_multiplier("exploration.risk_multiplier", 0.0)
	checks.append("整体倍率生效：%s" % [
		str(is_zero_approx(DevEvents.scale(
			"exploration.risk_multiplier",
			1.0)))])

	var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	var cache_world := main.get_node("World")
	var cache_source: Building = null
	for building_value in cache_world.buildings:
		var candidate := building_value as Building
		if candidate != null and candidate.interior_walk_image != null:
			cache_source = candidate
			break
	var interior_cache_shared := false
	if cache_source != null:
		var cache_source_layers: Dictionary = cache_source.data.get(
			"sprite_layers",
			{})
		var cache_probe := Building.new()
		cache_probe.layer_origin = cache_source.layer_origin
		cache_probe.footprint = cache_source.footprint
		cache_probe.call("_load_interior_walk_cells", cache_source_layers)
		interior_cache_shared = \
			cache_probe.interior_walk_image == cache_source.interior_walk_image \
			and cache_probe.interior_walk_cells == cache_source.interior_walk_cells \
			and cache_probe.interior_roam_grid == cache_source.interior_roam_grid
		cache_probe.free()
	checks.append("室内行走遮罩按素材复用：%s｜缓存条目 %d" % [
		str(interior_cache_shared),
		Building.debug_interior_nav_cache_size(),
	])
	var hud = main.get_node_or_null("HUD")
	var previous_hud_day := GameState.day
	GameState.day = 40
	GameState.day_changed.emit(GameState.day)
	checks.append("HUD 季节日期：%s" % [
		str(hud != null and hud.day_label != null
			and hud.day_label.text == "第 1 年 · 夏季 · 第 10 天"),
	])
	GameState.day = previous_hud_day
	GameState.day_changed.emit(GameState.day)
	var panel := main.get_node_or_null(
		"LightingV2DebugPanel") as LightingV2DebugPanel
	checks.append("F10 面板已接入主场景：%s" % [str(panel != null)])
	if panel != null:
		checks.append("F10 面板层级在 HUD 之上：%s" % [
			str(panel.layer > 10)])
		var key_event := InputEventKey.new()
		key_event.keycode = KEY_F10
		key_event.pressed = true
		panel._input(key_event)
		checks.append("F10 可打开面板并锁定移动键：%s" % [
			str(panel.visible and GameState.text_input_active)])
		var close_event := key_event.duplicate() as InputEventKey
		panel._input(close_event)
		checks.append("再次按 F10 可关闭并恢复移动键：%s" % [
			str(not panel.visible and not GameState.text_input_active)])
		checks.append("F10 光照调参控件已接入：%s（%d 项）" % [
			str(panel.lighting_tuning_controls.size() >= 10),
			panel.lighting_tuning_controls.size(),
		])
		var moon_lighting := main.get_node_or_null(
			"SpringWorldLighting") as SpringWorldLighting
		var moon_phase_control_ok := panel.moon_phase_option != null \
			and panel.moon_phase_option.item_count == 9 \
			and panel.moon_phase_status_label != null \
			and panel.moon_preview_button != null
		var moon_override_ok := false
		var moon_night_preview_ok := false
		var moon_auto_restore_ok := false
		if moon_lighting != null:
			var override_backup := moon_lighting.moon_phase_override_index
			var moon_day_backup := GameState.day
			var moon_progress_backup := GameClock.progress
			var moon_paused_backup := GameClock.paused
			var moon_phase_backup := GameClock.phase
			panel._on_moon_phase_selected(5)
			panel._refresh_moon_phase_status()
			moon_override_ok = moon_lighting.moon_phase_override_index == 4 \
				and panel.moon_phase_status_label.text.contains("满月") \
				and panel.moon_phase_status_label.text.contains("调试覆盖")
			var expected_preview_hour := \
				moon_lighting.moon_preview_hour_for_phase_index(4)
			WorldWeather.trigger_weather_event("fog", "small", 4.0)
			panel._on_moon_preview_pressed()
			moon_night_preview_ok = absf(
				GameClock.hour_of_day() - expected_preview_hour) < 0.02 \
				and absf(GameClock.hour_of_day() - 6.0) > 0.1 \
				and WorldWeather.get_active_weather_events().is_empty()
			panel._on_moon_phase_selected(0)
			moon_auto_restore_ok = \
				moon_lighting.moon_phase_override_index == -1
			GameState.day = moon_day_backup
			GameState.day_changed.emit(moon_day_backup)
			GameClock.progress = moon_progress_backup
			GameClock.paused = moon_paused_backup
			GameClock.phase = moon_phase_backup
			moon_lighting.set_moon_phase_override(override_backup)
			moon_phase_control_ok = moon_phase_control_ok \
				and moon_override_ok \
				and moon_night_preview_ok \
				and moon_auto_restore_ok
		checks.append(
			"F10 八相月光覆盖与夜间观察时刻：%s（控件 %s ｜ 覆盖 %s ｜ 夜间 %s ｜ 自动 %s）"
			% [
				str(moon_phase_control_ok),
				str(panel.moon_phase_option != null
					and panel.moon_phase_option.item_count == 9),
				str(moon_override_ok),
				str(moon_night_preview_ok),
				str(moon_auto_restore_ok),
			])
		checks.append("F10 云事件与三档云影调参已接入：%s（%d 项）" % [
			str(panel.cloud_event_status_label != null
				and panel.cloud_duration_spin != null
				and panel.cloud_shadow_tuning_controls.size() == 12
				and panel.cloud_shadow_tuning_output != null),
			panel.cloud_shadow_tuning_controls.size(),
		])
		var original_wind_level := WindField.level_index
		panel._on_wind_level_selected(0)
		var wind_zero_ok := is_zero_approx(WindField.base_force)
		panel._on_wind_level_selected(4)
		var wind_max_ok := is_equal_approx(WindField.base_force, 4.0)
		panel._on_wind_level_selected(original_wind_level)
		checks.append("F10 全局风五档控制已接入：%s（0 档 %s ｜ 100 档 %s）" % [
			str(panel.wind_level_option != null
				and panel.wind_level_option.item_count == 5),
			str(wind_zero_ok),
			str(wind_max_ok),
		])
		checks.append("F10 雨雾云雪独立事件与自动概率接口已接入：%s" % [
			str(panel.rain_event_status_label != null
				and panel.fog_event_status_label != null
				and panel.snow_event_status_label != null
				and panel.rain_duration_spin != null
				and panel.fog_duration_spin != null
				and panel.snow_duration_spin != null
				and panel.chance_controls.has("weather.rain")
				and panel.chance_controls.has("weather.fog")
				and panel.chance_controls.has("weather.cloud")
				and panel.chance_controls.has("weather.snow"))])
		panel._on_trigger_weather_event(
			"rain",
			"small",
			panel.rain_duration_spin)
		panel._on_trigger_weather_event(
			"fog",
			"small",
			panel.fog_duration_spin)
		panel._on_trigger_weather_event(
			"snow",
			"small",
			panel.snow_duration_spin)
		var f10_events := WorldWeather.get_active_weather_events()
		checks.append("F10 可独立同时触发雨雾雪事件：%s" % [
			str(f10_events.has("rain")
				and f10_events.has("fog")
				and f10_events.has("snow"))])
		panel._on_clear_weather_event("rain")
		panel._on_clear_weather_event("fog")
		panel._on_clear_weather_event("snow")
		var day_control_original := GameState.day
		panel.day_spin.value = 64.0
		panel._on_apply_day()
		var day_control_ok: bool = GameState.day == 64 \
			and panel.day_spin.value == 64.0 \
			and SeasonCalendar.format_date(GameState.day) \
				== "第 1 年 · 秋季 · 第 4 天"
		panel._apply_game_day(float(day_control_original))
		checks.append("F10 日期跳转：%s" % [str(day_control_ok)])
		var preview_day := GameState.day
		GameState.day = 40
		GameState.day_changed.emit(GameState.day)
		panel._refresh_all()
		var expected_sunrise: bool = (
			str(SeasonCalendar.current_date().get("season_id", "")) == "summer"
			and float(panel._lighting_preview_hour("sunrise")) < 6.1
		)
		var preview_buttons_ok: bool = (
			expected_sunrise
			and panel.lighting_preview_buttons.size() == 8
			and panel.lighting_preview_buttons[1].text.contains("日出")
			and panel.lighting_preview_buttons[3].text.contains("正午"))
		GameState.day = preview_day
		GameState.day_changed.emit(GameState.day)
		panel._refresh_all()
		checks.append("F10 太阳预览随季节更新：%s" % [
			str(preview_buttons_ok)])
		panel._on_print_lighting_tuning()
		var tuning_doc: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(
				"res://.tmp/lighting_tuning.json"))
		var tuning_ok: bool = tuning_doc is Dictionary \
			and tuning_doc.get("settings", {}) is Dictionary \
			and tuning_doc["settings"].size() >= 10 \
			and tuning_doc.get("derived", {}) is Dictionary
		checks.append("光照参数打印并写入 .tmp/lighting_tuning.json：%s" % [
			str(tuning_ok)])
		panel._on_print_cloud_shadow_tuning()
		var cloud_tuning_doc: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(
				"res://.tmp/cloud_shadow_tuning.json"))
		var default_cloud_tuning: Dictionary = {}
		if cloud_tuning_doc is Dictionary:
			default_cloud_tuning = cloud_tuning_doc.get("settings", {})
		var cloud_tuning_print_ok: bool = cloud_tuning_doc is Dictionary \
			and cloud_tuning_doc.get("settings", {}) is Dictionary \
			and cloud_tuning_doc["settings"].size() == 12 \
			and cloud_tuning_doc.get("effective", {}) is Dictionary \
			and is_equal_approx(
				float(default_cloud_tuning.get("small_coverage", 0.0)),
				0.78) \
			and is_equal_approx(
				float(default_cloud_tuning.get("medium_coverage", 0.0)),
				0.97) \
			and is_equal_approx(
				float(default_cloud_tuning.get("large_coverage", 0.0)),
				0.995) \
			and is_equal_approx(
				float(default_cloud_tuning.get("large_hole_size", 0.0)),
				3.0) \
			and is_equal_approx(
				float(default_cloud_tuning.get("large_hole_amount", 0.0)),
				1.0) \
			and is_equal_approx(
				float(default_cloud_tuning.get("god_ray_energy", 0.0)),
				1.0)
		checks.append("云影参数打印并写入 .tmp/cloud_shadow_tuning.json：%s" % [
			str(cloud_tuning_print_ok)])
		var spring_lighting: SpringWorldLighting = main.get_node_or_null(
			"SpringWorldLighting") as SpringWorldLighting
		var player: Node2D = main.get_node("World").player_avatar as Node2D
		if spring_lighting != null and player != null:
			spring_lighting.set_player_surface_map_disabled("normal", true)
			spring_lighting.set_player_surface_map_disabled("specular", true)
			spring_lighting.set_player_surface_map_disabled("occlusion", true)
			var normal_texture := player.surface_material.get_shader_parameter(
				"normal_texture") as Texture2D
			var specular_texture := player.surface_material.get_shader_parameter(
				"specular_texture") as Texture2D
			var occlusion_texture := player.surface_material.get_shader_parameter(
				"occlusion_texture") as Texture2D
			var maps_disabled_ok := false
			if normal_texture != null and specular_texture != null \
					and occlusion_texture != null:
				var normal_image := normal_texture.get_image()
				var specular_image := specular_texture.get_image()
				var occlusion_image := occlusion_texture.get_image()
				var neutral_normal := normal_image.get_pixel(0, 0)
				maps_disabled_ok = (
					absf(neutral_normal.r - 0.5) <= 0.01
					and absf(neutral_normal.g - 0.5) <= 0.01
					and neutral_normal.b >= 0.999
					and specular_image.get_pixel(0, 0).r <= 0.001
					and occlusion_image.get_pixel(0, 0).r >= 0.999
				)
			spring_lighting.reset_player_surface_map_disables()
			checks.append("F10 角色法线 / Specular / Occlusion 独立 A/B：%s" % [
				str(maps_disabled_ok)])
			spring_lighting.set_player_smooth_normal_enabled(true)
			var smooth_normal_texture := player.surface_material.get_shader_parameter(
				"normal_texture") as Texture2D
			var smooth_normal_ok := smooth_normal_texture != null \
				and smooth_normal_texture.resource_path.ends_with("_n_smooth.png")
			spring_lighting.reset_player_surface_map_disables()
			checks.append("F10 角色平滑法线 A/B：%s" % [
				str(smooth_normal_ok)])
			spring_lighting.reset_player_surface_map_disables()
			var shared_atlas_uv_default_ok := bool(
				player.surface_material.get_shader_parameter(
					"use_shared_atlas_uv"))
			spring_lighting.set_player_shared_atlas_uv(false)
			var shared_atlas_uv_toggle_ok := not bool(
				player.surface_material.get_shader_parameter(
					"use_shared_atlas_uv"))
			spring_lighting.reset_player_surface_map_disables()
			var shared_atlas_uv_ok := shared_atlas_uv_default_ok \
				and shared_atlas_uv_toggle_ok
			checks.append("F10 角色共享图集 UV A/B：%s" % [
				str(shared_atlas_uv_ok)])
			var walk_normal_texture := load(
				"res://art/characters/player/star2a/walk_n.png") as Texture2D
			var walk_normal_is_per_frame := false
			if walk_normal_texture != null:
				var walk_normal_image := walk_normal_texture.get_image()
				var frame_width := maxi(walk_normal_image.get_width() / 4, 1)
				var frame_height := maxi(walk_normal_image.get_height() / 4, 1)
				walk_normal_is_per_frame = true
				for direction in range(4):
					var first_frame := walk_normal_image.get_region(Rect2i(
						direction * frame_width,
						0,
						frame_width,
						frame_height)).get_data()
					var direction_has_variation := false
					for step in range(1, 4):
						var frame_data := walk_normal_image.get_region(Rect2i(
							direction * frame_width,
							step * frame_height,
							frame_width,
							frame_height)).get_data()
						if frame_data != first_frame:
							direction_has_variation = true
					if not direction_has_variation:
						walk_normal_is_per_frame = false
			checks.append("角色法线按每个序列帧导入：%s" % [
				str(walk_normal_is_per_frame)])
			var proxy_ok: bool = spring_lighting.rig != null \
				and spring_lighting.rig.player_proxy_resource_path.ends_with(
					"shadow_proxy.glb") \
				and spring_lighting.rig.player_proxies.size() >= 1 \
				and spring_lighting.rig.player_contact_proxy != null
			if proxy_ok:
				var proxy_root: Node3D = spring_lighting.rig.player_proxies[0]
				proxy_ok = proxy_root.find_children(
					"*",
					"MeshInstance3D",
					true,
					false).size() > 0
				var yaw_values: Dictionary = {}
				for facing in range(4):
					spring_lighting.rig.set_player_facing(facing)
					yaw_values[snappedf(
						proxy_root.rotation.y,
						0.001)] = true
				proxy_ok = proxy_ok and yaw_values.size() == 4
				spring_lighting.rig.set_player_facing(
					int(player.get("_facing")))
			var player_sun_viewport: SubViewport = null
			if spring_lighting.rig != null:
				player_sun_viewport = spring_lighting.rig.player_sun_pass.get(
					"viewport") as SubViewport
			proxy_ok = proxy_ok and player_sun_viewport != null \
				and player_sun_viewport.render_target_update_mode \
					== SubViewport.UPDATE_ALWAYS
			var player_sun_texture := spring_lighting.rig.get_player_sun_texture()
			var ground_material_ok := false
			if player_sun_texture != null:
				for material in spring_lighting.ground_materials:
					if material.get_shader_parameter(
							"player_sun_shadow_texture") == player_sun_texture:
						ground_material_ok = true
						break
			proxy_ok = proxy_ok and player_sun_texture != null \
				and ground_material_ok
			checks.append("角色 3D 代理、独立太阳通道与四向旋转：%s" % [
				str(proxy_ok)])

	var proxy_specs := {
		"lodge_ordinary": {
			"footprint": Vector2(146.0, 98.09375),
			"size": Vector3(146.0, 82.0, 98.0938),
		},
		"shop_general": {
			"footprint": Vector2(176.0, 118.25),
			"size": Vector3(176.0, 119.0, 118.25),
		},
		"shop_small": {
			"footprint": Vector2(192.0, 128.0),
			"size": Vector3(192.0, 90.0, 128.0),
		},
	}
	var building_proxy_specs_ok := true
	for asset_id in proxy_specs:
		var proxy_path := \
			"res://art/characters/buildings/%s/shadow_proxy.json" % asset_id
		var proxy_doc: Variant = JSON.parse_string(
			FileAccess.get_file_as_string(proxy_path))
		if proxy_doc is not Dictionary:
			building_proxy_specs_ok = false
			break
		var footprint: Array = proxy_doc.get("footprint_px", [])
		var size: Array = proxy_doc.get("size_px", [])
		var pivot: Array = proxy_doc.get("pivot_px", [])
		var expected: Dictionary = proxy_specs[asset_id]
		var expected_footprint: Vector2 = expected["footprint"]
		var expected_size: Vector3 = expected["size"]
		var packed := load(
			"res://art/characters/buildings/%s/shadow_proxy.glb"
				% asset_id) as PackedScene
		var actual_size := Vector3.ZERO
		var actual_ground_y := INF
		if packed != null:
			var proxy_node := packed.instantiate() as Node3D
			if proxy_node != null:
				var proxy_bounds: AABB = main.get_node(
					"SpringWorldLighting").rig.call(
						"_mesh_bounds_under", proxy_node)
				actual_size = proxy_bounds.size
				actual_ground_y = proxy_bounds.position.y
				proxy_node.free()
		if not is_equal_approx(
				float(proxy_doc.get("uniform_scale", 0.0)),
				32.0) \
				or footprint.size() != 2 or size.size() != 3 \
				or pivot.size() != 3 \
				or not Vector2(
					float(footprint[0]),
					float(footprint[1])).is_equal_approx(
						expected_footprint) \
				or not Vector3(
					float(size[0]),
					float(size[2]),
					float(size[1])).is_equal_approx(
						expected_size) \
				or not Vector3(
					float(pivot[0]),
					float(pivot[1]),
					float(pivot[2])).is_zero_approx() \
				or not actual_size.is_equal_approx(expected_size) \
				or not is_zero_approx(actual_ground_y):
			building_proxy_specs_ok = false
			break
	checks.append("建筑 3D 代理使用真实包络与统一 32× 缩放：%s" % [
		str(building_proxy_specs_ok)])

	var spring := main.get_node_or_null("SpringWorldLighting")
	if spring != null:
		var seasonal_profile: Dictionary = \
			spring.season_light_profile.current_profile()
		var sunrise_hour := float(seasonal_profile["sunrise_hour"])
		var solar_noon_hour := float(seasonal_profile["solar_noon_hour"])
		var sunset_hour := float(seasonal_profile["sunset_hour"])
		var morning_hour := _profile_phase_center(
			seasonal_profile, "morning")
		var evening_hour := _profile_phase_center(
			seasonal_profile, "afternoon")
		spring._rain_wetness = 1.0
		WorldWeather.clear_weather_event("rain")
		WorldWeather.trigger_weather_event("rain", "large", 4.0)
		spring._rain_puddle_strength = 0.0
		spring._rain_puddle_was_raining = false
		spring._rain_puddle_linger_remaining_hours = 0.0
		WorldWeather.set_weather_event_remaining_hours("rain", 3.5)
		spring._update_rain_puddle_strength(0.0)
		var rain_puddle_delay_ok := is_zero_approx(
			float(spring._rain_puddle_strength))
		WorldWeather.set_weather_event_remaining_hours("rain", 1.5)
		spring._rain_visual_strength = 0.0
		spring._update_rain_visual_strength(1.0)
		var rain_state: Dictionary = spring._rain_adjusted_light_state(
			spring._sample_light_state(solar_noon_hour))
		var rain_sun: Vector3 = spring._sun_to_screen_direction(
			solar_noon_hour)
		spring._update_rain(
			solar_noon_hour,
			0.5,
			rain_state,
			rain_sun)
		spring._update_surface_parameters(
			rain_state,
			rain_sun,
			spring._update_lamp_state(solar_noon_hour),
			0.0,
			solar_noon_hour,
			true)
		var rain_ground_ok := true
		var expected_rain_slant := WindField.rain_slant() * 1.18
		for material in spring.ground_materials:
			var rain_material := material as ShaderMaterial
			var rain_material_ok := rain_material != null
			if rain_material_ok:
				var rain_noise := rain_material.get_shader_parameter(
					"rain_noise_texture") as Texture2D
				rain_material_ok = \
					rain_noise != null \
					and rain_noise.resource_path.ends_with(
						"water_channel_runtime/puddle_shape_noise.png") \
					and rain_material.get_shader_parameter(
						"water_reflection_texture") != null \
					and float(rain_material.get_shader_parameter(
						"rain_intensity")) >= 0.99 \
					and float(rain_material.get_shader_parameter(
						"rain_puddle_intensity")) >= 0.99 \
					and float(rain_material.get_shader_parameter(
						"rain_puddle_threshold")) > 0.0 \
					and float(rain_material.get_shader_parameter(
						"rain_puddle_edge_softness")) > 0.0 \
					and float(rain_material.get_shader_parameter(
						"rain_puddle_depth_softness")) > 0.0 \
					and float(rain_material.get_shader_parameter(
						"rain_puddle_scale_px")) >= 300.0 \
					and absf(float(rain_material.get_shader_parameter(
						"rain_puddle_y_compression")) - 1.951633) \
						<= 0.0001
			if not rain_material_ok:
				rain_ground_ok = false
				break
		var rain_overlay_ok: bool = spring.rain_layer != null \
			and spring.rain_layer.layer == 3 \
			and spring.rain_layer.visible \
			and spring.rain_material.shader != null \
			and spring.rain_material.shader.resource_path.ends_with(
				"spring_rain.gdshader") \
			and float(spring.rain_material.get_shader_parameter(
				"rain_intensity")) >= 0.99 \
			and absf(float(spring.rain_material.get_shader_parameter(
				"rain_slant")) - expected_rain_slant) <= 0.0001 \
			and float(spring.rain_material.get_shader_parameter(
				"rain_density")) <= 0.46 \
			and spring.rain_particles.amount <= 180
		var rain_reflection_ok: bool = \
			spring.rain_reflection_viewport != null \
			and spring.rain_reflection_proxy_root != null \
			and spring.rain_reflection_proxy_root.y_sort_enabled \
			and spring.rain_reflection_proxy_root.get_child_count() > 0 \
			and spring.rain_reflection_entries.size() > 0 \
			and spring.rain_reflection_owner_proxies.size() > 0 \
			and spring.rain_reflection_viewport.render_target_update_mode \
				== SubViewport.UPDATE_ONCE \
			and spring.rain_reflection_sky_material != null
		var adaptive_rain_viewport_ok := false
		if rain_reflection_ok:
			spring._update_rain(
				solar_noon_hour,
				0.01,
				rain_state,
				rain_sun)
			var skipped_frame: bool = \
				spring.rain_reflection_viewport.render_target_update_mode \
					== SubViewport.UPDATE_DISABLED
			spring._update_rain(
				solar_noon_hour,
				0.05,
				rain_state,
				rain_sun)
			var resumed_frame: bool = \
				spring.rain_reflection_viewport.render_target_update_mode \
					== SubViewport.UPDATE_ONCE
			adaptive_rain_viewport_ok = skipped_frame and resumed_frame
		var mirrored_clone_found := false
		var owner_proxy_ok := true
		for entry in spring.rain_reflection_entries.values():
			var clone := entry.get("clone") as Sprite2D
			var owner_proxy := entry.get("owner_proxy") as Node2D
			if clone == null or owner_proxy == null \
					or clone.get_parent() != owner_proxy:
				owner_proxy_ok = false
			if clone != null and clone.global_transform.y.y < -0.001:
				mirrored_clone_found = true
		rain_reflection_ok = rain_reflection_ok \
			and mirrored_clone_found and owner_proxy_ok
		var reflection_lamp := Building.new()
		reflection_lamp.data = DataRegistry.get_building("street_lamp")
		var lamp_footprint: Array = reflection_lamp.data.get(
			"footprint",
			[1, 1])
		reflection_lamp.footprint = Vector2i(
			int(lamp_footprint[0]),
			int(lamp_footprint[1]))
		var reflection_lodge := Building.new()
		reflection_lodge.data = DataRegistry.get_building("lodge_ordinary")
		var lodge_footprint: Array = reflection_lodge.data.get(
			"footprint",
			[4, 4])
		reflection_lodge.footprint = Vector2i(
			int(lodge_footprint[0]),
			int(lodge_footprint[1]))
		var building_pivots_ok := true
		var lamp_pivot_y := -1.0
		var lodge_pivot_y := -1.0
		if building_pivots_ok:
			var lamp_pivot: Vector2 = \
				spring._rain_reflection_building_pivot_offset(
					reflection_lamp)
			var lodge_pivot: Vector2 = \
				spring._rain_reflection_building_pivot_offset(
					reflection_lodge)
			lamp_pivot_y = lamp_pivot.y
			lodge_pivot_y = lodge_pivot.y
			building_pivots_ok = lamp_pivot.y < 24.0 \
				and lodge_pivot.y > 110.0
		reflection_lamp.free()
		reflection_lodge.free()
		checks.append("粒子雨与倒影视口：%s｜噪波积水：%s｜地面专用：%s" % [
			str(rain_reflection_ok),
			str(rain_overlay_ok),
			str(rain_ground_ok),
		])
		checks.append("雨天倒影视口按 30/60 Hz 自适应刷新：%s" % [
			str(adaptive_rain_viewport_ok),
		])
		checks.append("积水延迟形成：%s" % [
			str(rain_puddle_delay_ok),
		])
		checks.append("建筑倒影按各自素材脚点对齐：%s（路灯 %.1f / 度假屋 %.1f）" % [
			str(building_pivots_ok),
			lamp_pivot_y,
			lodge_pivot_y,
		])
		checks.append("雨滴涟漪视口与粒子系统已移除：%s" % [
			str(not spring.has_method("_create_rain_ripple_viewport")
				and not spring.has_method("_make_rain_ring_texture"))])
		var layout_a: Vector2 = spring._rain_puddle_layout_offset_for_day(15)
		var layout_b: Vector2 = spring._rain_puddle_layout_offset_for_day(16)
		checks.append("雨天水坑布局按日期换图：%s" % [
			str(not layout_a.is_equal_approx(layout_b))])
		var day_rain_opacity := float(
			spring.rain_material.get_shader_parameter("rain_opacity"))
		var day_rain_particle_alpha: float = \
			spring.rain_particles.modulate.a
		var rain_reference: Vector2 = \
			spring.camera.get_screen_center_position()
		var local_rain_lamp_state := {
			"lights": [{
				"position": rain_reference,
				"height": 44.0,
				"range": 128.0,
				"attenuation_range": 128.0,
				"attenuation_power": 2.0,
				"attenuation_curve": 0.0,
				"ground_ellipse_aspect": 1.0,
				"color": Color("#ffd36a"),
				"energy": 1.0,
			}],
			"shadow_count": 0,
		}
		spring._update_rain(
			solar_noon_hour,
			0.0,
			rain_state,
			rain_sun,
			local_rain_lamp_state)
		var local_rain_opacity := float(
			spring.rain_material.get_shader_parameter("rain_opacity"))
		var local_rain_particle_alpha: float = \
			spring.rain_particles.modulate.a
		checks.append("雨滴受局部灯光提高亮度与透明度：%s（%.3f→%.3f / %.3f→%.3f）" % [
			str(
				int(spring.rain_material.get_shader_parameter(
					"local_light_count")) == 1
				and local_rain_opacity > day_rain_opacity + 0.01
				and local_rain_particle_alpha > day_rain_particle_alpha + 0.01),
			day_rain_opacity,
			local_rain_opacity,
			day_rain_particle_alpha,
			local_rain_particle_alpha,
		])
		var night_rain_state: Dictionary = spring._rain_adjusted_light_state(
			spring._sample_light_state(22.0))
		spring._update_rain(
			22.0,
			0.0,
			night_rain_state,
			spring._sun_to_screen_direction(22.0))
		var night_rain_opacity := float(
			spring.rain_material.get_shader_parameter("rain_opacity"))
		checks.append("夜间雨丝自动变暗：%s（%.3f → %.3f）" % [
			str(night_rain_opacity < day_rain_opacity * 0.55),
			day_rain_opacity,
			night_rain_opacity,
		])
		WorldWeather.clear_weather_event("rain")
		spring._update_rain_visual_strength(1.0)
		spring._update_surface_parameters(
			spring._sample_light_state(solar_noon_hour),
			rain_sun,
			spring._update_lamp_state(solar_noon_hour),
			0.0,
			solar_noon_hour,
			true)
		spring._update_rain(
			solar_noon_hour,
			0.5,
			spring._sample_light_state(solar_noon_hour),
			rain_sun)
		var puddle_ground_material := \
			spring.ground_materials[0] as ShaderMaterial
		var rain_shutdown_ok: bool = (
			not spring.rain_layer.visible
			and spring.rain_reflection_viewport.render_target_update_mode \
				in [SubViewport.UPDATE_ONCE, SubViewport.UPDATE_DISABLED]
			and spring._rain_puddle_strength > 0.99
			and float(puddle_ground_material.get_shader_parameter(
				"rain_puddle_intensity")) > 0.99
			and float(puddle_ground_material.get_shader_parameter(
				"rain_wetness")) > 0.9)
		checks.append("雨停后雨幕停止、积水及倒影保留：%s" % [
			str(rain_shutdown_ok)])
		var large_puddle_profile: Dictionary = spring._weather_size_profile(
			"puddle",
			"large")
		var large_puddle_linger := \
			float(WorldWeather.config.get("rain_puddle_linger_hours", 3.0)) \
			* float(large_puddle_profile.get("linger_scale", 1.0))
		var large_puddle_dry := \
			float(WorldWeather.config.get("rain_puddle_dry_hours", 1.5)) \
			* float(large_puddle_profile.get("dry_scale", 1.0))
		spring._update_rain_puddle_strength(large_puddle_linger + 0.01)
		var puddle_after_linger_ok: bool = \
			spring._rain_puddle_strength > 0.99
		spring._update_rain_puddle_strength(large_puddle_dry + 0.01)
		spring._update_rain(
			solar_noon_hour,
			0.5,
			spring._sample_light_state(solar_noon_hour),
			rain_sun)
		var puddle_dried_ok: bool = \
			is_zero_approx(float(spring._rain_puddle_strength)) \
			and spring.rain_reflection_viewport.render_target_update_mode \
				== SubViewport.UPDATE_DISABLED
		checks.append("积水保留一段时间后消退：%s｜%s" % [
			str(puddle_after_linger_ok),
			str(puddle_dried_ok),
		])
		spring._update_rain_visual_strength(180.0)
		spring._update_surface_parameters(
			spring._sample_light_state(solar_noon_hour),
			rain_sun,
			spring._update_lamp_state(solar_noon_hour),
			0.0,
			solar_noon_hour,
			true)
		var wet_ground_dried_ok := \
			is_zero_approx(spring._rain_wetness) \
			and is_zero_approx(float(puddle_ground_material.get_shader_parameter(
				"rain_wetness")))
		checks.append("雨停后湿地面保留并按风力加速变干：%s" % [
			str(wet_ground_dried_ok),
		])
		var rain_small: Dictionary = spring._weather_size_profile(
			"rain", "small")
		var rain_medium: Dictionary = spring._weather_size_profile(
			"rain", "medium")
		var rain_large: Dictionary = spring._weather_size_profile(
			"rain", "large")
		var rain_profiles_ok: bool = \
			float(rain_small["particle_amount_scale"]) \
				< float(rain_medium["particle_amount_scale"]) \
			and float(rain_medium["particle_amount_scale"]) \
				< float(rain_large["particle_amount_scale"]) \
			and is_equal_approx(float(rain_medium["overlay_density_scale"]), 1.0) \
			and is_equal_approx(float(rain_medium["overlay_opacity_scale"]), 1.0)
		var puddle_small: Dictionary = spring._weather_size_profile(
			"puddle", "small")
		var puddle_medium: Dictionary = spring._weather_size_profile(
			"puddle", "medium")
		var puddle_large: Dictionary = spring._weather_size_profile(
			"puddle", "large")
		var puddle_profiles_ok: bool = \
			float(puddle_small["threshold_offset"]) \
				> float(puddle_medium["threshold_offset"]) \
			and float(puddle_medium["threshold_offset"]) \
				> float(puddle_large["threshold_offset"]) \
			and float(puddle_small["scale_factor"]) \
				< float(puddle_medium["scale_factor"]) \
			and float(puddle_medium["scale_factor"]) \
				< float(puddle_large["scale_factor"]) \
			and is_equal_approx(float(puddle_medium["intensity_scale"]), 1.0)
		var snow_fall_small: Dictionary = spring._weather_size_profile(
			"snow_fall", "small")
		var snow_fall_medium: Dictionary = spring._weather_size_profile(
			"snow_fall", "medium")
		var snow_fall_large: Dictionary = spring._weather_size_profile(
			"snow_fall", "large")
		var snow_ground_small: Dictionary = spring._weather_size_profile(
			"snow_ground", "small")
		var snow_ground_medium: Dictionary = spring._weather_size_profile(
			"snow_ground", "medium")
		var snow_ground_large: Dictionary = spring._weather_size_profile(
			"snow_ground", "large")
		var snow_profiles_ok: bool = \
			is_equal_approx(
				float(snow_fall_small["particle_amount_scale"]),
				1.6) \
			and float(snow_fall_small["particle_amount_scale"]) \
				< float(snow_fall_medium["particle_amount_scale"]) \
			and float(snow_fall_medium["particle_amount_scale"]) \
				< float(snow_fall_large["particle_amount_scale"]) \
			and float(snow_ground_small["ground_growth_scale"]) \
				< float(snow_ground_medium["ground_growth_scale"]) \
			and float(snow_ground_medium["ground_growth_scale"]) \
				< float(snow_ground_large["ground_growth_scale"]) \
			and is_equal_approx(
				float(snow_ground_small["threshold_offset"]),
				-0.22) \
			and float(snow_ground_medium["threshold_offset"]) \
				< float(snow_ground_small["threshold_offset"]) \
			and float(snow_ground_large["threshold_offset"]) \
				< float(snow_ground_medium["threshold_offset"]) \
			and float(snow_ground_large["surface_coverage_scale"]) \
				> 1.0 \
			and not bool(snow_ground_small["full_coverage"]) \
			and bool(snow_ground_medium["full_coverage"]) \
			and bool(snow_ground_large["full_coverage"]) \
			and float(snow_ground_small["normal_shading_strength"]) > 0.0 \
			and float(snow_ground_medium["normal_shading_strength"]) > 0.0 \
			and is_zero_approx(float(
				snow_ground_large["normal_shading_strength"])) \
			and is_equal_approx(
				float(snow_ground_small["stone_coverage"]),
				0.2) \
			and is_equal_approx(
				float(snow_ground_medium["stone_coverage"]),
				0.4) \
			and is_equal_approx(
				float(snow_ground_large["stone_coverage"]),
				0.6) \
			and float(snow_ground_small["wall_up_threshold"]) \
				> float(snow_ground_medium["wall_up_threshold"]) \
			and float(snow_ground_medium["wall_up_threshold"]) \
				> float(snow_ground_large["wall_up_threshold"]) \
			and float(snow_ground_small["wall_up_threshold"]) \
				- float(snow_ground_large["wall_up_threshold"]) <= 0.04
		var fog_small: Dictionary = spring._weather_size_profile(
			"fog", "small")
		var fog_medium: Dictionary = spring._weather_size_profile(
			"fog", "medium")
		var fog_large: Dictionary = spring._weather_size_profile(
			"fog", "large")
		var fog_profiles_ok: bool = \
			float(fog_small["max_alpha_scale"]) \
				< float(fog_medium["max_alpha_scale"]) \
			and float(fog_medium["max_alpha_scale"]) \
				< float(fog_large["max_alpha_scale"]) \
			and float(fog_small["noise_scale_factor"]) \
				< float(fog_medium["noise_scale_factor"]) \
			and float(fog_medium["noise_scale_factor"]) \
				< float(fog_large["noise_scale_factor"]) \
			and is_equal_approx(float(fog_medium["density_scale"]), 1.0)
		checks.append("雨/积水/雪/雾三档视觉配置：%s｜%s｜%s｜%s" % [
			str(rain_profiles_ok),
			str(puddle_profiles_ok),
			str(snow_profiles_ok),
			str(fog_profiles_ok),
		])
		var previous_day := GameState.day
		GameState.day = SeasonCalendar.days_per_season * 3 + 1
		GameClock.paused = false
		GameClock.phase = GameClock.Phase.RUNNING
		WorldWeather.clear_weather_event("snow")
		spring._snow_cover_amount = 0.0
		spring._update_snow({}, 0.0)
		spring.call("_advance_snow_cover_hours", 3.5)
		var winter_ground_snow_ok: bool = \
			SeasonCalendar.current_season_id() == "winter" \
			and is_equal_approx(
				float(spring._snow_ground_profile.get(
					"visual_intensity_scale",
					0.0)),
				1.0) \
			and spring._snow_cover_amount >= 0.99
		checks.append("冬季常驻小雪地面雪：%s（cover %.2f）" % [
			str(winter_ground_snow_ok),
			spring._snow_cover_amount,
		])
		GameState.day = previous_day
		spring._snow_cover_amount = 0.0
		WorldWeather.trigger_weather_event("snow", "large", 4.0)
		WorldWeather.set_weather_event_remaining_hours("snow", 1.5)
		var snow_state: Dictionary = spring._snow_adjusted_light_state(
			spring._sample_light_state(solar_noon_hour))
		spring.call("_update_snow", snow_state, 10.0)
		spring.call("_advance_snow_cover_hours", 12.0)
		spring.call(
			"_update_surface_parameters",
			snow_state,
			rain_sun,
			spring._update_lamp_state(solar_noon_hour),
			0.0,
			solar_noon_hour,
			true)
		var snow_particles_ok: bool = spring.snow_layer != null \
			and spring.snow_layer.layer == 3 \
			and spring.snow_layer.follow_viewport_enabled \
			and spring.snow_layer.visible \
			and spring.snow_particles != null \
			and spring.snow_particles.emitting \
			and spring.snow_particles.amount_ratio > 0.9 \
			and spring.snow_particles.position.is_equal_approx(
				spring.camera.get_screen_center_position()) \
			and spring.snow_particles.texture != null \
			and spring.snow_particles.texture.get_width() == 24 \
			and spring.snow_particles.texture.get_height() == 24 \
			and spring.snow_canvas_material != null \
			and spring.snow_canvas_material.particles_animation \
			and spring.snow_canvas_material.particles_anim_h_frames == 3 \
			and spring.snow_canvas_material.particles_anim_v_frames == 3
		var snow_scale_before_zoom: float = \
			spring.snow_process_material.scale_max
		var snow_zoom_before: Vector2 = spring.camera.zoom
		spring.camera.zoom = snow_zoom_before * 2.0
		spring.call("_update_snow", snow_state, 0.0)
		var snow_scale_after_zoom: float = \
			spring.snow_process_material.scale_max
		var snow_zoom_stable: bool = is_equal_approx(
			snow_scale_after_zoom,
			snow_scale_before_zoom * 0.5)
		spring.camera.zoom = snow_zoom_before
		spring.call("_update_snow", snow_state, 0.0)
		checks.append("飘雪世界锚定且不随视口缩放改变大小：%s" % [
			str(snow_zoom_stable),
		])
		var snow_ground_ok := false
		var snow_ground_material: ShaderMaterial = null
		if not spring.ground_materials.is_empty():
			snow_ground_material = spring.ground_materials[0] as ShaderMaterial
			snow_ground_ok = snow_ground_material != null \
				and float(snow_ground_material.get_shader_parameter(
					"snow_cover_amount")) > 0.95 \
				and absf(float(snow_ground_material.get_shader_parameter(
					"snow_cover_y_compression")) - 1.414214) <= 0.0001 \
				and float(snow_ground_material.get_shader_parameter(
					"snow_cover_full_coverage")) > 0.5 \
				and is_zero_approx(float(snow_ground_material.get_shader_parameter(
					"snow_normal_shading_strength"))) \
				and float(snow_ground_material.get_shader_parameter(
					"grass_noise_shadow_strength")) > 0.0
		var snow_surface_ok := false
		var snow_roof_material: ShaderMaterial = null
		var roof_full_coverage_ok := true
		var roof_normal_disabled_large := true
		var all_roofs_snow_enabled := true
		var roof_local_mask_ok := true
		var roof_local_scale_ok := true
		var roof_y_compression_ok := true
		var dedicated_snow_texture_ok := true
		var snow_texture_reference: Texture2D = load(
			"res://art/generated/lighting_v2/snow_coverage.png")
		var snow_world := main.get_node("World")
		var pine_probe: Building = null
		for pine_y in range(
				snow_world.build_area.position.y + 2,
				snow_world.build_area.end.y - 2):
			for pine_x in range(
					snow_world.build_area.position.x + 2,
					snow_world.build_area.end.x - 2):
				var pine_cell := Vector2i(pine_x, pine_y)
				if snow_world.can_place(pine_cell, Vector2i(2, 2)):
					pine_probe = snow_world.place_building(
						"landscape_pine",
						pine_cell) as Building
					break
			if pine_probe != null:
				break
		for snow_building in snow_world.buildings:
			for snow_material_value in spring.building_materials.get(
					snow_building,
					[]):
				var snow_material := snow_material_value as ShaderMaterial
				var snow_parameters_ready := snow_material != null \
					and snow_material.get_shader_parameter(
						"snow_cover_noise_texture") != null
				if snow_parameters_ready and snow_material.get_shader_parameter(
						"snow_cover_noise_texture") != snow_texture_reference:
					dedicated_snow_texture_ok = false
				var snow_meta: Dictionary = spring.surface_meta.get(
					snow_material,
					{})
				if str(snow_meta.get("surface_kind", "")) == "roof" \
						and float(snow_meta.get(
							"snow_surface_scale",
							0.0)) <= 0.0:
					all_roofs_snow_enabled = false
				if str(snow_meta.get("surface_kind", "")) == "roof" \
						and snow_parameters_ready:
					snow_roof_material = snow_material
					if float(snow_material.get_shader_parameter(
							"snow_cover_full_coverage")) < 0.5:
						roof_full_coverage_ok = false
					if not is_zero_approx(float(
							snow_material.get_shader_parameter(
								"snow_normal_shading_strength"))):
						roof_normal_disabled_large = false
				if snow_parameters_ready \
						and str(snow_meta.get("surface_kind", "")) == "roof" \
						and float(snow_material.get_shader_parameter(
							"snow_surface_local_uv_mix")) < 0.99:
					roof_local_mask_ok = false
				if snow_parameters_ready \
						and str(snow_meta.get("surface_kind", "")) == "roof" \
						and float(snow_material.get_shader_parameter(
							"snow_surface_uv_size_px")) < 1023.0:
					roof_local_scale_ok = false
				if snow_parameters_ready \
						and str(snow_meta.get("surface_kind", "")) == "roof" \
						and absf(float(snow_material.get_shader_parameter(
							"snow_cover_y_compression")) - 1.414214) > 0.0001:
					roof_y_compression_ok = false
				if snow_parameters_ready \
						and float(snow_material.get_shader_parameter(
							"snow_surface_scale")) > 0.0:
					snow_surface_ok = true
		checks.append("飘雪粒子、地面积雪与物体顶部积雪：%s｜%s｜%s｜屋顶全覆盖：%s｜屋顶局部遮罩：%s" % [
			str(snow_particles_ok),
			str(snow_ground_ok),
			str(snow_surface_ok),
			str(all_roofs_snow_enabled),
			str(roof_local_mask_ok),
		])
		checks.append("大雪地面无噪波全覆盖且不使用法线明暗：%s｜屋顶同规则：%s" % [
			str(snow_ground_ok),
			str(roof_full_coverage_ok and roof_normal_disabled_large),
		])
		var snow_stone_material := \
			snow_world.ground_path.material as ShaderMaterial
		var snow_ice_surface := \
			snow_world.water_surface_overlay.material as ShaderMaterial
		var snow_ice_bed := \
			snow_world.water_overlay.material as ShaderMaterial
		var ice_snow_disabled: bool = snow_ice_surface != null \
			and is_zero_approx(float(snow_ice_surface.get_shader_parameter(
				"snow_cover_enabled")))
		var bed_snow_disabled: bool = snow_ice_bed != null \
			and is_zero_approx(float(snow_ice_bed.get_shader_parameter(
				"snow_cover_enabled")))
		checks.append("冰面与水渠底床均排除地面积雪：%s / %s" % [
			str(ice_snow_disabled),
			str(bed_snow_disabled),
		])
		var rain_priority_source := FileAccess.get_file_as_string(
			"res://shaders/lighting_v2/spring_tile.gdshader")
		var snow_priority_ok := rain_priority_source.contains(
			"float snow_priority_mask = snow_cover_mask(") \
			and rain_priority_source.contains(
				"float exposed_ground = 1.0 - snow_priority_mask;") \
			and rain_priority_source.contains(
				"rain_puddle_masks(v_world_position)\n\t\t* exposed_ground")
		checks.append("积雪优先于积水和湿地，融雪后露出地面余效：%s" % [
			str(snow_priority_ok)])
		spring._snow_slush_amount = 0.55
		spring.call(
			"_update_surface_parameters",
			snow_state,
			rain_sun,
			spring._update_lamp_state(solar_noon_hour),
			0.0,
			solar_noon_hour,
			true)
		var snow_slush_material_ok: bool = snow_ground_material != null \
			and is_equal_approx(
				float(snow_ground_material.get_shader_parameter(
					"snow_slush_amount")),
				0.55) \
			and (snow_ground_material.get_shader_parameter(
				"snow_slush_color") as Color) != Color.WHITE
		spring._snow_slush_amount = 0.0
		checks.append("融雪与雨落雪面进入灰湿雪泥过渡：%s" % [
			str(snow_slush_material_ok)])
		var lodge_snow_building: Building = null
		for candidate_building in snow_world.buildings:
			if candidate_building.id == "lodge_ordinary":
				lodge_snow_building = candidate_building
				break
		var building_ground_material := \
			lodge_snow_building.ground_face.material as ShaderMaterial \
				if lodge_snow_building != null \
				and lodge_snow_building.ground_face != null else null
		var building_terrain_material := \
			lodge_snow_building.ground_terrain.material as ShaderMaterial \
				if lodge_snow_building != null \
				and lodge_snow_building.ground_terrain != null else null
		var building_wall_material := \
			lodge_snow_building.wall_texture.material as ShaderMaterial \
				if lodge_snow_building != null \
				and lodge_snow_building.wall_texture != null else null
		var building_wall_meta: Dictionary = spring.surface_meta.get(
			building_wall_material,
			{})
		var snow_shader_source := FileAccess.get_file_as_string(
			"res://shaders/lighting_v2/snow_cover.gdshaderinc")
		var wall_hard_mask_value: Variant = building_wall_material.get_shader_parameter(
			"snow_wall_hard_mask") if building_wall_material != null else null
		var wall_full_coverage_value: Variant = building_wall_material.get_shader_parameter(
			"snow_cover_full_coverage") if building_wall_material != null else null
		var wall_hard_mask_ok: bool = building_wall_material != null \
			and str(building_wall_meta.get("surface_kind", "")) == "wall" \
			and (wall_hard_mask_value == null \
				or is_equal_approx(float(wall_hard_mask_value), 1.0)) \
			and (wall_full_coverage_value == null \
				or is_zero_approx(float(wall_full_coverage_value))) \
			and snow_shader_source.contains("-surface_normal.y")
		checks.append("建筑墙面使用法线硬阈值覆雪：%s" % [
			str(wall_hard_mask_ok)])
		var pine_snow_materials_ok := false
		var pine_snow_material_count := 0
		for pine_building in snow_world.buildings:
			if pine_building != pine_probe \
					or str(pine_building.data.get("lighting_kind", "")) != "pine":
				continue
			for pine_layer in [
				pine_building.wall_texture,
				pine_building.roof_texture,
			]:
				var pine_sprite := pine_layer as Sprite2D
				var pine_material := pine_sprite.material as ShaderMaterial \
					if pine_sprite != null else null
				var pine_meta: Dictionary = spring.surface_meta.get(
					pine_material,
					{})
				if pine_material != null \
						and str(pine_meta.get("surface_kind", "")) == "wall" \
						and str(pine_meta.get("snow_layer_kind", "")) == "wall" \
						and is_equal_approx(
							float(pine_material.get_shader_parameter(
								"snow_wall_hard_mask")),
							1.0):
					pine_snow_material_count += 1
		pine_snow_materials_ok = pine_snow_material_count == 2
		checks.append("松树树干与枝叶使用建筑 wall 法线硬阈值覆雪：%s（%d 层）" % [
			str(pine_snow_materials_ok),
			pine_snow_material_count,
		])
		if pine_probe != null and is_instance_valid(pine_probe):
			snow_world.remove_building(pine_probe)
		var stone_tiers_ok := true
		var building_ground_tiers_ok := building_ground_material != null \
			and building_terrain_material != null
		var tier_material_details: Array[String] = []
		var snow_lamp_state: Dictionary = spring._update_lamp_state(
			solar_noon_hour)
		for snow_tier_case in [
			{"profile": snow_ground_small, "coverage": 0.2},
			{"profile": snow_ground_medium, "coverage": 0.4},
			{"profile": snow_ground_large, "coverage": 0.6},
		]:
			var tier_profile: Dictionary = snow_tier_case["profile"]
			var expected_full := 1.0 if bool(
				tier_profile.get("full_coverage", false)) else 0.0
			var expected_normal := float(tier_profile.get(
				"normal_shading_strength",
				0.0))
			var expected_stone := float(snow_tier_case["coverage"])
			var expected_wall_threshold := float(tier_profile.get(
				"wall_up_threshold",
				0.04))
			spring._snow_ground_profile = tier_profile
			spring._snow_cover_amount = 1.0
			spring.call(
				"_update_surface_parameters",
				snow_state,
				rain_sun,
				snow_lamp_state,
				0.0,
				solar_noon_hour,
				true)
			var tier_grass := spring.ground_materials[0] as ShaderMaterial
			var tier_roof := snow_roof_material
			var grass_full := float(tier_grass.get_shader_parameter(
				"snow_cover_full_coverage"))
			var grass_normal := float(tier_grass.get_shader_parameter(
				"snow_normal_shading_strength"))
			var roof_full := float(tier_roof.get_shader_parameter(
				"snow_cover_full_coverage")) \
				if tier_roof != null else -1.0
			var roof_normal := float(tier_roof.get_shader_parameter(
				"snow_normal_shading_strength")) \
				if tier_roof != null else -1.0
			var stone_full := float(snow_stone_material.get_shader_parameter(
				"snow_cover_full_coverage"))
			var stone_normal := float(snow_stone_material.get_shader_parameter(
				"snow_normal_shading_strength"))
			var stone_coverage := float(snow_stone_material.get_shader_parameter(
				"snow_surface_object_coverage"))
			var stone_gate := float(snow_stone_material.get_shader_parameter(
				"snow_surface_top_gate_strength"))
			var stone_local_uv := float(snow_stone_material.get_shader_parameter(
				"snow_surface_local_uv_mix"))
			var building_ground_full := float(
				building_ground_material.get_shader_parameter(
					"snow_cover_full_coverage")) \
					if building_ground_material != null else -1.0
			var building_ground_normal := float(
				building_ground_material.get_shader_parameter(
					"snow_normal_shading_strength")) \
					if building_ground_material != null else -1.0
			var building_terrain_full := float(
				building_terrain_material.get_shader_parameter(
					"snow_cover_full_coverage")) \
					if building_terrain_material != null else -1.0
			var building_terrain_normal := float(
				building_terrain_material.get_shader_parameter(
					"snow_normal_shading_strength")) \
					if building_terrain_material != null else -1.0
			var wall_hard_mask := float(
				building_wall_material.get_shader_parameter(
					"snow_wall_hard_mask")) \
					if building_wall_material != null else -1.0
			var wall_threshold := float(
				building_wall_material.get_shader_parameter(
					"snow_wall_up_threshold")) \
					if building_wall_material != null else -1.0
			var tier_ok := is_equal_approx(grass_full, expected_full) \
				and is_equal_approx(grass_normal, expected_normal) \
				and is_equal_approx(roof_full, expected_full) \
				and is_equal_approx(roof_normal, expected_normal) \
				and is_zero_approx(stone_full) \
				and is_zero_approx(stone_normal) \
				and is_equal_approx(stone_coverage, expected_stone) \
				and is_equal_approx(stone_gate, 1.0) \
				and is_equal_approx(stone_local_uv, 1.0)
			var building_ground_tier_ok := \
				is_equal_approx(building_ground_full, expected_full) \
				and is_equal_approx(building_ground_normal, expected_normal) \
				and is_equal_approx(building_terrain_full, expected_full) \
				and is_equal_approx(building_terrain_normal, expected_normal) \
				and is_equal_approx(wall_hard_mask, 1.0) \
				and is_equal_approx(
					wall_threshold,
					expected_wall_threshold)
			stone_tiers_ok = stone_tiers_ok and tier_ok
			building_ground_tiers_ok = \
				building_ground_tiers_ok and building_ground_tier_ok
			tier_material_details.append("%.1f/%.1f" % [
				expected_stone,
				stone_coverage,
			])
		checks.append("石砖地沿用树冠局部覆雪：%s（应/实际 %s）" % [
			str(stone_tiers_ok),
			", ".join(tier_material_details),
		])
		checks.append("建筑装饰地面与地形覆盖层使用普通地面三档覆雪：%s" % [
			str(building_ground_tiers_ok)])
		checks.append("专用破碎积雪图：%s｜屋顶局部积雪尺度：%s" % [
			str(dedicated_snow_texture_ok),
			str(roof_local_scale_ok),
		])
		checks.append("地面与屋顶积雪俯视压缩：%s" % [
			str(roof_y_compression_ok),
		])
		WorldWeather.clear_weather_event("snow")
		spring.call("_update_snow", snow_state, 1.0)
		var snow_persists: bool = not spring.snow_layer.visible \
			and spring._snow_cover_amount > 0.0
		spring.call("_advance_snow_cover_hours", 31.0)
		spring.call("_update_snow", snow_state, 0.0)
		var snow_melts: bool = is_zero_approx(
			float(spring.get("_snow_cover_amount")))
		checks.append("雪停后粒子消失、积雪保留并缓慢消融：%s｜%s" % [
			str(snow_persists),
			str(snow_melts),
		])
		WorldWeather.trigger_weather_event("fog", "large", 4.0)
		WorldWeather.set_weather_event_remaining_hours("fog", 1.5)
		spring._update_fog(7.0, 0.0)
		checks.append("独立雾事件在满强度时显示：%s" % [
			str(
				spring.fog_layer != null
				and spring.fog_layer.visible
				and is_equal_approx(
					float(spring.fog_material.get_shader_parameter(
						"fog_intensity")),
					1.0))])
		WorldWeather.set_weather_event_remaining_hours("fog", 0.375)
		spring._update_fog(20.0, 0.0)
		checks.append("视觉雾层可在夜间淡出且不依赖固定时段：%s" % [
			str(is_equal_approx(
				float(spring.fog_material.get_shader_parameter(
					"fog_intensity")),
				0.5))])
		WorldWeather.set_weather_event_remaining_hours("fog", 1.5)
		var fog_time_before: float = float(spring.get("_fog_time"))
		var dawn_state: Dictionary = spring.call(
			"_sample_light_state", morning_hour)
		var dawn_sun: Vector3 = spring.call(
			"_sun_to_screen_direction", morning_hour)
		spring._update_fog(
			morning_hour,
			0.5,
			dawn_state,
			dawn_sun)
		var drift: Vector2 = spring.fog_material.get_shader_parameter(
			"drift_speed")
		var dynamic_fog_ok: bool = float(spring.get("_fog_time")) \
			>= fog_time_before + 0.49 \
			and drift.length() > 0.0001 \
			and float(spring.fog_material.get_shader_parameter(
				"motion_speed")) >= 0.8 \
			and float(spring.fog_material.get_shader_parameter(
				"turbulence_strength")) > 0.0 \
			and float(spring.fog_material.get_shader_parameter(
				"pulse_strength")) > 0.0
		checks.append("视觉雾具有多层漂移、涡流与呼吸起伏：%s" % [
			str(dynamic_fog_ok)])
		var previous_speed := GameClock.speed
		var previous_paused := GameClock.paused
		var previous_phase := GameClock.phase
		GameClock.phase = GameClock.Phase.RUNNING
		GameClock.paused = false
		GameClock.set_speed(GameClock.Speed.X1)
		var fog_delta_x1: float = float(spring.call(
			"_fog_time_delta", 0.25))
		GameClock.set_speed(GameClock.Speed.X4)
		var fog_delta_x4: float = float(spring.call(
			"_fog_time_delta", 0.25))
		GameClock.paused = true
		var fog_delta_paused: float = float(spring.call(
			"_fog_time_delta", 0.25))
		GameClock.speed = previous_speed
		GameClock.paused = previous_paused
		GameClock.phase = previous_phase
		checks.append("雾速跟随游戏倍速并在暂停时冻结：%s（%.3f / %.3f / %.3f）" % [
			str(
				is_equal_approx(fog_delta_x1, 0.25)
				and is_equal_approx(fog_delta_x4, 1.0)
				and is_zero_approx(fog_delta_paused)),
			fog_delta_x1,
			fog_delta_x4,
			fog_delta_paused,
		])
		var light_response_ok: bool = float(
			spring.fog_material.get_shader_parameter(
				"sun_energy")) > 0.0 \
			and float(spring.fog_material.get_shader_parameter(
				"sun_response")) > 0.0 \
			and float(spring.fog_material.get_shader_parameter(
				"evaporation")) > 0.0 \
			and float(spring.fog_material.get_shader_parameter(
				"scatter_strength")) > 0.0 \
			and float(spring.fog_material.get_shader_parameter(
				"light_brightness")) > 0.5 \
			and float(spring.fog_material.get_shader_parameter(
				"no_light_brightness")) <= 0.10 \
			and float(spring.fog_material.get_shader_parameter(
				"sun_transition")) > 0.9
		checks.append("雾色、浓度与方向散射仅受太阳光影响：%s" % [
			str(light_response_ok)])
		var test_lamp_state: Dictionary = spring.call(
			"_update_lamp_state", morning_hour)
		spring.call(
			"_update_surface_parameters",
			dawn_state,
			dawn_sun,
			test_lamp_state,
			0.0,
			morning_hour,
			true)
		var day_tint: Color = spring.post_material.get_shader_parameter(
			"tint")
		var day_grade_ok: bool = not day_tint.is_equal_approx(Color.WHITE) \
			and float(spring.post_material.get_shader_parameter(
				"contrast")) > 1.0 \
			and float(spring.post_material.get_shader_parameter(
				"saturation")) > 1.0 \
			and float(spring.post_material.get_shader_parameter(
				"saturation")) <= 1.30
		var night_grade_state: Dictionary = spring._sample_light_state(1.0)
		spring.call("_update_season_grade", night_grade_state)
		var night_grade_saturation := 0.98 * float(
			night_grade_state.get("grade_saturation", 1.0))
		var night_grade_ok: bool = (
			spring.post_material.get_shader_parameter(
				"tint") as Color).is_equal_approx(Color.WHITE) \
			and is_equal_approx(
				float(spring.post_material.get_shader_parameter(
					"contrast")),
				0.98) \
			and is_equal_approx(
				float(spring.post_material.get_shader_parameter(
					"saturation")),
				night_grade_saturation)
		spring.call("_update_season_grade", dawn_state)
		checks.append("季节色相只在校正白天并保持夜间中性：%s｜%s" % [
			str(day_grade_ok),
			str(night_grade_ok),
		])
		var fog_cloud_independent: bool = \
			spring.fog_material.get_shader_parameter(
				"world_building_shadow_texture") == null \
			and spring.fog_material.get_shader_parameter(
				"sky_energy") == null \
			and spring.fog_material.get_shader_parameter(
				"ambient_response") == null
		WorldWeather.trigger_weather_event("cloud", "large", 1.0)
		var retained_cloud_event: Dictionary = \
			WorldWeather.get_active_weather_event("cloud")
		spring._cloud_shadow_strength = 1.0
		spring.call("_update_cloud_shadow", 0.0)
		spring.call(
			"_update_surface_parameters",
			dawn_state,
			dawn_sun,
			test_lamp_state,
			0.0,
			morning_hour,
			true)
		var cloud_texture: Texture2D = load(
			"res://art/generated/lighting_v2/fog_density.png") as Texture2D
		var grass_lighting_source := FileAccess.get_file_as_string(
			"res://shaders/grass_field/grass_lighting.gdshaderinc")
		var cloud_shadow_source := FileAccess.get_file_as_string(
			"res://shaders/lighting_v2/cloud_shadow.gdshaderinc")
		var spring_tile_source := FileAccess.get_file_as_string(
			"res://shaders/lighting_v2/spring_tile.gdshader")
		var spring_surface_source := FileAccess.get_file_as_string(
			"res://shaders/lighting_v2/spring_surface.gdshader")
		var grass_cloud_holes_ok := grass_lighting_source.contains(
			"sample_cloud_shadow") \
			and grass_lighting_source.contains(
				"cloud_shadow_final_attenuation") \
			and cloud_shadow_source.contains("extreme_opening") \
			and cloud_shadow_source.contains("large_mode")
		var cloud_unified_attenuation_ok := spring_tile_source.contains(
			"cloud_shadow_final_attenuation") \
			and spring_surface_source.contains(
				"cloud_shadow_final_attenuation") \
			and not cloud_shadow_source.contains(
				"cloud_shadow_ground_attenuation") \
			and cloud_shadow_source.contains(
				"sample_data.occlusion * 0.325") \
			and cloud_shadow_source.contains(
				"sample_data.extreme_opening) * 0.39")
		var cloud_materials_ok := true
		for material in spring.ground_materials + spring.surface_materials:
			var cloud_material := material as ShaderMaterial
			if cloud_material == null \
					or cloud_material.get_shader_parameter(
						"cloud_shadow_noise_texture") != cloud_texture \
					or float(cloud_material.get_shader_parameter(
						"cloud_shadow_direct_strength")) <= 0.0 \
					or float(cloud_material.get_shader_parameter(
						"cloud_shadow_ambient_strength")) <= 0.0 \
					or float(cloud_material.get_shader_parameter(
						"cloud_shadow_world_scale")) < 1200.0 \
					or absf(float(cloud_material.get_shader_parameter(
						"cloud_shadow_y_compression")) - 1.414214) \
						> 0.0001 \
					or not is_equal_approx(
						float(cloud_material.get_shader_parameter(
							"cloud_shadow_coverage")),
						0.995) \
					or float(cloud_material.get_shader_parameter(
						"cloud_shadow_softness")) <= 0.0:
				cloud_materials_ok = false
				break
		var cloud_shadow_ok: bool = not retained_cloud_event.is_empty() \
			and str(retained_cloud_event.get("type", "")) == "cloud" \
			and str(retained_cloud_event.get("size", "")) == "large" \
			and is_equal_approx(spring._cloud_shadow_coverage, 0.995) \
			and spring._cloud_shadow_direct_strength >= 0.99 \
			and spring._cloud_shadow_ambient_strength >= 0.79 \
			and cloud_materials_ok \
			and grass_cloud_holes_ok \
			and cloud_unified_attenuation_ok \
			and spring.get_node_or_null("SpringCloudBeams") == null
		checks.append(
			"云事件驱动地面与对象云影：%s｜雾层独立：%s" % [
				str(cloud_shadow_ok),
				str(fog_cloud_independent),
			])
		checks.append(
			"大云时草地、地砖与建筑统一使用相同亮度衰减：%s" % [
				str(cloud_unified_attenuation_ok),
			])
		var cloud_offset_before_change: Vector2 = spring.call(
			"_cloud_shadow_offset_world_px")
		var wind_level_before_cloud_test := WindField.level_index
		WindField.set_level(0)
		var cloud_offset_after_change: Vector2 = spring.call(
			"_cloud_shadow_offset_world_px")
		WindField.set_level(wind_level_before_cloud_test)
		checks.append("变档时云影不瞬移，只改变后续移动速度：%s" % [
			str(cloud_offset_before_change.is_equal_approx(
				cloud_offset_after_change)),
		])
		spring.call(
			"_update_god_rays",
			dawn_state,
			dawn_sun,
			1.0)
		var ray_material := spring.god_ray_material as ShaderMaterial
		var expected_ray_offset: Vector2 = spring.call(
			"_cloud_shadow_offset_world_px")
		var actual_ray_offset := ray_material.get_shader_parameter(
			"cloud_shadow_offset_px") as Vector2
		var ray_color_settings: Dictionary = WorldWeather.config.get(
			"god_rays", {})
		var dawn_sun_color: Color = dawn_state.get(
			"sun_color", Color.WHITE)
		var expected_ray_color := dawn_sun_color.lerp(
			Color.from_string(
				str(ray_color_settings.get(
					"gold_tint_color", "#ffd36a")),
				Color("#ffd36a")),
			clampf(float(ray_color_settings.get(
				"gold_tint_mix", 0.20)), 0.0, 1.0))
		var actual_ray_color := ray_material.get_shader_parameter(
			"beam_color") as Vector3
		var ray_color_ok := actual_ray_color.is_equal_approx(Vector3(
			expected_ray_color.r,
			expected_ray_color.g,
			expected_ray_color.b))
		var god_ray_setup_ok: bool = spring.god_ray_layer != null \
			and spring.god_ray_layer.layer == 9 \
			and spring.god_ray_layer.layer > spring.fog_layer.layer \
			and spring.god_ray_layer.layer < 10 \
			and spring.god_ray_layer.visible \
			and ray_material != null \
			and ray_material.get_shader_parameter(
				"noise_texture") == cloud_texture \
			and actual_ray_offset.is_equal_approx(expected_ray_offset) \
			and is_equal_approx(
				float(ray_material.get_shader_parameter(
					"cloud_hole_size")),
				3.0) \
			and is_equal_approx(
				float(ray_material.get_shader_parameter(
					"cloud_hole_amount")),
				1.0) \
			and absf(float(ray_material.get_shader_parameter(
				"cloud_shadow_y_compression")) - 1.414214) <= 0.0001 \
			and float(ray_material.get_shader_parameter(
				"spot_energy_scale")) > 0.0 \
			and float(ray_material.get_shader_parameter(
				"layer_alpha")) > 0.0 \
			and ray_color_ok
		checks.append("大云云隙光层在世界坐标接入且位于 HUD 下方：%s" % [
			str(god_ray_setup_ok)])
		checks.append("云隙光在太阳色上混入金色：%s" % [
			str(ray_color_ok)])
		var ray_camera := spring.camera as Camera2D
		var previous_camera_position: Vector2 = ray_camera.position
		var previous_camera_zoom: Vector2 = ray_camera.zoom
		ray_camera.position += Vector2(96.0, 64.0)
		ray_camera.zoom = Vector2(1.6, 1.6)
		spring.call(
			"_update_god_rays",
			dawn_state,
			dawn_sun,
			0.0)
		var expected_world_size: Vector2 = Vector2(
			spring.get_viewport().get_visible_rect().size) \
			/ ray_camera.zoom
		var ray_camera_origin: Vector2 = \
			spring.god_ray_material.get_shader_parameter(
				"camera_origin_px")
		var ray_visible_world_size: Vector2 = \
			spring.god_ray_material.get_shader_parameter(
				"visible_world_size_px")
		var ray_view_follow_ok: bool = ray_camera_origin.is_equal_approx(
			ray_camera.get_screen_center_position()) \
			and ray_visible_world_size.is_equal_approx(
				expected_world_size)
		ray_camera.position = previous_camera_position
		ray_camera.zoom = previous_camera_zoom
		spring.call(
			"_update_god_rays",
			dawn_state,
			dawn_sun,
			0.0)
		checks.append("云隙光随镜头平移与缩放即时更新：%s" % [
			str(ray_view_follow_ok)])
		var top_available: float = spring.god_ray_available_layers_for_screen_y(
			0.25)
		var middle_available: float = \
			spring.god_ray_available_layers_for_screen_y(0.5)
		var bottom_available: float = \
			spring.god_ray_available_layers_for_screen_y(1.0)
		var bottom_visible: float = spring.god_ray_visible_layers(1.0, 1.0)
		var ray_layer_limits_ok: bool = is_equal_approx(
			top_available,
			8.0) \
			and is_equal_approx(middle_available, 8.0) \
			and is_equal_approx(bottom_available, 1.0) \
			and is_equal_approx(bottom_visible, 1.0)
		checks.append("云隙光中部 8 层、最下方最多 1 层：%s" % [
			str(ray_layer_limits_ok)])
		var unlit_ray_state := dawn_state.duplicate(true)
		unlit_ray_state["sun_energy"] = 0.0
		spring.call(
			"_update_god_rays",
			unlit_ray_state,
			dawn_sun,
			0.0)
		var ray_final_energy_gate_ok: bool = \
			not spring.god_ray_layer.visible
		spring.call(
			"_update_god_rays",
			dawn_state,
			dawn_sun,
			0.0)
		checks.append("云隙光使用最终光斑亮度而非原始光洞强度：%s" % [
			str(ray_final_energy_gate_ok)])
		spring.set_cloud_shadow_tuning("large_coverage", 0.90)
		spring.set_cloud_shadow_tuning("large_direct_strength", 0.60)
		spring.set_cloud_shadow_tuning("large_ambient_strength", 0.40)
		spring.set_cloud_shadow_tuning("large_hole_size", 2.20)
		spring.set_cloud_shadow_tuning("large_hole_amount", 0.80)
		spring.set_cloud_shadow_tuning("god_ray_energy", 0.50)
		spring._cloud_shadow_strength = 1.0
		spring.call("_update_cloud_shadow", 0.0)
		spring.call(
			"_update_surface_parameters",
			dawn_state,
			dawn_sun,
			test_lamp_state,
			0.0,
			morning_hour,
			true)
		var tuned_material := spring.ground_materials[0] as ShaderMaterial
		var tuned_cloud_shadow_ok := is_equal_approx(
			float(tuned_material.get_shader_parameter(
				"cloud_shadow_coverage")),
			0.90) \
			and is_equal_approx(
				float(tuned_material.get_shader_parameter(
					"cloud_shadow_direct_strength")),
				0.60) \
			and is_equal_approx(
				float(tuned_material.get_shader_parameter(
					"cloud_shadow_ambient_strength")),
				0.40) \
			and is_equal_approx(
				float(tuned_material.get_shader_parameter(
					"cloud_hole_size")),
				2.20) \
			and is_equal_approx(
				float(tuned_material.get_shader_parameter(
					"cloud_hole_amount")),
				0.80)
		checks.append("F10 云影覆盖率与双遮光滑杆实时生效：%s" % [
			str(tuned_cloud_shadow_ok)])
		spring.call(
			"_update_god_rays",
			dawn_state,
			dawn_sun,
			0.0)
		var ray_settings: Dictionary = WorldWeather.config.get("god_rays", {})
		var expected_ray_alpha := float(ray_settings.get(
			"layer_alpha",
			0.055)) * 0.5
		var tuned_ray_energy_ok := is_equal_approx(
			float(spring.god_ray_material.get_shader_parameter(
				"layer_alpha")),
			expected_ray_alpha) \
			and is_equal_approx(
				float(spring.god_ray_material.get_shader_parameter(
					"cloud_hole_size")),
				2.20) \
			and is_equal_approx(
				float(spring.god_ray_material.get_shader_parameter(
					"cloud_hole_amount")),
				0.80)
		checks.append("F10 云隙光总亮度与光斑参数实时同步：%s" % [
			str(tuned_ray_energy_ok)])
		spring._reset_cloud_shadow_tuning()
		spring.call("_update_cloud_shadow", 0.0)
		WorldWeather.trigger_weather_event("cloud", "small", 1.0)
		spring._cloud_shadow_strength = 1.0
		spring.call("_update_cloud_shadow", 0.0)
		spring.call(
			"_update_god_rays",
			dawn_state,
			dawn_sun,
			1.0)
		checks.append("云隙光仅由大云事件显示：%s" % [
			str(not spring.god_ray_layer.visible)])
		WorldWeather.clear_weather_event("cloud")
		spring._cloud_shadow_strength = 0.0
		spring.call("_update_cloud_shadow", 0.0)
		spring.call(
			"_update_god_rays",
			dawn_state,
			dawn_sun,
			0.0)
		var god_ray_cleared: bool = \
			not spring.god_ray_layer.visible
		checks.append("清除云事件后云隙光层关闭：%s" % [
			str(god_ray_cleared)])
		spring.call(
			"_update_surface_parameters",
			dawn_state,
			dawn_sun,
			test_lamp_state,
			0.0,
			morning_hour,
			true)
		var cloud_shadow_cleared: bool = \
			WorldWeather.get_active_weather_event("cloud").is_empty()
		for material in spring.ground_materials + spring.surface_materials:
			var cloud_material := material as ShaderMaterial
			if cloud_material != null \
					and not is_zero_approx(float(
						cloud_material.get_shader_parameter(
							"cloud_shadow_direct_strength"))):
				cloud_shadow_cleared = false
				break
		checks.append("清除云事件后云影关闭：%s" % [
			str(cloud_shadow_cleared)])
		var previous_shadow_day := GameState.day
		var diagonal_direction_ok := true
		for test_day in range(1, 33):
			GameState.day = test_day
			spring._cloud_shadow_layout_day = -1
			spring.call("_refresh_cloud_shadow_layout")
			var direction: Vector2 = spring._cloud_shadow_drift_direction
			var steps: float = fposmod(
				direction.angle() - PI * 0.25,
				TAU) / (PI * 0.5)
			if absf(steps - roundf(steps)) > 0.001 \
					or absf(
						absf(direction.x) - absf(direction.y)) > 0.001:
				diagonal_direction_ok = false
				break
		GameState.day = previous_shadow_day
		spring._cloud_shadow_layout_day = -1
		spring.call("_refresh_cloud_shadow_layout")
		checks.append("云影移动方向限制为 4 个斜向：%s" % [
			str(diagonal_direction_ok)])
		var predawn_state: Dictionary = spring.call(
			"_sample_light_state", sunrise_hour - 0.5)
		var lit_fog_state: Dictionary = spring.call(
			"_sample_light_state", morning_hour)
		var predawn_brightness: float = float(spring.call(
			"_fog_light_brightness",
			predawn_state,
			sunrise_hour - 0.5))
		var lit_fog_brightness: float = float(spring.call(
			"_fog_light_brightness", lit_fog_state, morning_hour))
		checks.append("无光时雾保持低亮度，受光后逐渐提亮：%s（%.3f → %.3f）" % [
			str(
				predawn_brightness < 0.18
				and lit_fog_brightness > 0.65
				and lit_fog_brightness - predawn_brightness > 0.5),
			predawn_brightness,
			lit_fog_brightness,
		])
		var sunrise_transition_start: float = float(spring.call(
			"_fog_sunrise_transition", sunrise_hour - 0.001))
		var sunrise_transition_begin: float = float(spring.call(
			"_fog_sunrise_transition", sunrise_hour))
		var sunrise_transition_mid: float = float(spring.call(
			"_fog_sunrise_transition", sunrise_hour + 0.25))
		var sunrise_transition_end: float = float(spring.call(
			"_fog_sunrise_transition", sunrise_hour + 0.5))
		checks.append("太阳出现时雾光照平滑过渡：%s（%.3f → %.3f → %.3f → %.3f）" % [
			str(
				sunrise_transition_start <= 0.001
				and sunrise_transition_begin <= 0.001
				and sunrise_transition_mid > 0.35
				and sunrise_transition_mid < 0.65
				and sunrise_transition_end >= 0.999),
			sunrise_transition_start,
			sunrise_transition_begin,
			sunrise_transition_mid,
			sunrise_transition_end,
		])
		WorldWeather.clear_weather_event("fog")
		spring._update_fog(1.0, 0.0)
		checks.append("清除独立雾事件后视觉雾层隐藏：%s" % [
			str(not spring.fog_layer.visible)])
		var midnight: Dictionary = spring._sample_light_state(
			_profile_phase_center(seasonal_profile, "night"))
		var before_sunrise: Dictionary = spring._sample_light_state(
			_profile_phase_center(seasonal_profile, "blue_hour"))
		var sunrise: Dictionary = spring._sample_light_state(
			_profile_phase_center(seasonal_profile, "sunrise"))
		var dawn: Dictionary = sunrise
		var morning: Dictionary = spring._sample_light_state(morning_hour)
		var noon: Dictionary = spring._sample_light_state(
			_profile_phase_center(seasonal_profile, "noon"))
		var evening: Dictionary = spring._sample_light_state(evening_hour)
		var sunset: Dictionary = spring._sample_light_state(
			_profile_phase_center(seasonal_profile, "sunset"))
		var after_sunset: Dictionary = spring._sample_light_state(
			_profile_phase_center(seasonal_profile, "dusk"))
		var dawn_color: Color = dawn["sun_color"]
		var evening_color: Color = evening["sun_color"]
		var sunrise_color: Color = sunrise["sun_color"]
		var noon_color: Color = noon["sun_color"]
		var sunset_color: Color = sunset["sun_color"]
		checks.append("清晨太阳偏红：%s" % [
			str(dawn_color.r - dawn_color.g > 0.20)])
		checks.append("傍晚太阳偏红：%s" % [
			str(
				evening_color.r > evening_color.g
				and evening_color.r > evening_color.b)])
		checks.append("日出最红、正午最白、日落最红：%s" % [
			str(
				sunrise_color.r - sunrise_color.g > 0.20
				and sunset_color.r - sunset_color.g > 0.15
				and noon_color.r - noon_color.b < 0.24)])
		checks.append("太阳只在当前季节日出到日落发光：%s（%.4f→%.4f / %.4f→%.4f）" % [
			str(
				is_zero_approx(float(before_sunrise["sun_energy"]))
				and float(sunrise["sun_energy"]) > 0.0
				and float(sunset["sun_energy"]) > 0.0
				and is_zero_approx(float(after_sunset["sun_energy"]))),
			float(before_sunrise["sun_energy"]),
			float(sunrise["sun_energy"]),
			float(sunset["sun_energy"]),
			float(after_sunset["sun_energy"]),
		])
		checks.append("太阳能量晨增暮减：%s" % [
			str(
				float(sunrise["sun_energy"]) < float(morning["sun_energy"])
				and float(morning["sun_energy"]) < float(noon["sun_energy"])
				and float(sunset["sun_energy"]) < float(evening["sun_energy"])
				and float(evening["sun_energy"]) < float(noon["sun_energy"]))])
		var night_exposure := float(midnight["exposure"])
		var day_exposure := float(noon["exposure"])
		checks.append("夜间曝光低于白天且保持可辨识：%s（%.2f < %.2f）" % [
			str(
				night_exposure < day_exposure
				and night_exposure <= 0.62),
			night_exposure,
			day_exposure,
		])
		checks.append("夜间环境亮度已降低：%s（%.2f）" % [
			str(float(midnight["sky_energy"]) <= 0.10),
			float(midnight["sky_energy"]),
		])
		var softness := float(spring.config.get(
			"sun", {}).get("wall_facing_softness", 0.08))
		var morning_direction: Vector3 = spring._sun_to_screen_direction(
			morning_hour)
		var noon_direction: Vector3 = spring._sun_to_screen_direction(
			solar_noon_hour)
		var evening_direction: Vector3 = spring._sun_to_screen_direction(
			evening_hour)
		checks.append("太阳从东向西经过南方并正午最高：%s" % [
			str(
				morning_direction.x < 0.0
				and evening_direction.x > 0.0
				and noon_direction.y > 0.0
				and noon_direction.z > morning_direction.z
				and noon_direction.z > evening_direction.z),
		])
		var wall_building: Building = null
		for building in main.get_node("World").buildings:
			if building.id == "shop_small":
				wall_building = building
				break
		var materials: Array = spring.building_materials.get(wall_building, [])
		if materials.size() >= 2:
			var wall_material := materials[0] as ShaderMaterial
			var roof_material := materials[1] as ShaderMaterial
			checks.append("墙面排除自身投影并启用背光整面判定：%s / %s" % [
				str(bool(wall_material.get_shader_parameter(
					"ignore_self_projected_shadow"))),
				str(bool(wall_material.get_shader_parameter(
					"apply_wall_facing_gate"))),
			])
			checks.append("屋顶排除自身地面投影：%s" % [
				str(bool(roof_material.get_shader_parameter(
					"ignore_self_projected_shadow")))])
			var wall_normal_strength := float(
				wall_material.get_shader_parameter("normal_strength"))
			var roof_normal_strength := float(
				roof_material.get_shader_parameter("normal_strength"))
			checks.append("建筑墙面/屋顶法线强度加深：%s（%.2f / %.2f）" % [
				str(is_equal_approx(wall_normal_strength, 1.15)
					and is_equal_approx(roof_normal_strength, 1.15)),
				wall_normal_strength,
				roof_normal_strength,
			])
			var expected_wall_foot_world_y: float = \
				wall_building.global_position.y \
				+ spring._rain_reflection_building_pivot_offset(
					wall_building).y
			checks.append("路灯对wall按脚线前后受光且roof完全排除：%s" % [
				str(
					bool(wall_material.get_shader_parameter(
						"apply_wall_lamp_front_gate"))
					and bool(wall_material.get_shader_parameter(
						"surface_receive_local_lights"))
					and not bool(roof_material.get_shader_parameter(
						"surface_receive_local_lights"))
					and is_equal_approx(
						float(wall_material.get_shader_parameter(
							"wall_foot_world_y")),
						expected_wall_foot_world_y))])
			checks.append("墙面整面渐变宽度已写入材质：%s（%.3f）" % [
				str(is_equal_approx(
					float(wall_material.get_shader_parameter(
						"wall_facing_softness")),
					softness)),
				float(wall_material.get_shader_parameter(
					"wall_facing_softness")),
			])
			var wall_rect: Vector4 = wall_material.get_shader_parameter(
				"wall_shadow_rect_uv")
			checks.append("墙面启用太阳长度与角度驱动的回正剪切：%s" % [
				str(
					bool(wall_material.get_shader_parameter(
						"apply_wall_shadow_projection"))
					and not bool(roof_material.get_shader_parameter(
						"apply_wall_shadow_projection"))
					and wall_rect.is_finite()
					and wall_rect.z > wall_rect.x
					and wall_rect.w > wall_rect.y)
			])
			checks.append("墙面判定区使用建筑专属太阳阴影通道：%s" % [
				str(
					not spring.rig.building_sun_pass.is_empty()
					and spring.rig.get_building_sun_texture() != null
					and wall_material.get_shader_parameter(
						"building_sun_shadow_texture") \
						== spring.rig.get_building_sun_texture())
			])
			var wall_foot_uv := float(wall_material.get_shader_parameter(
				"surface_foot_uv_y"))
			var wall_layers: Dictionary = wall_building.data.get(
				"sprite_layers", {})
			var wall_region: Array = wall_layers.get(
				"wall_region_px", [0.0, 0.0, 1.0, 240.0])
			var wall_canvas: Array = wall_layers.get(
				"canvas", [1.0, 256.0])
			var expected_wall_foot_uv := (
				float(wall_region[1]) + float(wall_region[3])) \
				/ maxf(float(wall_canvas[1]), 1.0)
			checks.append("墙面接入角色太阳阴影并在墙底接缝连续：%s" % [
				str(
					bool(wall_material.get_shader_parameter(
						"apply_player_sun_shadow"))
					and wall_material.get_shader_parameter(
						"player_sun_shadow_texture") \
						== spring.rig.get_player_sun_texture()
					and is_equal_approx(
						float(wall_material.get_shader_parameter(
							"player_wall_shadow_height_px")),
						44.0)
					and is_equal_approx(wall_foot_uv, expected_wall_foot_uv))
			])
		var lodge: Building = null
		for building in main.get_node("World").buildings:
			if building.id == "lodge_ordinary":
				lodge = building
				break
		var world := main.get_node("World")
		var terrain_material := lodge.ground_terrain.material as ShaderMaterial \
			if lodge != null and lodge.ground_terrain != null else null
		var previous_view := int(world.view_mode)
		var chunk_visible := lodge.render_chunk_visible() \
			if lodge != null else false
		world.set_view_mode(World.ViewMode.ROOF)
		var roof_visible := (
			lodge.ground_terrain.visible == chunk_visible
			) if lodge != null and lodge.ground_terrain != null else false
		world.set_view_mode(World.ViewMode.INTERIOR)
		var interior_hidden := not lodge.ground_terrain.visible \
			if lodge != null and lodge.ground_terrain != null else false
		world.set_view_mode(World.ViewMode.GROUND)
		var ground_hidden := not lodge.ground_terrain.visible \
			if lodge != null and lodge.ground_terrain != null else false
		world.set_view_mode(previous_view)
		checks.append("新增 ground 地形层仅屋顶视图显示：%s（%s / %s / %s）" % [
			str(roof_visible and interior_hidden and ground_hidden),
			str(roof_visible),
			str(interior_hidden),
			str(ground_hidden),
		])
		checks.append("ground 层使用地面光照材质：%s" % [
			str(
				terrain_material != null
				and spring.ground_materials.has(terrain_material)
				and terrain_material.shader != null
				and terrain_material.shader.resource_path.ends_with(
					"spring_tile.gdshader")
				and terrain_material.get_shader_parameter(
					"normal_texture") != null)])
		checks.append("建筑 ground 地形法线强度加深：%s（%.2f）" % [
			str(terrain_material != null
				and is_equal_approx(
					float(terrain_material.get_shader_parameter(
						"normal_strength")),
					1.15)),
			float(terrain_material.get_shader_parameter(
				"normal_strength")) if terrain_material != null else -1.0,
		])
		var world_node := main.get_node("World")
		var grass_material := world_node.lawn_field.get_field_material() \
			as ShaderMaterial
		var path_material := world_node.ground_path.material as ShaderMaterial
		var grass_shadow_ok: bool = grass_material != null \
			and path_material != null \
			and float(grass_material.get_shader_parameter(
				"grass_noise_shadow_strength")) > 0.0 \
			and is_zero_approx(float(path_material.get_shader_parameter(
				"grass_noise_shadow_strength"))) \
			and grass_material.get_shader_parameter(
				"grass_noise_shadow_texture") != null
		var grass_seed_a: Dictionary = \
			spring._grass_noise_shadow_seed_for_day(15)
		var grass_seed_b: Dictionary = \
			spring._grass_noise_shadow_seed_for_day(16)
		var grass_seed_a_offset: Vector2 = grass_seed_a["offset"]
		var grass_seed_b_offset: Vector2 = grass_seed_b["offset"]
		var grass_shadow_random_ok: bool = \
			not grass_seed_a_offset.is_equal_approx(grass_seed_b_offset) \
			and not is_equal_approx(
				float(grass_seed_a["rotation"]),
				float(grass_seed_b["rotation"])) \
			and not is_equal_approx(
				float(grass_seed_a["scale_px"]),
				float(grass_seed_b["scale_px"]))
		checks.append("草地专用随机噪波阴影：%s｜每日随机化：%s" % [
			str(grass_shadow_ok),
			str(grass_shadow_random_ok),
		])
		spring._update_window_effects(
			midnight,
			spring._sun_to_screen_direction(1.0),
			1.0)
		var portal_entry: Dictionary = spring.portal_entries.get(lodge, {})
		var emission_materials: Array = portal_entry.get(
			"emission_materials", [])
		var lodge_window_sprites: Array = portal_entry.get(
			"emission_sprites", [])
		if not lodge_window_sprites.is_empty() and spring.camera != null:
			var first_window := lodge_window_sprites[0] as Sprite2D
			if first_window != null:
				spring.camera.position = first_window.global_position
				spring.camera.force_update_scroll()
				await get_tree().process_frame
				spring._update_window_effects(
					midnight,
					spring._sun_to_screen_direction(1.0),
					1.0)
				spring._lamp_selected_realtime.clear()
				spring._lamp_selection_cooldown = 0.0
		var lamp_config: Dictionary = DataRegistry.get_building(
			"street_lamp").get("street_lamp_lighting", {})
		var lamp_color := Color.from_string(
			str(lamp_config.get("color", "#ffd36a")),
			Color("#ffd36a"))
		var expected_spill_range := 34.0
		var expected_spill_energy := float(
			lamp_config.get("player_energy", 2.6)) * 0.02
		var expected_spill_height := float(
			lamp_config.get("height_px", 44.0))
		var expected_head_energy := float(
			lamp_config.get("glow_energy", 1.0)) * 0.15 * 0.4
		var window_lamp_state: Dictionary = spring._update_lamp_state(
			1.0,
			float(midnight["sun_energy"]))
		spring._update_surface_parameters(
			midnight,
			spring._sun_to_screen_direction(1.0),
			window_lamp_state,
			0.0,
			1.0,
			true)
		var shadow_count := int(window_lamp_state.get("shadow_count", 0))
		var window_light_indices: Array[int] = []
		var all_lights: Array = window_lamp_state.get("lights", [])
		for index in range(all_lights.size()):
			var light_spec: Dictionary = all_lights[index]
			if bool(light_spec.get("window_light", false)):
				window_light_indices.append(index)
		var window_light_ok := window_light_indices.size() >= 2 \
			and emission_materials.size() >= 2
		var window_cutoff_flags := PackedFloat32Array()
		var window_cutoff_ys := PackedFloat32Array()
		var window_cutoff_fades := PackedFloat32Array()
		var window_owner_tokens := PackedFloat32Array()
		var lodge_wall_token := 0.0
		if lodge != null and lodge.wall_texture != null \
				and lodge.wall_texture.material is ShaderMaterial:
			lodge_wall_token = float(
				(lodge.wall_texture.material as ShaderMaterial)
					.get_shader_parameter("surface_building_token"))
		if not spring.ground_materials.is_empty():
			var ground_material := spring.ground_materials[0] as ShaderMaterial
			window_cutoff_flags = PackedFloat32Array(
				ground_material.get_shader_parameter(
					"local_light_window_flags"))
			window_cutoff_ys = PackedFloat32Array(
				ground_material.get_shader_parameter(
					"local_light_window_cutoff_ys"))
			window_cutoff_fades = PackedFloat32Array(
				ground_material.get_shader_parameter(
					"local_light_window_cutoff_fades"))
			window_owner_tokens = PackedFloat32Array(
				ground_material.get_shader_parameter(
					"local_light_window_owner_tokens"))
		var window_positions: Array[Vector2] = []
		for sprite_value in lodge_window_sprites:
			var window_sprite := sprite_value as Sprite2D
			if window_sprite != null:
				window_positions.append(window_sprite.global_position)
		if window_light_ok:
			var emission_material := emission_materials[0] as ShaderMaterial
			var emission_sprite := portal_entry.get(
				"emission_sprites", [])[0] as Sprite2D
			var emission_color := emission_material.get_shader_parameter(
				"emission_color") as Color
			window_light_ok = emission_color.is_equal_approx(lamp_color) \
				and is_equal_approx(
					float(emission_material.get_shader_parameter(
						"emission_energy")),
					expected_head_energy) \
				and is_equal_approx(
					emission_sprite.scale.x * 64.0,
					19.0)
			for light_index in window_light_indices:
				var light_spec: Dictionary = all_lights[light_index]
				var matches_window_position := false
				for window_position in window_positions:
					if (light_spec["position"] as Vector2).is_equal_approx(
							window_position):
						matches_window_position = true
						break
				window_light_ok = window_light_ok \
					and light_index >= shadow_count \
					and matches_window_position \
					and (light_spec["color"] as Color).is_equal_approx(
						lamp_color) \
					and is_equal_approx(
						float(light_spec["energy"]),
						expected_spill_energy) \
					and is_equal_approx(
						float(light_spec["range"]),
						expected_spill_range) \
					and is_equal_approx(
						float(light_spec["attenuation_range"]),
						expected_spill_range * 2.0) \
					and is_equal_approx(
						float(light_spec["attenuation_power"]),
						4.0) \
					and is_equal_approx(
						float(light_spec["attenuation_curve"]),
						2.0) \
					and is_equal_approx(
						float(light_spec["ground_ellipse_aspect"]),
						1.0) \
					and is_equal_approx(
						float(light_spec["height"]),
						expected_spill_height) \
					and light_index < window_cutoff_flags.size() \
					and is_equal_approx(
						window_cutoff_flags[light_index],
						1.0) \
					and light_index < window_cutoff_ys.size() \
					and is_equal_approx(
						window_cutoff_ys[light_index],
						float(light_spec.get("window_cutoff_y", -1.0))) \
					and light_index < window_cutoff_fades.size() \
					and window_cutoff_fades[light_index] > 0.0 \
					and light_index < window_owner_tokens.size() \
					and is_equal_approx(
						window_owner_tokens[light_index],
						lodge_wall_token)
		checks.append("窗户地面光已恢复：%s（%d 盏）" % [
			str(window_light_ok),
			window_light_indices.size(),
		])
		var original_window_light: Dictionary = spring.get_lighting_tuning()
		spring.set_lighting_tuning("window_head_brightness", 1.0)
		spring._update_window_effects(
			midnight,
			spring._sun_to_screen_direction(1.0),
			1.0)
		var bright_window_energy := float(
			(emission_materials[0] as ShaderMaterial).get_shader_parameter(
				"emission_energy"))
		spring.set_lighting_tuning("window_head_brightness", 0.5)
		spring._update_window_effects(
			midnight,
			spring._sun_to_screen_direction(1.0),
			1.0)
		var dim_window_energy := float(
			(emission_materials[0] as ShaderMaterial).get_shader_parameter(
				"emission_energy"))
		spring.set_lighting_tuning("window_head_brightness", 0.5)
		spring.set_lighting_tuning("window_head_opacity", 0.3)
		spring._update_window_effects(
			midnight,
			spring._sun_to_screen_direction(1.0),
			1.0)
		var opaque_window_energy := float(
			(emission_materials[0] as ShaderMaterial).get_shader_parameter(
				"emission_energy"))
		spring.set_lighting_tuning("window_head_opacity", 0.15)
		spring._update_window_effects(
			midnight,
			spring._sun_to_screen_direction(1.0),
			1.0)
		var transparent_window_energy := float(
			(emission_materials[0] as ShaderMaterial).get_shader_parameter(
				"emission_energy"))
		spring.lighting_tuning = original_window_light
		spring._update_window_effects(
			midnight,
			spring._sun_to_screen_direction(1.0),
			1.0)
		checks.append("F10 窗头亮度 / 透明度滑杆实时生效：%s（%.3f → %.3f / %.3f → %.3f）" % [
			str(
				bright_window_energy > dim_window_energy * 1.8
				and opaque_window_energy > transparent_window_energy * 1.8),
			bright_window_energy,
			dim_window_energy,
			opaque_window_energy,
			transparent_window_energy,
		])
		var lamp_z_ok := true
		for building in main.get_node("World").buildings:
			var lamp_glow := spring.lamp_glows.get(building) as Sprite2D
			if lamp_glow != null and lamp_glow.z_index < 2:
				lamp_z_ok = false
		checks.append("灯头光层级：窗户在角色后方 %s｜路灯头盖住角色 %s" % [
			str(lodge.window_leak_root != null
				and lodge.window_leak_root.z_index == 0),
			str(lamp_z_ok),
		])
	var no_interior_window_light := true
	for building in main.get_node("World").buildings:
		if building.interior != null \
				and building.interior.get_node_or_null(
					"WindowSunProjection") != null:
			no_interior_window_light = false
			break
	var raw_window_candidates: Array = spring.call(
		"_collect_window_light_candidates",
		23.0,
		0.0,
		spring.camera.global_position if spring.camera != null else Vector2.ZERO)
	var raw_window_count := raw_window_candidates.size()
	if not raw_window_candidates.is_empty() and spring.camera != null:
		var focus_position: Vector2 = raw_window_candidates[0].get(
			"position",
			spring.camera.global_position)
		spring.camera.position = focus_position
		spring.camera.force_update_scroll()
	spring._lamp_selected_realtime.clear()
	spring._lamp_selection_cooldown = 0.0
	var night_lamp_state: Dictionary = spring._update_lamp_state(23.0, 0.0)
	var has_window_ground_light := false
	for light in night_lamp_state.get("lights", []):
		if bool(light.get("window_light", false)):
			has_window_ground_light = true
			break
	checks.append("室内窗户射线已移除、窗户地面光已恢复：%s｜%s" % [
		str(no_interior_window_light),
		"%s（候选 %d）" % [
			str(has_window_ground_light),
			raw_window_count,
		],
	])
	var lodging_light_building: Building = null
	for building in main.get_node("World").buildings:
		if building.is_lodging() \
				and spring.interior_materials.has(building):
			lodging_light_building = building
			break
	if lodging_light_building != null:
		var guests_backup: Array = lodging_light_building.guests.duplicate()
		var visitors_backup: Array = lodging_light_building.visitors.duplicate()
		var progress_backup := GameClock.progress
		var phase_backup := GameClock.phase
		var paused_backup := GameClock.paused
		lodging_light_building.guests.clear()
		lodging_light_building.visitors.clear()
		GameClock.phase = GameClock.Phase.RUNNING
		GameClock.paused = false
		GameClock.progress = (12.0 - GameClock.DAY_START_HOUR) / 24.0
		var light_state: Dictionary = spring._sample_light_state(12.0)
		spring._update_interior_lighting(light_state, true)
		var lodging_material: ShaderMaterial = \
			spring.interior_materials.get(lodging_light_building)
		var energy_without_guest := float(lodging_material.get_shader_parameter(
			"interior_light_energy"))
		var guest_probe := Node2D.new()
		lodging_light_building.interior.add_child(guest_probe)
		lodging_light_building.guests.append(guest_probe)
		spring._update_interior_lighting(light_state, true)
		var energy_with_guest := float(lodging_material.get_shader_parameter(
			"interior_light_energy"))
		GameClock.progress = GameClock.SETTLE_PROGRESS
		spring._update_interior_lighting(light_state, true)
		var energy_after_midnight := float(
			lodging_material.get_shader_parameter(
				"interior_light_energy"))
		lodging_light_building.guests.clear()
		lodging_light_building.guests.append_array(guests_backup)
		lodging_light_building.visitors.append_array(visitors_backup)
		guest_probe.queue_free()
		GameClock.progress = progress_backup
		GameClock.phase = phase_backup
		GameClock.paused = paused_backup
		spring._update_interior_lighting(light_state, true)
		checks.append("度假屋整体室内光仅在住客进入后开启且 24 点后关闭：%s（%.2f / %.2f / %.2f）" % [
			str(is_zero_approx(energy_without_guest)
				and energy_with_guest > 0.5
				and is_zero_approx(energy_after_midnight)),
			energy_without_guest,
			energy_with_guest,
			energy_after_midnight,
		])

	var failed := 0
	for line in checks:
		print("[weather-event-check] %s" % line)
		if line.contains("false"):
			failed += 1
	print("[weather-event-check] result: %s (failed %d)" % [
		"PASS" if failed == 0 else "FAIL",
		failed,
	])
	get_tree().quit(0 if failed == 0 else 1)


func _profile_phase_center(profile: Dictionary, phase_id: String) -> float:
	for phase in profile.get("phase_windows", profile.get("phases", [])):
		if str(phase.get("id", "")) != phase_id:
			continue
		var start := float(phase.get("start_hour", 0.0))
		var end := float(phase.get("end_hour", start + 1.0))
		if end <= start:
			end += 24.0
		return fposmod(start + (end - start) * 0.5, 24.0)
	return float(profile.get("solar_noon_hour", 12.0))
