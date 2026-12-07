class_name WorldRenderChunkManager
extends Node
## World-space render streaming in fixed 4x4-cell chunks.
##
## Existing CanvasItems stay in their Y-sort parents. The manager only stores
## chunk membership and toggles the top-level render root, so object sorting and
## building view modes remain unchanged.

const CHUNK_CELLS := 4
const CHUNK_SIZE_PX := World.CELL * CHUNK_CELLS
const STATIC_RENDER_GROUP := &"render_chunk_static"
const DYNAMIC_RENDER_GROUP := &"render_chunk_dynamic"
const LOW_ZOOM_CUTOFF := 0.85
const HIGH_ZOOM_RENDER_RING := 1
const LOW_ZOOM_RENDER_RING := 0

var world: World
var _next_entry_id := 1
var _entries: Dictionary = {}
var _chunk_entries: Dictionary = {}
var _canvas_entry_ids: Dictionary = {}
var _building_entry_ids: Dictionary = {}
var _active_entry_ids: Dictionary = {}
var _active_chunks: Dictionary = {}
var _active_rect := Rect2()
var _active_chunk_rect := Rect2i()
var _last_range_key := ""
var _render_ring := HIGH_ZOOM_RENDER_RING


func configure(world_ref: World) -> void:
	world = world_ref
	process_priority = 50
	if not world.building_placed.is_connected(_on_building_placed):
		world.building_placed.connect(_on_building_placed)
	if not world.building_removed.is_connected(_on_building_removed):
		world.building_removed.connect(_on_building_removed)
	if not world.building_proxy_geometry_changed.is_connected(
			_on_building_geometry_changed):
		world.building_proxy_geometry_changed.connect(
			_on_building_geometry_changed)
	if not world.buildings_batch_started.is_connected(
			_on_buildings_batch_started):
		world.buildings_batch_started.connect(_on_buildings_batch_started)
	if not world.buildings_batch_finished.is_connected(
			_on_buildings_batch_finished):
		world.buildings_batch_finished.connect(_on_buildings_batch_finished)
	_rebuild_registry()
	set_process(true)


func _process(_delta: float) -> void:
	if world == null or not is_instance_valid(world):
		return
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var ring := _render_ring_for_zoom(camera.zoom.y)
	var world_rect := _camera_world_rect(camera)
	var range_key := "%d|%s" % [
		ring,
		str(_chunk_range_for_rect(world_rect, ring)),
	]
	if range_key != _last_range_key:
		_last_range_key = range_key
		_render_ring = ring
		_apply_active_range(world_rect, ring)
	_update_dynamic_visibility()


func active_world_rect() -> Rect2:
	return _active_rect


func active_chunk_rect() -> Rect2i:
	return _active_chunk_rect


func render_ring() -> int:
	return _render_ring


func is_world_rect_active(world_rect: Rect2) -> bool:
	return _active_rect.intersects(world_rect)


func debug_entry_count() -> int:
	return _entries.size()


func debug_active_chunk_count() -> int:
	return _active_chunks.size()


func debug_active_entry_count() -> int:
	return _active_entry_ids.size()


func register_static_node(node: CanvasItem) -> void:
	if node == null or not is_instance_valid(node):
		return
	if _canvas_entry_ids.has(node):
		return
	_register_canvas_entry(node, false)


func register_dynamic_node(node: CanvasItem) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.add_to_group(DYNAMIC_RENDER_GROUP)


func _rebuild_registry() -> void:
	for entry in _entries.values():
		_set_entry_visible(entry, true)
	_entries.clear()
	_chunk_entries.clear()
	_canvas_entry_ids.clear()
	_building_entry_ids.clear()
	_active_entry_ids.clear()
	_active_chunks.clear()
	if world == null:
		return
	for building_value in world.buildings:
		var building := building_value as Building
		if building != null and is_instance_valid(building):
			_register_building(building)
	for node in get_tree().get_nodes_in_group(STATIC_RENDER_GROUP):
		var canvas_item := node as CanvasItem
		if canvas_item != null and is_instance_valid(canvas_item):
			_register_canvas_entry(canvas_item, true)
	_last_range_key = ""


func _register_canvas_entry(node: CanvasItem, reveal: bool) -> void:
	var entry_id := _next_entry_id
	_next_entry_id += 1
	var bounds := _canvas_world_bounds(node)
	var entry := {
		"id": entry_id,
		"kind": "canvas",
		"target": node,
		"bounds": bounds,
		"visible": true,
	}
	_entries[entry_id] = entry
	_canvas_entry_ids[node] = entry_id
	_index_entry_chunks(entry, bounds)
	if reveal:
		node.visible = true


func _register_building(building: Building) -> void:
	if building == null or not is_instance_valid(building) \
			or _building_entry_ids.has(building):
		return
	var entry_id := _next_entry_id
	_next_entry_id += 1
	var bounds := building.render_world_bounds()
	var entry := {
		"id": entry_id,
		"kind": "building",
		"target": building,
		"bounds": bounds,
		"visible": building.render_chunk_visible(),
	}
	_entries[entry_id] = entry
	_building_entry_ids[building] = entry_id
	_index_entry_chunks(entry, bounds)


func _index_entry_chunks(entry: Dictionary, bounds: Rect2) -> void:
	var chunks: Array[Vector2i] = []
	var first := Vector2i(
		floori(bounds.position.x / CHUNK_SIZE_PX),
		floori(bounds.position.y / CHUNK_SIZE_PX))
	var last := Vector2i(
		floori(maxf(bounds.end.x - 0.001, bounds.position.x)
			/ CHUNK_SIZE_PX),
		floori(maxf(bounds.end.y - 0.001, bounds.position.y)
			/ CHUNK_SIZE_PX))
	var map_chunks := Vector2i(
		ceili(float(world.grid_size.x) / float(CHUNK_CELLS)),
		ceili(float(world.grid_size.y) / float(CHUNK_CELLS)))
	first.x = clampi(first.x, 0, map_chunks.x - 1)
	first.y = clampi(first.y, 0, map_chunks.y - 1)
	last.x = clampi(last.x, 0, map_chunks.x - 1)
	last.y = clampi(last.y, 0, map_chunks.y - 1)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var chunk := Vector2i(x, y)
			chunks.append(chunk)
			var ids: Array = _chunk_entries.get(chunk, [])
			ids.append(int(entry["id"]))
			_chunk_entries[chunk] = ids
	entry["chunks"] = chunks


func _remove_entry(entry_id: int) -> void:
	var entry: Dictionary = _entries.get(entry_id, {})
	if entry.is_empty():
		return
	_set_entry_visible(entry, true)
	for chunk_value in entry.get("chunks", []):
		var chunk: Vector2i = chunk_value
		var ids: Array = _chunk_entries.get(chunk, [])
		var index := ids.find(entry_id)
		if index >= 0:
			ids.remove_at(index)
		if ids.is_empty():
			_chunk_entries.erase(chunk)
		else:
			_chunk_entries[chunk] = ids
	_entries.erase(entry_id)
	_active_entry_ids.erase(entry_id)
	_canvas_entry_ids.erase(entry.get("target"))
	_building_entry_ids.erase(entry.get("target"))


func _on_building_placed(building_value: Variant) -> void:
	var building := building_value as Building
	if building != null and is_instance_valid(building):
		_register_building(building)
		_last_range_key = ""


func _on_building_removed(building_value: Variant) -> void:
	var building := building_value as Building
	if building == null or not _building_entry_ids.has(building):
		return
	_remove_entry(int(_building_entry_ids[building]))
	_last_range_key = ""


func _on_building_geometry_changed(building_value: Variant) -> void:
	var building := building_value as Building
	if building == null or not _building_entry_ids.has(building):
		return
	var entry_id := int(_building_entry_ids[building])
	_remove_entry(entry_id)
	_register_building(building)
	_last_range_key = ""


func _on_buildings_batch_started() -> void:
	for entry in _entries.values():
		_set_entry_visible(entry, true)
	_entries.clear()
	_chunk_entries.clear()
	_canvas_entry_ids.clear()
	_building_entry_ids.clear()
	_active_entry_ids.clear()
	_active_chunks.clear()


func _on_buildings_batch_finished() -> void:
	call_deferred("_rebuild_registry")


func _apply_active_range(world_rect: Rect2, ring: int) -> void:
	var chunk_range := _chunk_range_for_rect(world_rect, ring)
	_active_chunk_rect = chunk_range
	_active_rect = Rect2(
		Vector2(chunk_range.position) * CHUNK_SIZE_PX,
		Vector2(chunk_range.size) * CHUNK_SIZE_PX)
	_active_chunks.clear()
	var next_active: Dictionary = {}
	for y in range(chunk_range.position.y, chunk_range.end.y):
		for x in range(chunk_range.position.x, chunk_range.end.x):
			var chunk := Vector2i(x, y)
			_active_chunks[chunk] = true
			for entry_id_value in _chunk_entries.get(chunk, []):
				next_active[int(entry_id_value)] = true
	for entry_id_value in _entries.keys():
		var entry_id := int(entry_id_value)
		var entry: Dictionary = _entries.get(entry_id, {})
		if entry.is_empty():
			continue
		var should_show := next_active.has(entry_id) \
			and _active_rect.intersects(entry["bounds"])
		_set_entry_visible(entry, should_show)
	_active_entry_ids = next_active
	if world.grass_field != null:
		world.grass_field.set_render_chunk_rect(_active_rect)


func _update_dynamic_visibility() -> void:
	for node in get_tree().get_nodes_in_group(DYNAMIC_RENDER_GROUP):
		var canvas_item := node as CanvasItem
		if canvas_item == null or not is_instance_valid(canvas_item):
			continue
		canvas_item.visible = _active_rect.intersects(
			_canvas_world_bounds(canvas_item))
	for node in get_tree().get_nodes_in_group("actors"):
		var actor := node as Node2D
		if actor == null or not is_instance_valid(actor):
			continue
		actor.visible = _active_rect.intersects(_actor_world_bounds(actor))


func _render_ring_for_zoom(zoom_value: float) -> int:
	return HIGH_ZOOM_RENDER_RING if zoom_value >= LOW_ZOOM_CUTOFF \
		else LOW_ZOOM_RENDER_RING


func _camera_world_rect(camera: Camera2D) -> Rect2:
	var viewport_size := get_viewport().get_visible_rect().size
	var visible_world_size := viewport_size / Vector2(
		maxf(camera.zoom.x, 0.001),
		maxf(camera.zoom.y, 0.001))
	var camera_rect := Rect2(
		camera.get_screen_center_position() - visible_world_size * 0.5,
		visible_world_size)
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	var screen_size := get_viewport().get_visible_rect().size
	var points := [
		inverse * Vector2.ZERO,
		inverse * Vector2(screen_size.x, 0.0),
		inverse * Vector2(0.0, screen_size.y),
		inverse * screen_size,
	]
	var minimum: Vector2 = points[0]
	var maximum: Vector2 = points[0]
	for point_value in points:
		var point: Vector2 = point_value
		minimum.x = minf(minimum.x, point.x)
		minimum.y = minf(minimum.y, point.y)
		maximum.x = maxf(maximum.x, point.x)
		maximum.y = maxf(maximum.y, point.y)
	return camera_rect.merge(Rect2(minimum, maximum - minimum)).grow(2.0)


func _chunk_range_for_rect(world_rect: Rect2, ring: int) -> Rect2i:
	var map_chunks := Vector2i(
		ceili(float(world.grid_size.x) / float(CHUNK_CELLS)),
		ceili(float(world.grid_size.y) / float(CHUNK_CELLS)))
	var first := Vector2i(
		floori(world_rect.position.x / CHUNK_SIZE_PX) - ring,
		floori(world_rect.position.y / CHUNK_SIZE_PX) - ring)
	var last := Vector2i(
		floori(maxf(world_rect.end.x - 0.001, world_rect.position.x)
			/ CHUNK_SIZE_PX) + ring,
		floori(maxf(world_rect.end.y - 0.001, world_rect.position.y)
			/ CHUNK_SIZE_PX) + ring)
	first.x = clampi(first.x, 0, map_chunks.x - 1)
	first.y = clampi(first.y, 0, map_chunks.y - 1)
	last.x = clampi(last.x, 0, map_chunks.x - 1)
	last.y = clampi(last.y, 0, map_chunks.y - 1)
	return Rect2i(first, last - first + Vector2i.ONE)


func _set_entry_visible(entry: Dictionary, value: bool) -> void:
	if bool(entry.get("visible", true)) == value:
		return
	entry["visible"] = value
	var target: Variant = entry.get("target")
	if not is_instance_valid(target):
		return
	if str(entry.get("kind", "")) == "building":
		(target as Building).set_render_chunk_visible(value)
	else:
		(target as CanvasItem).visible = value


func _actor_world_bounds(actor: Node2D) -> Rect2:
	var sprite := actor.get_node_or_null("Sprite") as Sprite2D
	if sprite != null and sprite.texture != null:
		return _canvas_world_bounds(sprite).grow(24.0)
	return Rect2(actor.global_position - Vector2(64.0, 96.0),
		Vector2(128.0, 144.0))


func _canvas_world_bounds(node: CanvasItem) -> Rect2:
	var accumulator := [Rect2(), false]
	_collect_canvas_bounds(node, accumulator)
	if not bool(accumulator[1]):
		var position := Vector2.ZERO
		if node is Node2D:
			position = (node as Node2D).global_position
		return Rect2(position - Vector2(64.0, 64.0), Vector2(128.0, 128.0))
	var bounds: Rect2 = accumulator[0]
	return bounds.grow(24.0)


func _collect_canvas_bounds(node: CanvasItem, accumulator: Array) -> void:
	if node is Sprite2D:
		var sprite := node as Sprite2D
		if sprite.texture != null:
			var local_rect := sprite.get_rect()
			var corners := [
				sprite.to_global(local_rect.position),
				sprite.to_global(Vector2(
					local_rect.end.x,
					local_rect.position.y)),
				sprite.to_global(Vector2(
					local_rect.position.x,
					local_rect.end.y)),
				sprite.to_global(local_rect.end),
			]
			for corner in corners:
				var point: Vector2 = corner
				if bool(accumulator[1]):
					accumulator[0] = (accumulator[0] as Rect2).expand(point)
				else:
					accumulator[0] = Rect2(point, Vector2.ZERO)
					accumulator[1] = true
	for child in node.get_children():
		if child is CanvasItem:
			_collect_canvas_bounds(child as CanvasItem, accumulator)
