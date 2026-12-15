extends Node

const MOON_CYCLE_SCRIPT := preload(
	"res://scripts/lighting_v2/moon_cycle.gd")
const SEASON_LIGHT_PROFILE_SCRIPT := preload(
	"res://scripts/lighting_v2/season_light_profile.gd")
const SPRING_WORLD_LIGHTING_SCRIPT := preload(
	"res://scripts/lighting_v2/spring_world_lighting.gd")


func _ready() -> void:
	var checks: Array[String] = []
	var day_backup := GameState.day
	var progress_backup := GameClock.progress
	var paused_backup := GameClock.paused
	var phase_backup := GameClock.phase
	var speed_backup := GameClock.speed
	GameClock.paused = false
	GameClock.phase = GameClock.Phase.RUNNING
	GameClock.speed = GameClock.Speed.X1

	var cycle = MOON_CYCLE_SCRIPT.new()
	var expected_ids := [
		"new_moon",
		"waxing_crescent",
		"first_quarter",
		"waxing_gibbous",
		"full_moon",
		"waning_gibbous",
		"last_quarter",
		"waning_crescent",
	]
	var representative_days := [1, 5, 9, 13, 17, 21, 25, 29]
	var sequence_ok := true
	for index in range(representative_days.size()):
		var phase: Dictionary = cycle.phase_for_day(
			int(representative_days[index]))
		if str(phase.get("id", "")) != str(expected_ids[index]):
			sequence_ok = false
			break
	checks.append("第 1 天起按 29.530588 天运行八个连续月相：%s" % [
		str(sequence_ok)])
	var forced_full: Dictionary = cycle.sample(
		1,
		0.0,
		12.0,
		false,
		4)
	checks.append("八相可独立覆盖而不改变当前日期：%s（第 1 天 → %s）" % [
		str(str(forced_full.get("moon_phase_id", "")) == "full_moon"
			and float(forced_full.get("moon_energy", 0.0)) > 0.79),
		str(forced_full.get("moon_phase_id", "")),
	])

	var new_moon: Dictionary = cycle.phase_for_day(1)
	checks.append("第 1 天是新月且没有方向月光：%s（%s / %.2f）" % [
		str(
			str(new_moon.get("id", "")) == "new_moon"
			and is_zero_approx(float(new_moon.get("moon_energy", -1.0)))
			and is_zero_approx(float(new_moon.get(
				"moon_illumination",
				-1.0)))),
		str(new_moon.get("id", "")),
		float(new_moon.get("moon_energy", -1.0)),
	])

	var full_midnight: Dictionary = cycle.sample(17, 0.0, 12.0, false)
	checks.append("满月午夜达到八相最高能量并形成冷银白方向光：%s（%.2f / %.1f°）" % [
		str(
			str(full_midnight.get("moon_phase_id", "")) == "full_moon"
			and float(full_midnight.get("moon_energy", 0.0)) > 0.79
			and float(full_midnight.get("moon_altitude_deg", 0.0)) > 25.0),
		float(full_midnight.get("moon_energy", 0.0)),
		float(full_midnight.get("moon_altitude_deg", 0.0)),
	])
	var full_below_horizon: Dictionary = cycle.sample(17, 12.0, 12.0, false)
	checks.append("月亮未升起或已落下时不保留方向月光与月影：%s（%.1f° / %.2f）" % [
		str(
			float(full_below_horizon.get("moon_altitude_deg", -1.0)) <= 0.0
			and is_zero_approx(float(full_below_horizon.get(
				"moon_energy",
				-1.0)))
			and is_zero_approx(float(full_below_horizon.get(
				"shadow_alpha",
				-1.0)))),
		float(full_below_horizon.get("moon_altitude_deg", -1.0)),
		float(full_below_horizon.get("shadow_alpha", -1.0)),
	])
	var full_snow: Dictionary = cycle.sample(17, 0.0, 12.0, true)
	checks.append("积雪提高曝光、月影与冷色反弹光：%s（%.2f / %.2f / %.2f）" % [
		str(
			is_equal_approx(float(full_snow.get("exposure", 0.0)), 0.24)
			and is_equal_approx(
				float(full_snow.get("shadow_alpha", 0.0)),
				0.22)
			and is_equal_approx(
				float(full_snow.get("bounce_energy", 0.0)),
				0.14)
			and (full_snow.get("bounce_color") as Color).is_equal_approx(
				Color("#8FA9C0"))),
		float(full_snow.get("exposure", 0.0)),
		float(full_snow.get("shadow_alpha", 0.0)),
		float(full_snow.get("bounce_energy", 0.0)),
	])

	var lighting = SPRING_WORLD_LIGHTING_SCRIPT.new()
	lighting.season_light_profile = SEASON_LIGHT_PROFILE_SCRIPT.new()
	lighting.moon_cycle = MOON_CYCLE_SCRIPT.new()
	lighting.config = {}
	WorldWeather.clear_weather_events()
	GameState.day = 17
	lighting._snow_cover_amount = 0.0
	lighting._moon_visibility = 1.0
	var base_night: Dictionary = lighting._sample_light_state(0.0)
	var moon_state: Dictionary = lighting._moon_adjusted_light_state(
		base_night,
		0.0,
		0.0)
	checks.append("月光独立于 sun_energy，并由 direct_* 驱动现有 Shader：%s（太阳 %.2f / 月光 %.2f / 阴影 %.2f）" % [
		str(
			is_zero_approx(float(moon_state.get("sun_energy", -1.0)))
			and str(moon_state.get("direct_kind", "")) == "moon"
			and float(moon_state.get("direct_energy", 0.0)) > 0.79
			and is_equal_approx(
				float(moon_state.get("direct_shadow_alpha", 0.0)),
				0.16)),
		float(moon_state.get("sun_energy", -1.0)),
		float(moon_state.get("direct_energy", 0.0)),
		float(moon_state.get("direct_shadow_alpha", 0.0)),
	])

	lighting._moon_visibility = 1.0
	var base_noon: Dictionary = lighting._sample_light_state(12.0)
	var sun_state: Dictionary = lighting._moon_adjusted_light_state(
		base_noon,
		12.0,
		0.0)
	checks.append("白天保持太阳方向光且不叠加月光：%s（%s / %.2f）" % [
		str(
			str(sun_state.get("direct_kind", "")) == "sun"
			and float(sun_state.get("direct_energy", 0.0)) > 0.0
			and not bool(sun_state.get("night_moon_enabled", true))),
		str(sun_state.get("direct_kind", "")),
		float(sun_state.get("direct_energy", 0.0)),
	])
	var jumped_night: Dictionary = lighting._moon_adjusted_light_state(
		base_night,
		0.0,
		0.0)
	checks.append("调试或读档大幅跳时直接对齐当前月光，不卡在淡入起点：%s（%.2f）" % [
		str(
			str(jumped_night.get("direct_kind", "")) == "moon"
			and is_equal_approx(
				float(jumped_night.get("moon_visibility", 0.0)),
				1.0)),
		float(jumped_night.get("moon_visibility", 0.0)),
	])

	var blocker_rules_ok := true
	for blocker_test in [
		["rain", 0.5],
		["snow", 0.5],
		["fog", 0.625],
	]:
		var type_id := str(blocker_test[0])
		WorldWeather.clear_weather_events()
		WorldWeather.trigger_weather_event(type_id, "small", 4.0)
		blocker_rules_ok = blocker_rules_ok \
			and lighting._active_moon_weather_blocker() == type_id \
			and is_equal_approx(
				lighting._moon_fade_out_hours(type_id),
				float(blocker_test[1]))
	WorldWeather.clear_weather_events()
	checks.append("雨、雪、雾作为硬遮挡并使用对应淡出时长：%s" % [
		str(blocker_rules_ok)])

	WorldWeather.trigger_weather_event("cloud", "small", 4.0)
	lighting._moon_sample_day = GameState.day
	lighting._moon_sample_hour = 0.0
	lighting._moon_visibility = 1.0
	WorldWeather.set_weather_event_remaining_hours("cloud", 1.5)
	var small_cloud: Dictionary = lighting._moon_adjusted_light_state(
		base_night,
		0.0,
		0.0)
	WorldWeather.clear_weather_events()
	WorldWeather.trigger_weather_event("cloud", "large", 4.0)
	WorldWeather.set_weather_event_remaining_hours("cloud", 1.5)
	lighting._moon_sample_day = GameState.day
	lighting._moon_sample_hour = 0.0
	lighting._moon_visibility = 1.0
	var large_cloud: Dictionary = lighting._moon_adjusted_light_state(
		base_night,
		0.0,
		0.0)
	var small_cloud_energy := float(small_cloud.get(
		"moon_energy",
		0.0))
	var large_cloud_energy := float(large_cloud.get(
		"moon_energy",
		0.0))
	checks.append("云事件按尺寸梯度保留月光而非完全压没：%s（小 %.3f / 大 %.3f）" % [
		str(
			bool(small_cloud.get("night_moon_enabled", false))
			and bool(large_cloud.get("night_moon_enabled", false))
			and small_cloud_energy > large_cloud_energy
			and large_cloud_energy > 0.0),
		small_cloud_energy,
		large_cloud_energy,
	])
	WorldWeather.clear_weather_events()
	lighting._moon_visibility = 0.0
	lighting._moon_sample_day = -1
	lighting._moon_sample_hour = -INF
	var restored: Dictionary = lighting._moon_adjusted_light_state(
		base_night,
		0.0,
		0.0)
	checks.append("无云时恢复完整月光：%s（%.2f）" % [
		str(
			str(restored.get("moon_weather_blocker", "x")) == ""
			and float(restored.get("moon_energy", 0.0)) > small_cloud_energy),
		float(restored.get("moon_energy", 0.0)),
	])

	WorldWeather.clear_weather_events()
	var dawn_profile: Dictionary = lighting.season_light_profile.current_profile()
	var horizon_hour := float(dawn_profile.get(
		"sunrise_horizon_hour",
		float(dawn_profile.get("sunrise_hour", 6.0))))
	var fade_hours := 10.0 / 60.0
	var before_horizon: Dictionary = lighting._sample_light_state(
		horizon_hour - 0.001)
	var middle_dawn_hour := horizon_hour + fade_hours * 0.5
	var end_dawn_hour := horizon_hour + fade_hours
	var middle_dawn: Dictionary = lighting._sample_light_state(
		middle_dawn_hour)
	var end_dawn: Dictionary = lighting._sample_light_state(end_dawn_hour)
	var middle_raw: Dictionary = lighting.season_light_profile.sample_phase_values(
		middle_dawn_hour, dawn_profile)
	var end_raw: Dictionary = lighting.season_light_profile.sample_phase_values(
		end_dawn_hour, dawn_profile)
	var sunrise_fade_ok := is_zero_approx(float(
			before_horizon.get("sun_energy", -1.0))) \
		and is_equal_approx(
			float(middle_dawn.get("sun_energy", 0.0)),
			float(middle_raw.get("sun_energy", 0.0)) * 0.5) \
		and is_equal_approx(
			float(end_dawn.get("sun_energy", 0.0)),
			float(end_raw.get("sun_energy", 0.0))) \
		and float(end_dawn.get("sun_energy", 0.0)) > 0.0
	checks.append("日出太阳能量从地平线起用 10 游戏分钟渐亮：%s（地平线 %.3f，0→%.3f→%.3f）" % [
		str(sunrise_fade_ok),
		horizon_hour,
		float(middle_dawn.get("sun_energy", 0.0)),
		float(end_dawn.get("sun_energy", 0.0)),
	])

	lighting._moon_visibility = 1.0
	lighting._moon_dawn_fade_remaining_hours = 0.0
	lighting._moon_dawn_fade_rate = 0.0
	lighting._moon_sample_day = GameState.day
	lighting._moon_sample_hour = 11.99
	var dawn_fade_sequence: Array[float] = []
	var final_dawn_state: Dictionary = {}
	for _step in range(5):
		final_dawn_state = lighting._moon_adjusted_light_state(
			base_noon, 12.0, 2.0)
		dawn_fade_sequence.append(float(
			final_dawn_state.get("moon_visibility", 0.0)))
	var expected_fade_sequence := [0.8, 0.6, 0.4, 0.2, 0.0]
	var dawn_visibility_ok := true
	for index in range(expected_fade_sequence.size()):
		dawn_visibility_ok = dawn_visibility_ok \
			and is_equal_approx(
				dawn_fade_sequence[index],
				float(expected_fade_sequence[index]))
	var moon_dawn_fade_ok := dawn_visibility_ok \
		and str(final_dawn_state.get("direct_kind", "")) == "sun" \
		and is_equal_approx(
			float(final_dawn_state.get("exposure", 0.0)),
			float(base_noon.get("exposure", 0.0)))
	checks.append("日出月光固定用 10 游戏分钟淡出，结束后平滑回到白天曝光：%s（%s）" % [
		str(moon_dawn_fade_ok),
		str(dawn_fade_sequence),
	])

	var morning_from := {
		"exposure": 0.12,
		"sky_energy": 0.002,
		"sky_color": Color("#101724"),
		"sun_energy": 0.0,
		"direct_energy": 0.0,
		"direct_color": Color.BLACK,
		"direct_screen_direction": Vector3(0.0, 0.0, -1.0),
		"direct_kind": "moon",
	}
	var morning_target := {
		"exposure": 0.42,
		"sky_energy": 0.22,
		"sky_color": Color("#68757F"),
		"sun_energy": 0.0,
		"direct_energy": 0.0,
		"direct_color": Color.BLACK,
		"direct_screen_direction": Vector3(-0.8, 0.0, 0.2),
		"direct_kind": "sun",
	}
	lighting._morning_fade_from_state = morning_from.duplicate(true)
	lighting._morning_brighten_remaining_hours = fade_hours
	var morning_mid: Dictionary = lighting._morning_brighten_adjusted_state(
		morning_target, 5.0)
	var morning_end: Dictionary = lighting._morning_brighten_adjusted_state(
		morning_target, 5.0)
	var morning_fade_ok: bool = is_equal_approx(
			float(morning_mid.get("exposure", 0.0)), 0.27) \
		and is_equal_approx(
			float(morning_end.get("exposure", 0.0)), 0.42) \
		and lighting._morning_brighten_remaining_hours <= 0.001
	checks.append("跨夜进入 6 点时环境光固定用 10 游戏分钟从夜间过渡到晨间：%s（%.2f→%.2f→%.2f）" % [
		str(morning_fade_ok),
		float(morning_from["exposure"]),
		float(morning_mid.get("exposure", 0.0)),
		float(morning_end.get("exposure", 0.0)),
	])

	lighting.free()
	GameState.day = day_backup
	GameClock.progress = progress_backup
	GameClock.paused = paused_backup
	GameClock.phase = phase_backup
	GameClock.speed = speed_backup
	WorldWeather.clear_weather_events()

	var failed := 0
	for line in checks:
		var ok := not line.contains("：false")
		print("[moon-lighting-check] %s" % line)
		if not ok:
			failed += 1
	print("[moon-lighting-check] 结果：%s（失败 %d）" % [
		"通过" if failed == 0 else "失败",
		failed,
	])
	get_tree().quit(0 if failed == 0 else 1)
