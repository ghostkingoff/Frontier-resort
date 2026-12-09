extends Node2D
## 建造模式：选择建筑 → 半透明预览 → 点击放置。

signal selection_changed(id: String)
signal building_clicked(building)
signal demolish_prompt_requested(building)

var world: Node2D
var selected_id := ""
var paint_kind := ""
var demolish_mode := false
var valid := false

var _ghost: Node2D
var _ghost_content: Node2D
var _ghost_outline: Line2D
var _preview_building: Building
var _water_bed_preview: TileMapLayer
var _water_surface_preview: TileMapLayer
var _water_preview_cell := Vector2i(-9999, -9999)
var _marker: ColorRect
var _marker_label: Label
var _footprint := Vector2i(4, 4)
var _cell := Vector2i.ZERO
var _demolish_drag_cell := Vector2i(-9999, -9999)


func _ready() -> void:
	world = get_tree().get_first_node_in_group("world")
	set_process(false)
	z_index = 4000


func select(id: String) -> void:
	cancel()
	var data := DataRegistry.get_building(id)
	if data.is_empty():
		return
	selected_id = id
	var f: Array = data.get("footprint", [4, 4])
	_footprint = Vector2i(int(f[0]), int(f[1]))
	_build_ghost(data)
	set_process(true)
	selection_changed.emit(id)


func select_ground(kind: String) -> void:
	cancel()
	paint_kind = kind
	_build_ground_ghost(kind)
	set_process(true)
	selection_changed.emit("ground:" + kind)


func select_demolish() -> void:
	cancel()
	demolish_mode = true
	_ensure_marker()
	set_process(true)
	selection_changed.emit("demolish")


func is_demolishing() -> bool:
	return demolish_mode


func is_painting() -> bool:
	return paint_kind != ""


func cancel() -> void:
	selected_id = ""
	paint_kind = ""
	demolish_mode = false
	valid = false
	_demolish_drag_cell = Vector2i(-9999, -9999)
	_clear_ghost()
	if _marker:
		_marker.visible = false
	if _marker_label:
		_marker_label.visible = false
	set_process(false)
	selection_changed.emit("")


func _clear_ghost() -> void:
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_ghost_content = null
	_ghost_outline = null
	_preview_building = null
	_water_bed_preview = null
	_water_surface_preview = null
	_water_preview_cell = Vector2i(-9999, -9999)


func _ensure_marker() -> void:
	if _marker == null:
		_marker = ColorRect.new()
		_marker.color = Color(1.0, 0.3, 0.3, 0.3)
		_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marker.visible = false
		add_child(_marker)
	if _marker_label == null:
		_marker_label = UIKit.label("", 22, Color(1.0, 0.9, 0.9))
		_marker_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marker_label.visible = false
		add_child(_marker_label)


func _build_ghost(data: Dictionary) -> void:
	_create_ghost_root("BuildingPreview")
	_preview_building = Building.new()
	_preview_building.name = "BuildingVisualPreview"
	_ghost_content.add_child(_preview_building)
	_preview_building.setup(data, _cell, world, true)
	_preview_building.position = Vector2.ZERO
	_preview_building.z_index = 0
	_preview_building.set_process(false)
	if _preview_building.ground_face != null:
		_preview_building.ground_face.z_index = -3
	if _preview_building.ground_terrain != null:
		_preview_building.ground_terrain.z_index = -2
	if _preview_building.interior != null:
		_preview_building.interior.z_index = -1
	if _preview_building.roof_root != null:
		_preview_building.roof_root.z_index = 0
	_update_building_preview_layers()
	_add_ghost_outline()
	_update_ghost_visual_state()


func _create_ghost_root(node_name: String) -> void:
	_ghost = Node2D.new()
	_ghost.name = node_name
	_ghost_content = Node2D.new()
	_ghost_content.name = "PreviewContent"
	_ghost.add_child(_ghost_content)
	add_child(_ghost)


func _add_ghost_outline() -> void:
	if _ghost == null:
		return
	_ghost_outline = Line2D.new()
	_ghost_outline.name = "FootprintOutline"
	_ghost_outline.width = 2.0
	_ghost_outline.z_index = 4
	var size := Vector2(
		_footprint.x * World.CELL,
		_footprint.y * World.CELL)
	if is_painting():
		size = Vector2(World.CELL, World.CELL)
	_ghost_outline.points = PackedVector2Array([
		Vector2.ZERO,
		Vector2(size.x, 0.0),
		size,
		Vector2(0.0, size.y),
		Vector2.ZERO,
	])
	_ghost.add_child(_ghost_outline)


func _build_ground_ghost(kind: String) -> void:
	if kind == World.GROUND_WATER:
		_build_water_ghost()
		return
	var tile_cfg := DataRegistry.ground_tile_config(kind)
	var coords: Array = tile_cfg.get("coords", [3, 3])
	_create_ghost_root("GroundPaintPreview")
	var preview := Sprite2D.new()
	preview.name = "GroundTilePreview"
	preview.texture = load(str(tile_cfg.get(
		"atlas", "res://art/generated/field_2x.png")))
	preview.region_enabled = true
	preview.region_rect = Rect2(int(coords[0]) * 32, int(coords[1]) * 32, 32, 32)
	preview.centered = false
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ghost_content.add_child(preview)
	_add_ghost_outline()
	_update_ghost_visual_state()


func _build_water_ghost() -> void:
	_create_ghost_root("WaterChannelPreview")
	_water_bed_preview = TileMapLayer.new()
	_water_bed_preview.name = "WaterBedPreview"
	_water_bed_preview.tile_set = world.water_overlay.tile_set
	_water_bed_preview.material = world.water_overlay.material
	_water_bed_preview.position = Vector2(-World.CELL * 0.5, -World.CELL * 0.5)
	_water_bed_preview.z_index = -1
	_water_bed_preview.collision_enabled = false
	_ghost_content.add_child(_water_bed_preview)
	_water_surface_preview = TileMapLayer.new()
	_water_surface_preview.name = "WaterSurfacePreview"
	_water_surface_preview.tile_set = world.water_surface_overlay.tile_set
	_water_surface_preview.material = world.water_surface_overlay.material
	_water_surface_preview.position = Vector2(
		-World.CELL * 0.5,
		-World.CELL * 0.5)
	_water_surface_preview.z_index = 0
	_water_surface_preview.collision_enabled = false
	_ghost_content.add_child(_water_surface_preview)
	_add_ghost_outline()
	_update_ghost_visual_state()


func _refresh_water_preview_shape(cell: Vector2i) -> void:
	if _water_bed_preview == null or _water_surface_preview == null:
		return
	if cell == _water_preview_cell:
		return
	_water_preview_cell = cell
	_water_bed_preview.clear()
	_water_surface_preview.clear()
	for dy in range(0, 2):
		for dx in range(0, 2):
			var tile := cell + Vector2i(dx, dy)
			var tile_index: int = world.water_overlay_tile_index(tile, cell)
			if tile_index < 0:
				continue
			var local_cell := tile - cell
			var atlas_coords := Vector2i(
				tile_index % 4,
				int(tile_index / 4))
			_water_bed_preview.set_cell(
				local_cell,
				World.WATER_OVERLAY_SOURCE_ID,
				atlas_coords)
			_water_surface_preview.set_cell(
				local_cell,
				World.WATER_OVERLAY_SOURCE_ID,
				atlas_coords)


func ground_cost(kind: String) -> int:
	var costs: Dictionary = DataRegistry.ground_config().get("cost", {})
	return int(costs.get(kind, 0))


func _process(_delta: float) -> void:
	if world == null:
		return
	var mouse := world.get_global_mouse_position()
	var hover: Vector2i = world.world_to_cell(mouse)
	if demolish_mode:
		_cell = hover
		_update_demolish_marker()
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_demolish_drag_cell = Vector2i(-9999, -9999)
		elif _demolish_drag_cell != _cell:
			_demolish_drag_at(_cell)
		return
	if _ghost == null:
		return
	if is_painting():
		_cell = hover
		_ghost.position = world.cell_to_world(_cell)
		valid = world.can_paint_ground(_cell, paint_kind) \
			and GameState.can_afford(ground_cost(paint_kind))
		if paint_kind == World.GROUND_WATER:
			_refresh_water_preview_shape(_cell)
		_update_ghost_visual_state()
		if valid and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_paint_cell(_cell)
		return
	_cell = hover - _footprint / 2
	_ghost.position = world.cell_to_world(_cell)
	valid = world.can_place(_cell, _footprint) and GameState.can_afford(_cost())
	_update_building_preview_layers()
	_update_ghost_visual_state()


func _update_building_preview_layers() -> void:
	if _preview_building == null or _ghost == null:
		return
	_preview_building.apply_view_mode(int(world.view_mode))


func _update_ghost_visual_state() -> void:
	if _ghost_content == null or _ghost_outline == null:
		return
	if is_painting():
		if paint_kind == World.GROUND_WATER:
			_ghost_content.modulate = Color(1.0, 1.0, 1.0, 0.82) \
				if valid else Color(1.0, 0.58, 0.58, 0.52)
		else:
			_ghost_content.modulate = Color(0.6, 1.0, 0.6, 0.55) \
				if valid else Color(1.0, 0.5, 0.5, 0.5)
	else:
		_ghost_content.modulate = Color(1.0, 1.0, 1.0, 0.82) \
			if valid else Color(1.0, 0.8, 0.8, 0.58)
	_ghost_outline.default_color = Color(0.35, 1.0, 0.48, 0.9) \
		if valid else Color(1.0, 0.3, 0.3, 0.95)


func _cost() -> int:
	return int(DataRegistry.get_building(selected_id).get("cost", 0))


func _unhandled_input(event: InputEvent) -> void:
	# 右键：退出建造 / 铺地 / 拆除模式（和 ESC 等价，方便纯鼠标操作）
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if demolish_mode or is_painting() or selected_id != "":
			cancel()
			get_viewport().set_input_as_handled()
		return
	if demolish_mode:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			cancel()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			_handle_demolish_click(world.world_to_cell(world.get_global_mouse_position()))
			get_viewport().set_input_as_handled()
			return
		if event is InputEventScreenTouch and event.pressed:
			var canvas := get_viewport().get_canvas_transform()
			_cell = world.world_to_cell(canvas.affine_inverse() * event.position)
			_handle_demolish_click(_cell)
			get_viewport().set_input_as_handled()
			return
		return
	if is_painting():
		var paint_click := false
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			paint_click = true
		elif event is InputEventScreenTouch and event.pressed:
			var canvas := get_viewport().get_canvas_transform()
			var world_pos: Vector2 = canvas.affine_inverse() * event.position
			_cell = world.world_to_cell(world_pos)
			paint_click = true
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			cancel()
			get_viewport().set_input_as_handled()
			return
		if paint_click:
			_paint_cell(_cell)
			get_viewport().set_input_as_handled()
		return
	if selected_id == "":
		return
	var pressed := false
	var clicked_cell := Vector2i(-9999, -9999)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		pressed = true
		clicked_cell = world.world_to_cell(world.get_global_mouse_position())
	elif event is InputEventScreenTouch and event.pressed:
		# 触摸时以触摸点为准
		var canvas := get_viewport().get_canvas_transform()
		var world_pos: Vector2 = canvas.affine_inverse() * event.position
		clicked_cell = world.world_to_cell(world_pos)
		_cell = world.world_to_cell(world_pos) - _footprint / 2
		valid = world.can_place(_cell, _footprint) and GameState.can_afford(_cost())
		pressed = true
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		cancel()
		get_viewport().set_input_as_handled()
		return
	if pressed:
		var existing: Building = world.building_at(clicked_cell)
		if existing:
			building_clicked.emit(existing)
			get_viewport().set_input_as_handled()
			return
		_try_place()
		get_viewport().set_input_as_handled()


func _try_place() -> void:
	if not valid:
		if world.can_place(_cell, _footprint):
			GameState.notice.emit("资金不足，无法建造 %s" % str(DataRegistry.get_building(selected_id).get("name", "")))
		return
	var cost := _cost()
	var build_data := DataRegistry.get_building(selected_id)
	if GameState.fame < float(build_data.get("unlock_fame", 0)):
		GameState.notice.emit("知名度不足，暂时无法建造 %s" % str(build_data.get("name", "")))
		return
	if not GameState.can_afford(cost):
		GameState.notice.emit("资金不足")
		return
	if not GameState.spend(cost, "建造"):
		return
	var building: Node2D = world.place_building(selected_id, _cell)
	if building:
		GameState.notice.emit("已建造 %s（-%s）" % [str(building.data.get("name", "")), GameState.format_money(cost)])


func _paint_cell(cell: Vector2i) -> void:
	if paint_kind == "":
		return
	if world.is_wall(cell):
		GameState.notice.emit("这里是度假村的围墙，不能铺地面")
		return
	if not world.can_paint_ground(cell, paint_kind):
		return
	var cost := ground_cost(paint_kind)
	if cost > 0 and not GameState.spend(cost, "铺设地面"):
		return
	world.set_ground(cell, paint_kind)


func _update_demolish_marker() -> void:
	var b: Building = world.building_at(_cell)
	if _marker == null or _marker_label == null:
		return
	if b == null:
		if not _can_remove_ground(_cell):
			_marker.visible = false
			_marker_label.visible = false
			return
		_marker.visible = true
		_marker.position = world.cell_to_world(_cell)
		_marker.size = Vector2(World.CELL, World.CELL)
		_marker.color = Color(1.0, 0.25, 0.25, 0.28)
		_marker_label.visible = true
		_marker_label.text = "排干水域，恢复原地块" \
			if world.is_water_cell(_cell) else "拆除地砖 → 荒地"
		_marker_label.position = world.cell_to_world(_cell) + Vector2(0, -36)
		return
	var rect_pos: Vector2 = world.cell_to_world(b.cell)
	_marker.visible = true
	_marker.position = rect_pos
	_marker.size = Vector2(b.footprint) * float(World.CELL)
	var direct := b.can_demolish_directly()
	_marker.color = Color(1.0, 0.25, 0.25, 0.34 if direct else 0.22)
	_marker_label.visible = true
	_marker_label.text = "%s ｜ 返还 %s%s" % [
		b.display_name(), GameState.format_money(b.refund_value()),
		"（点击直接拆除）" if direct else "（点击打开面板确认）"]
	_marker_label.position = rect_pos + Vector2(0, -36)


func _can_remove_ground(cell: Vector2i) -> bool:
	if world.is_wall(cell):
		return false
	if world.is_water_cell(cell):
		return true
	var kind: String = world.ground_type(cell)
	return kind != World.GROUND_WASTELAND


func _demolish_drag_at(cell: Vector2i) -> void:
	_demolish_drag_cell = cell
	if world.building_at(cell) != null or not _can_remove_ground(cell):
		return
	if world.clear_water_cell(cell):
		return
	world.set_ground(cell, World.GROUND_WASTELAND)


func _handle_demolish_click(cell: Vector2i = Vector2i(-9999, -9999)) -> void:
	_cell = cell if cell.x != -9999 else world.world_to_cell(world.get_global_mouse_position())
	var b: Building = world.building_at(_cell)
	if b == null:
		if not _can_remove_ground(_cell):
			return
		var drained: bool = world.is_water_cell(_cell)
		_demolish_drag_at(_cell)
		GameState.notice.emit(
			"已排干水域，恢复原地块" if drained \
				else "已拆除地砖，恢复为荒地")
		_update_demolish_marker()
		return
	if not b.can_demolish_directly():
		demolish_prompt_requested.emit(b)
		return
	var result: Dictionary = world.demolish(b)
	if _marker:
		_marker.visible = false
	if _marker_label:
		_marker_label.visible = false
	GameState.notice.emit("已拆除 %s，返还 %s" % [
		str(result.get("name", "")), GameState.format_money(int(result.get("refund", 0)))])
