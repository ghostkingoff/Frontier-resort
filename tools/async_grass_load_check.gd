extends Node
## Run: godot --headless --path . res://tools/async_grass_load_check.tscn -- --force-async-grass

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _ready() -> void:
	SaveManager.read_only = true
	var main := MAIN_SCENE.instantiate()
	add_child(main)
	await get_tree().process_frame
	var world := get_tree().get_first_node_in_group("world") as World
	if world == null:
		_fail("world missing")
		return
	var fade_at_start := main.get_node_or_null("EntryFade") != null
	var grass_started_deferred := world.is_grass_loading() \
		or world.is_grass_loaded()
	var started := Time.get_ticks_msec()
	var waited_frames := 0
	while not world.is_grass_loaded() and waited_frames < 900:
		waited_frames += 1
		await get_tree().process_frame
	var load_seconds := float(Time.get_ticks_msec() - started) / 1000.0
	if not world.is_grass_loaded():
		_fail("grass field did not finish loading")
		return
	var field := world.grass_field
	if field == null or field.debug_instance_count() <= 0:
		_fail("grass field generated no instances")
		return
	var lighting := main.get_node_or_null("SpringWorldLighting") \
		as SpringWorldLighting
	if lighting == null \
			or not lighting.ground_materials.has(
				field.get_base_material()) \
			or not lighting.surface_materials.has(
				field.get_blade_material()):
		_fail("grass materials were not registered after async load")
		return
	var fade_deadline := Time.get_ticks_msec() + 5000
	while main.get_node_or_null("EntryFade") != null \
			and Time.get_ticks_msec() < fade_deadline:
		await get_tree().process_frame
	var fade_finished := main.get_node_or_null("EntryFade") == null
	var passed := fade_at_start \
		and grass_started_deferred \
		and fade_finished \
		and is_equal_approx(main.ENTRY_FADE_SECONDS, 3.0)
	print("[async-grass-check] fade_start=%s grass_deferred=%s fade_done=%s instances=%d load=%.2fs frames=%d result=%s" % [
		str(fade_at_start),
		str(grass_started_deferred),
		str(fade_finished),
		field.debug_instance_count(),
		load_seconds,
		waited_frames,
		"PASS" if passed else "FAIL",
	])
	get_tree().quit(0 if passed else 1)


func _fail(reason: String) -> void:
	push_error("[async-grass-check] %s" % reason)
	get_tree().quit(1)
