extends Node

const MAIN_SCENE := preload("res://scenes/main.tscn")


func _ready() -> void:
	SaveManager.read_only = true
	SaveManager.new_game_mode = SaveManager.MODE_FULL_TEST
	var main := MAIN_SCENE.instantiate()
	add_child(main)
	for _frame in range(24):
		await get_tree().process_frame
	var world := get_tree().get_first_node_in_group("world") as World
	if world == null:
		_fail("world missing")
		return
	var manager: Node = world.render_chunk_manager as Node
	var camera := get_viewport().get_camera_2d()
	if manager == null or camera == null:
		_fail("chunk manager or camera missing")
		return
	var grass_field := world.grass_field as GrassField
	camera.set_process(false)
	var reception: Building = null
	for building_value in world.buildings:
		var building := building_value as Building
		if building != null and building.id == "reception":
			reception = building
			break
	if reception == null:
		_fail("reception missing")
		return
	camera.zoom = Vector2(2.8, 2.8)
	camera.position = reception.global_position + Vector2(
		reception.footprint.x * 16.0,
		reception.footprint.y * 16.0)
	camera.force_update_scroll()
	await _wait_frames(4)

	var dimensions_ok: bool = int(manager.CHUNK_CELLS) == 4 \
		and int(manager.CHUNK_SIZE_PX) == 128 \
		and int(manager.debug_entry_count()) > 0 \
		and int(manager.debug_active_chunk_count()) > 0
	var high_zoom_ring_ok: bool = int(manager.render_ring()) == 1
	var active_rect: Rect2 = manager.active_world_rect()
	var viewport_rect: Rect2 = _camera_world_rect(camera)
	var active_cover_ok: bool = active_rect.encloses(
		viewport_rect.grow(-0.01))

	world.set_view_mode(World.ViewMode.ROOF)
	await _wait_frames(2)
	var active_building_ok: bool = reception.render_chunk_visible() \
		and reception.visible \
		and reception.roof_sort_proxy != null \
		and reception.roof_sort_proxy.visible

	var hidden_building: Building = null
	for building_value in world.buildings:
		var building := building_value as Building
		if building == null or not is_instance_valid(building):
			continue
		if not active_rect.intersects(building.render_world_bounds()):
			hidden_building = building
			break
	var hidden_building_ok: bool = hidden_building != null \
		and not hidden_building.render_chunk_visible() \
		and not hidden_building.visible
	if hidden_building != null:
		world.set_view_mode(World.ViewMode.INTERIOR)
		await _wait_frames(2)
		hidden_building_ok = hidden_building_ok \
			and not hidden_building.render_chunk_visible() \
			and not hidden_building.visible
		if hidden_building.interior != null:
			hidden_building_ok = hidden_building_ok \
				and not hidden_building.interior.visible
		world.set_view_mode(World.ViewMode.ROOF)
		await _wait_frames(1)

	var probe := Node2D.new()
	probe.name = "ChunkActorProbe"
	probe.add_to_group("actors")
	world.outdoor_sort.add_child(probe)
	probe.global_position = camera.get_screen_center_position()
	await _wait_frames(2)
	var dynamic_inside_ok: bool = probe.visible
	var far_rect: Rect2 = active_rect
	probe.global_position = Vector2(
		0.0 if far_rect.position.x > world.world_size().x * 0.5
			else world.world_size().x,
		0.0 if far_rect.position.y > world.world_size().y * 0.5
			else world.world_size().y)
	await _wait_frames(2)
	var dynamic_outside_ok: bool = not probe.visible
	probe.queue_free()

	var grass_rect_ok: bool = grass_field != null \
		and grass_field.has_method("set_render_chunk_rect")
	camera.zoom = Vector2(0.7, 0.7)
	camera.force_update_scroll()
	await _wait_frames(8)
	var low_zoom_ring_ok: bool = int(manager.render_ring()) == 0
	var low_zoom_materials_ok: bool = \
		reception.wall_texture == null or reception.wall_texture.visible
	var final_chunk_rect: Rect2i = manager.active_chunk_rect()
	var grass_zero_ok: bool = grass_field != null \
		and is_zero_approx(grass_field._lod_instance_ratio(0.7))
	if grass_field != null:
		for lane_value in grass_field.get("_chunks").values():
			var lane := lane_value as MultiMeshInstance2D
			if lane != null and lane.visible \
					and lane.multimesh != null \
					and lane.multimesh.visible_instance_count > 0:
				grass_zero_ok = false
				break

	var passed: bool = dimensions_ok and high_zoom_ring_ok \
		and active_cover_ok and active_building_ok \
		and hidden_building_ok and dynamic_inside_ok \
		and dynamic_outside_ok and grass_rect_ok \
		and low_zoom_ring_ok and low_zoom_materials_ok and grass_zero_ok
	print("[render-chunk-check] chunk=%dpx entries=%d chunk_range=%s active_chunks=%d active_entries=%d ring=%d active=%s building=%s hidden=%s dynamic=%s/%s grass_rect=%s low_ring=%s low_materials=%s grass0=%s result=%s" % [
		manager.CHUNK_SIZE_PX,
		manager.debug_entry_count(),
		str(final_chunk_rect),
		manager.debug_active_chunk_count(),
		manager.debug_active_entry_count(),
		manager.render_ring(),
		str(active_rect),
		str(active_building_ok),
		str(hidden_building_ok),
		str(dynamic_inside_ok),
		str(dynamic_outside_ok),
		str(grass_rect_ok),
		str(low_zoom_ring_ok),
		str(low_zoom_materials_ok),
		str(grass_zero_ok),
		"PASS" if passed else "FAIL",
	])
	get_tree().quit(0 if passed else 1)


func _wait_frames(count: int) -> void:
	for _frame in range(count):
		await get_tree().process_frame


func _camera_world_rect(camera: Camera2D) -> Rect2:
	var viewport_size := get_viewport().get_visible_rect().size
	var visible_world_size := viewport_size / camera.zoom
	return Rect2(
		camera.get_screen_center_position() - visible_world_size * 0.5,
		visible_world_size)


func _fail(reason: String) -> void:
	push_error("[render-chunk-check] %s" % reason)
	get_tree().quit(1)
