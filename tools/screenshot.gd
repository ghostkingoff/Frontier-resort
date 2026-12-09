extends Node2D
## 画面自检工具：载入主场景，渲染若干帧后把画面存到 .tmp/ 目录。
## 运行：godot --path . res://tools/screenshot.tscn -- --screenshot
## 想看完全测试模式铺满建筑的样子：-- --screenshot --mode=full_test --view=shelves

const OUT_DIR := "res://.tmp"

var main: Node
var frames := 0
var showroom_holder: Node2D
var view_mode := ""      # shelves = 把镜头对准货架区（完全测试模式用）｜ janitor = 保洁工人
var janitor_cam_target: Node2D = null
var grass_footline_marker: Line2D = null
var pine_sort_building: Building = null


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--mode="):
			SaveManager.new_game_mode = arg.split("=")[1]
		elif arg.begins_with("--view="):
			view_mode = arg.split("=")[1]
		elif arg.begins_with("--lighting-quality="):
			ProjectSettings.set_setting("lighting/quality", arg.split("=")[1])
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	var camera: Camera2D = main.get_node("Camera")
	if view_mode == "shelves":
		# 俯瞰完全测试模式的三条横街（相机别再自己把缩放插值回去）
		camera.set_process(false)
		camera.zoom = Vector2(0.55, 0.55)
		camera.position = main.get_node("World").cell_center(Vector2i(64, 26))
	else:
		camera.zoom = Vector2(1.3, 1.3)
		camera.position = main.get_node("World").cell_center(Vector2i(58, 39))
	# 新档自带每种建筑各一栋，这里只补一个展厅引用给面板用
	var world: Node2D = main.get_node("World")
	var showroom: Node2D = null
	for b in world.buildings:
		if b.is_showroom():
			showroom = b
			break
	GameState.add_item("bar_silver", 3)
	GameState.add_item("gem_purple", 2)
	GameState.add_item("rock", 6)
	GameState.add_item("chest_small", 1)
	GameState.money += 5000
	GameState.money_changed.emit(GameState.money)
	PlayerStats.add_consumable("ration", 2)
	PlayerStats.add_consumable("talisman", 1)
	for b in world.buildings:
		b.hire_staff()
	if showroom:
		showroom.add_display("bar_silver", 2)
		showroom.add_display("chest_small", 1)
		showroom_holder = showroom
	_spawn_demo_customers()
	if view_mode == "janitor":
		await _setup_janitor_scene()
	elif view_mode == "grass_footline":
		await _setup_grass_footline_scene()
	elif view_mode == "wasteland":
		await _setup_wasteland_scene()
	elif view_mode == "lawn":
		await _setup_lawn_scene()
	elif view_mode == "labels":
		await _setup_labels_scene()
	elif view_mode == "async_entry":
		await _setup_async_entry_scene()
	elif view_mode == "cloud_shadow":
		await _setup_cloud_shadow_scene()
	elif view_mode == "build_preview":
		await _setup_build_preview_scene()
	elif view_mode == "water_preview":
		await _setup_water_preview_scene()
	elif view_mode == "footprint_ground":
		await _setup_footprint_ground_scene()
	elif view_mode == "pine_sort":
		await _setup_pine_sort_scene()
	elif view_mode == "lamp_cache":
		await _setup_lamp_cache_scene()


func _setup_grass_footline_scene() -> void:
	var scene_world := main.get_node("World") as World
	var player := scene_world.player_avatar
	if player == null:
		get_tree().quit(1)
		return
	var probe_cell := Vector2i(-9999, -9999)
	for y in range(4, scene_world.build_area.end.y):
		for x in range(4, scene_world.build_area.end.x):
			var cell := Vector2i(x, y)
			if scene_world.ground_type(cell) != World.GROUND_WILD:
				continue
			if scene_world.grass_field == null \
					or not scene_world.grass_field.is_cell_eligible(cell):
				continue
			probe_cell = cell
			break
		if probe_cell.x != -9999:
			break
	if probe_cell.x == -9999:
		get_tree().quit(1)
		return
	player.detach_to(scene_world.cell_center(probe_cell))
	player._facing = 0
	player._show_idle_frame(false)
	scene_world.set_view_mode(World.ViewMode.ROOF)
	_set_hour(12.0)
	var hud := main.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(8.0, 8.0)
	camera.position = player.global_position + Vector2(0.0, 2.0)
	var marker_y := player.global_position.y \
		+ World.ACTOR_FOOT_SORT_OFFSET_PX
	grass_footline_marker = Line2D.new()
	grass_footline_marker.name = "FootlineReference"
	grass_footline_marker.z_index = 4000
	grass_footline_marker.width = 1.0
	grass_footline_marker.default_color = Color(1.0, 0.2, 0.15, 0.95)
	grass_footline_marker.add_point(
		Vector2(player.global_position.x - 72.0, marker_y))
	grass_footline_marker.add_point(
		Vector2(player.global_position.x + 72.0, marker_y))
	add_child(grass_footline_marker)


func _setup_wasteland_scene() -> void:
	var scene_world := main.get_node("World") as World
	var origin := Vector2i(-9999, -9999)
	var patch_size := Vector2i(9, 7)
	for y in range(
			scene_world.build_area.position.y,
			scene_world.build_area.end.y - patch_size.y):
		for x in range(
				scene_world.build_area.position.x,
				scene_world.build_area.end.x - patch_size.x):
			var candidate := Vector2i(x, y)
			var clear := true
			for py in range(patch_size.y):
				for px in range(patch_size.x):
					var cell := candidate + Vector2i(px, py)
					if scene_world.occupancy.has(cell) \
							or scene_world.is_wall(cell) \
							or scene_world.is_water_cell(cell):
						clear = false
						break
				if not clear:
					break
			if clear:
				origin = candidate
				break
		if origin.x != -9999:
			break
	if origin.x == -9999:
		get_tree().quit(1)
		return
	for py in range(patch_size.y):
		for px in range(patch_size.x):
			scene_world.set_ground(
				origin + Vector2i(px, py),
				World.GROUND_WASTELAND)
	scene_world.set_view_mode(World.ViewMode.ROOF)
	_set_hour(12.0)
	var hud := main.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	for building_value in scene_world.buildings:
		var building := building_value as Building
		if building != null and building.label != null:
			building.label.visible = false
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(2.2, 2.2)
	camera.position = scene_world.cell_center(
		origin + Vector2i(patch_size.x / 2, patch_size.y / 2))


func _setup_lawn_scene() -> void:
	var scene_world := main.get_node("World") as World
	var origin := Vector2i(-9999, -9999)
	var patch_size := Vector2i(9, 7)
	for y in range(
			scene_world.build_area.position.y,
			scene_world.build_area.end.y - patch_size.y):
		for x in range(
				scene_world.build_area.position.x,
				scene_world.build_area.end.x - patch_size.x):
			var candidate := Vector2i(x, y)
			var clear := true
			for py in range(patch_size.y):
				for px in range(patch_size.x):
					var cell := candidate + Vector2i(px, py)
					if scene_world.occupancy.has(cell) \
							or scene_world.is_wall(cell) \
							or scene_world.is_water_cell(cell):
						clear = false
						break
				if not clear:
					break
			if clear:
				origin = candidate
				break
		if origin.x != -9999:
			break
	if origin.x == -9999:
		get_tree().quit(1)
		return
	for py in range(patch_size.y):
		for px in range(patch_size.x):
			scene_world.set_ground(
				origin + Vector2i(px, py),
				World.GROUND_LAWN)
	scene_world.set_view_mode(World.ViewMode.ROOF)
	_set_hour(12.0)
	var hud := main.get_node_or_null("HUD") as CanvasLayer
	if hud != null:
		hud.visible = false
	for building_value in scene_world.buildings:
		var building := building_value as Building
		if building != null and building.label != null:
			building.label.visible = false
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(4.0, 4.0)
	camera.position = scene_world.cell_center(
		origin + Vector2i(patch_size.x / 2, patch_size.y / 2))


func _setup_labels_scene() -> void:
	var scene_world := main.get_node("World") as World
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(1.3, 1.3)
	camera.position = scene_world.cell_center(Vector2i(58, 39))
	_set_hour(12.0)


func _setup_async_entry_scene() -> void:
	var scene_world := main.get_node("World") as World
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(1.3, 1.3)
	camera.position = scene_world.cell_center(Vector2i(58, 39))
	_set_hour(12.0)


func _setup_cloud_shadow_scene() -> void:
	var scene_world := main.get_node("World") as World
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(1.3, 1.3)
	camera.position = scene_world.cell_center(Vector2i(58, 39))
	_set_hour(10.0)
	WorldWeather.trigger_weather_event("cloud", "large", 24.0)
	GameClock.cycle_length_seconds = 1000000000.0
	GameClock.paused = true
	var lighting := main.get_node_or_null("SpringWorldLighting")
	if lighting != null:
		lighting.call("_update_cloud_shadow", 0.0)
		lighting.set("_cloud_shadow_strength", 1.0)
		lighting.set("_god_ray_visibility", 1.0)
		var hour := 10.0
		var state: Dictionary = lighting.call("_sample_light_state", hour)
		var sun_screen: Vector3 = lighting.call(
			"_sun_to_screen_direction", hour)
		var lamp_state: Dictionary = lighting.call(
			"_update_lamp_state", hour, float(state["sun_energy"]))
		lighting.call(
			"_update_surface_parameters",
			state,
			sun_screen,
			lamp_state,
			0.0,
			hour)
		lighting.call("_update_god_rays", state, sun_screen, 0.0)
		lighting.set_process(false)


func _setup_build_preview_scene() -> void:
	var scene_world := main.get_node("World") as World
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(1.6, 1.6)
	_set_hour(10.0)
	var footprint := Vector2i(6, 4)
	var target_cell := Vector2i(-1, -1)
	for y in range(
			scene_world.build_area.position.y,
			scene_world.build_area.end.y - footprint.y):
		for x in range(
				scene_world.build_area.position.x,
				scene_world.build_area.end.x - footprint.x):
			var candidate := Vector2i(x, y)
			if scene_world.can_place(candidate, footprint):
				target_cell = candidate
				break
		if target_cell.x >= 0:
			break
	if target_cell.x < 0:
		get_tree().quit(1)
		return
	camera.position = scene_world.cell_center(
		target_cell + footprint / 2)
	var build_system := main.get_node("BuildSystem")
	build_system.select("lodge_ordinary")
	build_system.set_process(false)
	build_system._cell = target_cell
	build_system._ghost.position = scene_world.cell_to_world(target_cell)
	build_system.valid = scene_world.can_place(target_cell, footprint)
	build_system.call("_update_building_preview_layers")
	build_system.call("_update_ghost_visual_state")


func _setup_water_preview_scene() -> void:
	var scene_world := main.get_node("World") as World
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(2.2, 2.2)
	_set_hour(10.0)
	var target_cell := Vector2i(-1, -1)
	for y in range(
			mini(scene_world.build_area.position.y + 28,
				scene_world.build_area.end.y - 2),
			mini(scene_world.build_area.position.y + 48,
				scene_world.build_area.end.y - 1)):
		for x in range(
				mini(scene_world.build_area.position.x + 28,
					scene_world.build_area.end.x - 2),
				mini(scene_world.build_area.position.x + 70,
					scene_world.build_area.end.x - 1)):
			var candidate := Vector2i(x, y)
			if scene_world.can_paint_ground(candidate, World.GROUND_WATER) \
					and scene_world.can_paint_ground(
						candidate + Vector2i.LEFT,
						World.GROUND_WATER) \
					and scene_world.can_paint_ground(
						candidate + Vector2i.RIGHT,
						World.GROUND_WATER) \
					and scene_world.can_paint_ground(
						candidate + Vector2i.DOWN,
						World.GROUND_WATER):
				target_cell = candidate
				break
		if target_cell.x >= 0:
			break
	if target_cell.x < 0:
		get_tree().quit(1)
		return
	scene_world.set_ground(target_cell + Vector2i.LEFT, World.GROUND_WATER)
	scene_world.set_ground(target_cell + Vector2i.RIGHT, World.GROUND_WATER)
	scene_world.set_ground(target_cell + Vector2i.DOWN, World.GROUND_WATER)
	camera.position = scene_world.cell_center(target_cell)
	var build_system := main.get_node("BuildSystem")
	build_system.select_ground(World.GROUND_WATER)
	build_system.set_process(false)
	build_system._cell = target_cell
	build_system._ghost.position = scene_world.cell_to_world(target_cell)
	build_system.valid = scene_world.can_paint_ground(
		target_cell, World.GROUND_WATER)
	build_system.call("_refresh_water_preview_shape", target_cell)
	build_system.call("_update_ghost_visual_state")


func _setup_footprint_ground_scene() -> void:
	var scene_world := main.get_node("World") as World
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(2.4, 2.4)
	_set_hour(10.0)
	var target: Building = null
	for building_value in scene_world.buildings:
		var building := building_value as Building
		if building == null:
			continue
		if target == null or building.id == "lodge_ordinary":
			target = building
		if building.id == "lodge_ordinary":
			break
	if target == null:
		get_tree().quit(1)
		return
	camera.position = target.global_position \
		+ Vector2(target.footprint) * World.CELL * 0.5
	scene_world.set_view_mode(World.ViewMode.GROUND)


func _setup_pine_sort_scene() -> void:
	var scene_world := main.get_node("World") as World
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(3.2, 3.2)
	_set_hour(10.0)
	var footprint := Vector2i(2, 2)
	var target_cell := Vector2i(-1, -1)
	for y in range(
			scene_world.build_area.position.y + 8,
			scene_world.build_area.end.y - footprint.y - 8):
		for x in range(
				scene_world.build_area.position.x + 8,
				scene_world.build_area.end.x - footprint.x - 8):
			var candidate := Vector2i(x, y)
			if scene_world.can_place(candidate, footprint):
				target_cell = candidate
				break
		if target_cell.x >= 0:
			break
	if target_cell.x < 0:
		get_tree().quit(1)
		return
	var pine := scene_world.place_building(
		"landscape_pine", target_cell) as Building
	if pine == null:
		get_tree().quit(1)
		return
	pine_sort_building = pine
	camera.position = pine.global_position \
		+ Vector2(pine.footprint) * World.CELL * 0.5
	scene_world.set_view_mode(World.ViewMode.ROOF)


func _setup_lamp_cache_scene() -> void:
	var scene_world := main.get_node("World") as World
	var area := scene_world.build_area
	var origin := Vector2i(-9999, -9999)
	for y in range(area.position.y, area.end.y - 7, 2):
		for x in range(area.position.x, area.end.x - 7, 2):
			var candidate := Vector2i(x, y)
			var clear := true
			for oy in range(0, 7, 2):
				for ox in range(0, 7, 2):
					if not scene_world.can_place(
							candidate + Vector2i(ox, oy),
							Vector2i.ONE):
						clear = false
						break
				if not clear:
					break
			if clear:
				origin = candidate
				break
		if origin.x != -9999:
			break
	if origin.x == -9999:
		get_tree().quit(1)
		return
	for oy in range(0, 7):
		for ox in range(0, 7):
			scene_world.set_ground(
				origin + Vector2i(ox, oy),
				World.GROUND_STONE_TILE)
	for oy in range(0, 7, 2):
		for ox in range(0, 7, 2):
			scene_world.place_building(
				"street_lamp",
				origin + Vector2i(ox, oy))
	var camera: Camera2D = main.get_node("Camera")
	camera.set_process(false)
	camera.zoom = Vector2(2.8, 2.8)
	camera.position = scene_world.cell_center(origin + Vector2i(3, 3))
	camera.force_update_scroll()
	_set_hour(23.2)
	GameClock.paused = true
	for customer_value in get_tree().get_nodes_in_group("customers"):
		var customer := customer_value as Node2D
		if customer == null:
			continue
		customer.set_process(false)
		customer.global_position = scene_world.cell_center(
			origin + Vector2i(3, 3)) + Vector2(28.0, 10.0)
		break
	var player = scene_world.get("player_avatar")
	if player != null and is_instance_valid(player):
		player.detach_to(scene_world.cell_center(
			origin + Vector2i(3, 3)) + Vector2(-28.0, 10.0))
		player.set_controlled(true)
		player._facing = 0
		player._show_idle_frame(false)
	if OS.get_cmdline_user_args().has("--debug-actor-shadow"):
		for customer_value in get_tree().get_nodes_in_group("customers"):
			var customer := customer_value as Node2D
			if customer != null:
				var customer_sprite := customer.get_node_or_null(
					"Sprite") as Sprite2D
				if customer_sprite != null:
					customer_sprite.modulate.a = 0.0
		if player != null and is_instance_valid(player) and player.sprite != null:
			player.sprite.modulate.a = 0.0


func _setup_janitor_scene() -> void:
	# 建一间保洁间、雇一位保洁工人、在旁边撒点垃圾，把镜头对准工人看清扫
	var world: Node2D = main.get_node("World")
	var size := Vector2i(2, 2)
	var cleaner: Building = null
	for cell in world.walkable_path_cells():
		if not world.can_place(cell, size):
			continue
		var b: Building = world.place_building("amenity_cleaning", cell)
		if b and world.building_reachable(b):
			cleaner = b
			break
		if b:
			world.demolish(b)
	if cleaner == null:
		return
	cleaner.fill_staff()          # 白班/夜班各 1 位：不论拍摄时几点，场上都有一位在岗
	# 工人出现后再在附近地砖上撒垃圾
	await get_tree().process_frame
	var janitor: Node2D = null
	for j in cleaner.janitors:
		if j != null and is_instance_valid(j):
			janitor = j
			break
	if janitor == null:
		return
	var planted := 0
	for cell in world.walkable_path_cells():
		if planted >= 6:
			break
		var d: float = world.cell_center(cell).distance_to(cleaner.global_position)
		if d > 400.0 or d < 60.0:
			continue
		world.spawn_litter(cell)
		planted += 1
	var camera: Camera2D = main.get_node("Camera")
	camera.zoom = Vector2(1.5, 1.5)
	camera.position = world.cell_center(cleaner.cell) + Vector2(0, 96)
	janitor_cam_target = janitor


func _spawn_demo_customers() -> void:
	# 放几位顾客从主路走进来，方便检查人物贴图、朝向与寻路
	var world: Node2D = main.get_node("World")
	var types: Array = DataRegistry.customer_types
	var target: Building = world.buildings[0] if not world.buildings.is_empty() else null
	if target == null:
		return
	for i in range(mini(5, types.size())):
		var c := Customer.new()
		world.customers_root.add_child(c)
		c.setup(types[i], world, world.random_entrance())
		# 直接放到镜头能看到的街上，再让他们继续走自己的路线
		var street_cell := Vector2i(38 + i * 9, 41)
		if world.is_walkable(street_cell):
			c.global_position = world.cell_center(street_cell)
			if c.target != null and is_instance_valid(c.target):
				c._start_path_to(c.target.door_cell())


func _process(_delta: float) -> void:
	frames += 1
	if view_mode == "lights" or view_mode == "lights_occlusion":
		_process_light_shots()
		return
	if view_mode == "grass_footline":
		_process_grass_footline_shots()
		return
	if view_mode == "wasteland":
		_process_wasteland_shots()
		return
	if view_mode == "lawn":
		_process_lawn_shots()
		return
	if view_mode == "labels":
		_process_label_shots()
		return
	if view_mode == "async_entry":
		_process_async_entry_shots()
		return
	if view_mode == "cloud_shadow":
		_process_cloud_shadow_shots()
		return
	if view_mode == "build_preview":
		_process_build_preview_shots()
		return
	if view_mode == "water_preview":
		_process_water_preview_shots()
		return
	if view_mode == "footprint_ground":
		_process_footprint_ground_shots()
		return
	if view_mode == "pine_sort":
		_process_pine_sort_shots()
		return
	if view_mode == "lamp_cache":
		_process_lamp_cache_shots()
		return
	if view_mode == "player_light":
		_process_player_light_shots()
		return
	if view_mode == "layer_player":
		_process_layer_player_shots()
		return
	if view_mode == "next_lighting":
		_process_next_lighting_shots()
		return
	if janitor_cam_target != null and is_instance_valid(janitor_cam_target):
		# 镜头跟着保洁工人走，方便看清扫过程
		var camera: Camera2D = main.get_node("Camera")
		camera.position = janitor_cam_target.global_position + Vector2(0, 48)
		if frames == 150:
			_capture("shot_18_janitor.png")
		# 让工人自己走一会儿，看它到底有没有把垃圾清掉（趁探索面板还没打开）
		if frames == 320:
			var world2: Node2D = main.get_node("World")
			var j2: Node2D = null
			var c2: Building = null
			for b in world2.buildings:
				if b.service() == "cleaning":
					c2 = b
					break
			if c2 and not c2.janitors.is_empty():
				j2 = c2.janitors[0]
			print("[screenshot] 保洁工人：累计清掉 %d 个 ｜ 场上还剩 %d 个垃圾" % [
				int(j2.cleaned_total) if j2 else -1, world2.litter_cells.size()])
		if frames == 330:
			_capture("shot_19_janitor_after.png")
	if janitor_cam_target != null:
		# 保洁工人视角：只拍工人在干什么，不跑下面那套界面截图流程
		if frames >= 420:
			get_tree().quit()
		return
	if frames == 90:
		_capture("shot_01_roof_on.png")
	if frames == 120:
		main.get_node("World").set_roof_mode(false)
	if frames == 150:
		_capture("shot_02_roof_off.png")
	if frames == 180:
		main.get_node("World").set_roof_mode(true)
		if showroom_holder:
			# 打开小木屋的面板，展示「住客 / 住宿费」这些新信息
			var lodge: Node2D = null
			for b in main.get_node("World").buildings:
				if b.is_lodging():
					lodge = b
					break
			main.get_node("BuildingPanel").open(lodge if lodge else showroom_holder)
	if frames == 220:
		_capture("shot_03_building_panel.png")
	if frames == 250:
		main.get_node("BuildingPanel").close()
		main.get_node("InventoryPanel").toggle()
	if frames == 290:
		_capture("shot_04_inventory.png")
	if frames == 320:
		main.get_node("InventoryPanel").close()
		main.get_node("StatsPanel").toggle()
	if frames == 360:
		_capture("shot_05_stats.png")
	if frames == 390:
		main.get_node("StatsPanel").close()
		main.get_node("ExplorationPanel").open()
	if frames == 450:
		_capture("shot_06_explore_map.png")
	if frames == 470:
		Exploration.toggle_world()
	if frames == 500:
		_capture("shot_07_explore_world.png")
	if frames == 520:
		Exploration.toggle_world()
		Exploration._trigger_event()
	if frames == 550:
		_capture("shot_08_explore_event.png")
	if frames == 570:
		Exploration.choose(0)
		_force_transition()
	if frames == 610:
		_capture("shot_09_explore_transition.png")
	if frames == 640:
		Exploration.go_home()
		main.get_node("ExplorationPanel").close()
		_set_hour(7.0)
	if frames == 680:
		_capture("shot_09_morning.png")
	if frames == 700:
		_set_hour(12.0)
	if frames == 740:
		_capture("shot_10_noon.png")
	if frames == 760:
		_set_hour(19.0)
	if frames == 800:
		_capture("shot_11_evening.png")
	if frames == 820:
		_set_hour(23.7)
	if frames == 860:
		_capture("shot_12_late.png")
	if frames == 880:
		_set_hour(2.5)
	if frames == 920:
		_capture("shot_13_night.png")
	if frames == 950:
		GameClock.start_new_day()
		GameClock.skip_to_end_of_day()
	if frames == 990:
		_capture("shot_14_settlement.png")
	if frames == 1020:
		var hud: CanvasLayer = main.get_node("HUD")
		hud._start_next_day()
		hud._toggle_build_panel()
	if frames == 1060:
		_capture("shot_15_build_menu.png")
	if frames == 1080:
		# 拆除模式：打开建造菜单 + 选中一栋建筑做高亮预览
		var build := main.get_node("BuildSystem")
		build.select_demolish()
		build.set_process(false)
		var scene_world: Node2D = main.get_node("World")
		var target: Building = null
		for b in scene_world.buildings:
			if b.id == "reception":
				target = b
				break
		if target == null and not scene_world.buildings.is_empty():
			target = scene_world.buildings[0]
		if target:
			build._cell = target.cell + Vector2i(2, 2)
			build.pending_demolish = target      # 预览“再点一次确认”的状态
			build._update_demolish_marker()
	if frames == 1120:
		_capture("shot_16_demolish.png")
	if frames == 1140:
		# 知名度拉高后重开建造菜单：检查「（知名度 XXX 解锁）」的置灰项是否变成可建
		var build_sys := main.get_node_or_null("BuildSystem")
		if build_sys:
			build_sys.cancel()
		GameState.add_fame(1500.0)
		var hud: CanvasLayer = main.get_node("HUD")
		if not hud.build_panel.visible:
			hud._toggle_build_panel()
		else:
			hud._refresh_build_list()
	if frames == 1180:
		_capture("shot_17_build_menu_unlocked.png")
	if frames == 1200:
		# 夜晚 + 透视（关屋顶）：检查店铺室内是否也亮起来
		var hud2 := main.get_node_or_null("HUD")
		if hud2 and hud2.build_panel.visible:
			hud2._toggle_build_panel()
		var w3: Node2D = main.get_node("World")
		w3.set_roof_mode(false)
		GameClock.progress = 0.62      # 约 20:53，灯都亮了
		var cam3: Camera2D = main.get_node("Camera")
		cam3.position = w3.cell_center(Vector2i(58, 39))
	if frames == 1230:
		_capture("shot_20_night_interior.png")
	if frames == 1255:
		# 临时加一位明星、一位富商，让游客面板的「明星 / 富商」栏有内容可拍
		var w5: Node2D = main.get_node("World")
		var star_entry := {}
		var tycoon_entry := {}
		for t in DataRegistry.customer_types:
			var ids_t: Array = t.get("identities", [])
			if ids_t.has("star") and not ids_t.has("tycoon") and star_entry.is_empty():
				star_entry = t
			if ids_t.has("tycoon") and not ids_t.has("star") and tycoon_entry.is_empty():
				tycoon_entry = t
		for entry in [star_entry, tycoon_entry]:
			if entry.is_empty():
				continue
			var guest := Customer.new()
			w5.customers_root.add_child(guest)
			guest.setup(entry, w5, w5.random_entrance(), str(entry["names"][0]))
	if frames == 1280:
		# 游客状态面板：点名字 → 相机对焦 + 橙色中括号高亮
		var vpanel := main.get_node_or_null("VisitorPanel")
		if vpanel:
			vpanel.set_tab(0)
			vpanel.toggle()
			var w4: Node2D = main.get_node("World")
			var picked_customer: Customer = null
			for c in w4.customers_root.get_children():
				if c is Customer:
					picked_customer = c
					break
			if picked_customer:
				vpanel.focus_customer(picked_customer)
	if frames == 1330:
		_capture("shot_21_visitor_panel.png")
	if frames == 1350:
		var vpanel2 := main.get_node_or_null("VisitorPanel")
		if vpanel2:
			vpanel2.set_tab(1)
	if frames == 1390:
		_capture("shot_22_visitor_panel_special.png")
	if frames == 1400:
		# 明星 / 富商到来提示（金色、3 秒）的样子
		GameState.celebrity_notice.emit("明星 Sora 来到了度假村！")
	if frames == 1440:
		_capture("shot_23_celebrity_notice.png")
	if frames == 1470:
		# 指令台：/who <名字> 打一份游客完整快照
		var cp := main.get_node_or_null("ConsolePanel")
		if cp:
			cp.open_console()
			var w6: Node2D = main.get_node("World")
			var first_name := ""
			for c in w6.customers_root.get_children():
				if c is Customer:
					first_name = str(c.customer_name)
					break
			if first_name != "":
				cp.run_command("/who %s" % first_name)
			else:
				cp.run_command("/list")
	if frames == 1510:
		_capture("shot_24_console.png")
	if frames == 1520:
		var cp2 := main.get_node_or_null("ConsolePanel")
		if cp2:
			cp2.run_command("/stuck")
	if frames == 1560:
		_capture("shot_25_console_stuck.png")
	if frames == 1590:
		get_tree().quit()

func _force_transition() -> void:
	# 直接走到一个能出图的位置，然后出图，方便截图看过渡区
	for d in Exploration.DIRS:
		if not Exploration.world_map.has(Exploration.current_tile + d):
			continue
		for cell in Exploration.current_local_map().keys():
			if Exploration.can_exit_from(cell, d):
				Exploration.player_cell = cell
				Exploration.exit_to(d)
				return


func _process_light_shots() -> void:
	var scene_world: Node2D = main.get_node("World")
	var camera: Camera2D = main.get_node("Camera")
	var lamp: Building = null
	for b in scene_world.buildings:
		if b.id == "street_lamp":
			lamp = b
			break
	if lamp == null:
		get_tree().quit(1)
		return
	if frames == 30:
		camera.set_process(false)
		camera.zoom = Vector2(2.6, 2.6)
		camera.position = lamp.global_position + Vector2(16.0, 12.0)
		_set_hour(23.7)
		scene_world.set_view_mode(World.ViewMode.ROOF)
	if frames == 50:
		_print_lamp_optimization_state()
		_capture("shot_20_street_lamp_night.png")
	if frames == 70:
		lamp.rotate_clockwise()
	if frames == 90:
		_print_lamp_optimization_state()
		_capture("shot_21_street_lamp_rotated.png")
	if frames == 110:
		get_tree().quit()


func _print_lamp_optimization_state() -> void:
	var lighting := main.get_node_or_null("SpringWorldLighting")
	if lighting == null:
		return
	var cached_textures := 0
	for entry_value in lighting.get("lamp_shadow_cache").values():
		var entry: Dictionary = entry_value
		if entry.get("texture") is Texture2D:
			cached_textures += 1
	var lightmap_sprites: Dictionary = lighting.get(
		"world_lamp_lightmap_sprites")
	var lighting_rig := lighting.get("rig") as LightingRig3D
	var realtime_pages := int(lighting_rig.get(
		"active_lamp_page_count")) if lighting_rig != null else 0
	var visible_actor_shadows := 0
	var active_actor_shadow_sets := 0
	for shadows_value in lighting.get(
			"analytic_actor_lamp_shadows").values():
		var visible_for_actor := 0
		for shadow_value in shadows_value:
			var shadow := shadow_value as Sprite2D
			if shadow != null and shadow.visible:
				visible_for_actor += 1
		if visible_for_actor > 0:
			active_actor_shadow_sets += 1
			visible_actor_shadows += visible_for_actor
	var player_foot: Vector2 = lighting.call("_player_foot_position")
	var screen_center: Vector2 = lighting.get("camera").get_screen_center_position()
	print("[lamp-shot] zoom=%.2f center=%s player=%s static_energy=%.2f lightmap=%d cache=%d/%d pages=%d actor_shadow_sets=%d actor_shadows=%d queue=%d baking=%s" % [
		float(lighting.get("camera").zoom.x),
		str(screen_center),
		str(player_foot),
		float(lighting.get("_world_lamp_lightmap_energy")),
		lightmap_sprites.size(),
		cached_textures,
		lighting.get("lamp_shadow_cache").size(),
		realtime_pages,
		active_actor_shadow_sets,
		visible_actor_shadows,
		(lighting.get("_lamp_cache_queue") as Array).size(),
		str(lighting.get("_lamp_cache_baking")),
	])


func _process_player_light_shots() -> void:
	var scene_world: Node2D = main.get_node("World")
	var camera: Camera2D = main.get_node("Camera")
	var lamp: Building = null
	for building in scene_world.buildings:
		if building.id == "street_lamp":
			lamp = building
			break
	if lamp == null:
		get_tree().quit(1)
		return
	var player: Node2D = scene_world.player_avatar
	if player == null:
		get_tree().quit(1)
		return
	if frames == 20:
		camera.set_process(false)
		camera.zoom = Vector2(3.0, 3.0)
		scene_world.set_view_mode(World.ViewMode.ROOF)
		_set_hour(7.0)
		player.detach_to(lamp.global_position + Vector2(48.0, 32.0))
		player._facing = 2
		player._show_idle_frame(false)
		camera.position = player.global_position + Vector2(0.0, -18.0)
	if frames == 45:
		_capture("shot_30_player_sun.png")
	if frames == 55:
		_set_hour(23.7)
		var fp: Array = lamp.data.get("footprint", [1, 1])
		var lamp_source: Vector2 = lamp.global_position + Vector2(
			float(fp[0]) * World.CELL * 0.5,
			float(fp[1]) * World.CELL * 0.5)
		player.detach_to(lamp_source + Vector2(24.0, 16.0))
		player._facing = 2
		player._show_idle_frame(false)
		camera.position = player.global_position + Vector2(0.0, -18.0)
	if frames == 85:
		_capture("shot_31_player_lamp.png")
	if frames == 100:
		get_tree().quit()


func _process_layer_player_shots() -> void:
	var scene_world: Node2D = main.get_node("World")
	var camera: Camera2D = main.get_node("Camera")
	var shop: Building = null
	for building in scene_world.buildings:
		if building.id == "shop_small":
			shop = building
			break
	if shop == null or scene_world.player_avatar == null:
		get_tree().quit(1)
		return
	var player: Node2D = scene_world.player_avatar
	if frames == 20:
		camera.set_process(false)
		camera.zoom = Vector2(2.1, 2.1)
		camera.position = shop.global_position + Vector2(96.0, 92.0)
		player.detach_to(shop.global_position + Vector2(96.0, 160.0))
		player._facing = 1
		player._show_idle_frame(false)
		_set_hour(23.7)
		scene_world.set_view_mode(World.ViewMode.INTERIOR)
	if frames == 40:
		_capture("shot_32_layer_interior_front.png")
	if frames == 50:
		scene_world.set_view_mode(World.ViewMode.GROUND)
	if frames == 70:
		_capture("shot_33_layer_ground_front.png")
	if frames == 80:
		scene_world.set_view_mode(World.ViewMode.ROOF)
	if frames == 100:
		_capture("shot_34_layer_roof_front.png")
	if frames == 115:
		get_tree().quit()


func _process_next_lighting_shots() -> void:
	var scene_world: Node2D = main.get_node("World")
	var camera: Camera2D = main.get_node("Camera")
	var lodge: Building = null
	for building in scene_world.buildings:
		if building.id == "lodge_ordinary":
			lodge = building
			break
	if lodge == null:
		get_tree().quit(1)
		return
	if frames == 20:
		camera.set_process(false)
		camera.zoom = Vector2(2.2, 2.2)
		camera.position = lodge.global_position + Vector2(96.0, 52.0)
		scene_world.set_view_mode(World.ViewMode.ROOF)
		_set_hour(8.0)
	if frames == 30:
		var lighting := main.get_node_or_null("SpringWorldLighting")
		print("[spring-lighting] active=%s sun_pass=%s" % [
			str(lighting != null),
			str(lighting.rig.sun_pass.get("directional") != null)
				if lighting else "null"])
	if frames == 45:
		_capture("shot_next_lodge_roof_morning.png")
	if frames == 55:
		scene_world.set_view_mode(World.ViewMode.INTERIOR)
	if frames == 85:
		_capture("shot_next_lodge_interior_morning.png")
	if frames == 95:
		_set_hour(13.0)
		scene_world.set_view_mode(World.ViewMode.ROOF)
	if frames == 120:
		_capture("shot_next_lodge_roof_noon.png")
	if frames == 125:
		_set_hour(8.0)
		scene_world.set_view_mode(World.ViewMode.ROOF)
		var player = scene_world.player_avatar
		if player:
			player.detach_to(lodge.global_position + Vector2(-280.0, 220.0))
	if frames == 130:
		_capture("shot_next_lodge_sun_08.png")
	if frames == 132:
		_set_hour(9.0)
		var player = scene_world.player_avatar
		if player:
			player.detach_to(lodge.global_position + Vector2(238.0, 104.0))
			player._facing = 2
			player._show_idle_frame(false)
	if frames == 145:
		_capture("shot_next_lodge_wall_shadow.png")
	if frames == 146:
		var material := lodge.wall_texture.material as ShaderMaterial
		if material:
			material.set_shader_parameter("receive_projected_shadow", false)
	if frames == 147:
		_capture("shot_next_lodge_wall_shadow_off.png")
	if frames == 148:
		var material := lodge.wall_texture.material as ShaderMaterial
		if material:
			material.set_shader_parameter("receive_projected_shadow", true)
	if frames == 150:
		_set_hour(22.0)
		scene_world.set_view_mode(World.ViewMode.ROOF)
		var player = scene_world.player_avatar
		if player:
			player.detach_to(lodge.global_position + Vector2(-280.0, 220.0))
	if frames == 175:
		_capture("shot_next_lodge_roof_night.png")
	if frames == 176:
		var lighting := main.get_node_or_null("SpringWorldLighting")
		print("[spring-lighting] night active=%s exposure=%s" % [
			str(lighting != null),
			str(
				lighting._sample_light_state(
					GameClock.hour_of_day()).get("exposure", -1.0))
				if lighting else "null"])
	if frames == 180:
		scene_world.set_view_mode(World.ViewMode.INTERIOR)
	if frames == 195:
		_capture("shot_next_lodge_interior_night.png")
	if frames == 205:
		get_tree().quit()


func _process_grass_footline_shots() -> void:
	if frames == 45:
		_capture("shot_grass_footline.png")
	if frames == 60:
		get_tree().quit()


func _process_wasteland_shots() -> void:
	if frames == 45:
		_capture("shot_wasteland.png")
	if frames == 60:
		get_tree().quit()


func _process_lawn_shots() -> void:
	if frames == 45:
		_capture("shot_lawn.png")
	if frames == 60:
		get_tree().quit()


func _process_label_shots() -> void:
	if frames == 30:
		_capture("labels_normal.png")
	if frames == 40:
		var hud := main.get_node_or_null("HUD")
		if hud != null:
			hud.call("_toggle_build_panel")
	if frames == 60:
		_capture("labels_build_mode.png")
	if frames == 70:
		var hud := main.get_node_or_null("HUD")
		if hud != null:
			hud.call("_toggle_build_panel")
			hud.call("_toggle_visitor_panel")
	if frames == 90:
		_capture("labels_visitor_panel.png")
	if frames == 100:
		get_tree().quit()


func _process_async_entry_shots() -> void:
	if frames == 2:
		_capture("async_entry_black.png")
	if frames == 60:
		_capture("async_entry_fading.png")
	if frames == 130:
		_capture("async_entry_loaded.png")
	if frames == 145:
		get_tree().quit()


func _process_cloud_shadow_shots() -> void:
	if frames == 40:
		var scene_world := main.get_node("World") as World
		var lighting := main.get_node_or_null("SpringWorldLighting")
		var material := scene_world.grass_field.get_base_material()
		print("[cloud-shot] tier=%s god_visible=%s beam=%.3f rays=%d coverage=%.3f direct=%.3f ambient=%.3f grass_direct=%.3f grass_coverage=%.3f" % [
			str(lighting.get("_cloud_shadow_tier")),
			str(lighting.get("god_ray_layer").visible),
			float(lighting.get("god_ray_material").get_shader_parameter(
				"beam_visibility")),
			int(lighting.get("god_ray_material").get_shader_parameter(
				"spot_energy_scale") > 0.001),
			float(lighting.get("_cloud_shadow_coverage")),
			float(lighting.get("_cloud_shadow_direct_strength")),
			float(lighting.get("_cloud_shadow_ambient_strength")),
			float(material.get_shader_parameter(
				"cloud_shadow_direct_strength")),
			float(material.get_shader_parameter(
				"cloud_shadow_coverage")),
		])
	if frames == 50:
		_capture("cloud_shadow_large.png")
	if frames == 65:
		get_tree().quit()


func _process_build_preview_shots() -> void:
	if frames == 40:
		var build_system := main.get_node("BuildSystem")
		var preview := build_system.get("_preview_building") as Building
		print("[build-preview] layered=%s wall=%s roof=%s terrain=%s mode=%d valid=%s" % [
			str(preview != null),
			str(preview != null and preview.wall_texture != null),
			str(preview != null and preview.roof_texture != null),
			str(preview != null and preview.ground_terrain != null),
			int((main.get_node("World") as World).view_mode),
			str(bool(build_system.valid)),
		])
	if frames == 50:
		_capture("build_preview_lodge.png")
	if frames == 65:
		get_tree().quit()


func _process_water_preview_shots() -> void:
	if frames == 40:
		var build_system := main.get_node("BuildSystem")
		var bed := build_system.get("_water_bed_preview") as TileMapLayer
		var surface := build_system.get(
			"_water_surface_preview") as TileMapLayer
		var world := main.get_node("World") as World
		print("[water-preview] bed_cells=%d surface_cells=%d shared_bed=%s shared_surface=%s valid=%s" % [
			bed.get_used_cells().size() if bed != null else -1,
			surface.get_used_cells().size() if surface != null else -1,
			str(bed != null and bed.material == world.water_overlay.material),
			str(surface != null and surface.material == world.water_surface_overlay.material),
			str(bool(build_system.valid)),
		])
	if frames == 50:
		_capture("water_preview_channel.png")
	if frames == 65:
		get_tree().quit()


func _process_footprint_ground_shots() -> void:
	if frames == 40:
		var world := main.get_node("World") as World
		var all_footprints_ok := true
		for building_value in world.buildings:
			var building := building_value as Building
			var texture := building.ground_face.texture \
				if building != null and building.ground_face != null else null
			var expected_size := Vector2i(
				building.footprint.x * World.CELL,
				building.footprint.y * World.CELL) \
				if building != null else Vector2i.ZERO
			if texture == null \
					or Vector2i(texture.get_size()) != expected_size \
					or not building.ground_face.has_meta(
						"building_footprint_fill") \
					or building.ground_face.material == null:
				all_footprints_ok = false
				break
		print("[footprint-ground] all_buildings=%d generated_tiles=%s" % [
			world.buildings.size(),
			str(all_footprints_ok),
		])
	if frames == 50:
		_capture("building_footprint_ground.png")
	if frames == 60:
		var world := main.get_node("World") as World
		world.set_view_mode(World.ViewMode.ROOF)
		var camera: Camera2D = main.get_node("Camera")
		camera.zoom = Vector2(4.0, 4.0)
	if frames == 80:
		_capture("building_ground_decor_grass.png")
	if frames == 95:
		get_tree().quit()


func _process_pine_sort_shots() -> void:
	if frames == 40:
		var world := main.get_node("World") as World
		var pine: Building = null
		for building_value in world.buildings:
			var building := building_value as Building
			if building != null and building.id == "landscape_pine":
				pine = building
				break
		if pine != null:
			var expected_foot_y := pine.global_position.y \
				+ pine.wall_foot_offset_y() \
				- World.ACTOR_FOOT_SORT_OFFSET_PX
			var roof_material := pine.roof_texture.material as ShaderMaterial
			print("[pine-sort] canvas=%s origin=%s foot_y=%.1f proxy_y=%.1f expected_y=%.1f roof_parent=%s proxy_parent=%s" % [
				str(pine.data.get("sprite_layers", {}).get("canvas", [])),
				str(pine.data.get("sprite_layers", {}).get("origin", [])),
				pine.wall_foot_offset_y(),
				pine.roof_sort_proxy.global_position.y \
					if pine.roof_sort_proxy != null else -1.0,
				expected_foot_y,
				str(pine.roof_root.get_parent() == pine.roof_sort_proxy),
				str(pine.roof_sort_proxy.get_parent() == world.outdoor_sort),
			])
			print("[pine-wind] enabled=%s time=%.3f strength=%.2f pivot=%s" % [
				str(roof_material.get_shader_parameter(
					"foliage_wind_enabled")),
				float(roof_material.get_shader_parameter(
					"foliage_wind_time")),
				float(roof_material.get_shader_parameter(
					"foliage_wind_strength_px")),
				str(roof_material.get_shader_parameter(
					"foliage_wind_pivot_uv")),
			])
	if frames == 50:
		_capture("pine_foot_sort.png")
	if frames == 62:
		_capture("pine_foot_sort_second.png")
	if frames == 66:
		WindField.set_level(4)
	if frames == 80 and pine_sort_building != null:
		var roof_material := pine_sort_building.roof_texture.material \
			as ShaderMaterial
		print("[pine-wind-max] strength=%.3f expected=%.3f" % [
			float(roof_material.get_shader_parameter(
				"foliage_wind_strength_px")),
			4.4 * WindField.effective_multiplier(),
		])
		WindField.set_season("winter")
	if frames == 94 and pine_sort_building != null:
		var roof_material := pine_sort_building.roof_texture.material \
			as ShaderMaterial
		print("[pine-wind-winter] strength=%.3f effective_force=%.3f" % [
			float(
			roof_material.get_shader_parameter(
				"foliage_wind_strength_px")),
			WindField.effective_force(),
		])
	if frames == 100:
		get_tree().quit()


func _process_lamp_cache_shots() -> void:
	if frames == 30 and OS.get_cmdline_user_args().has(
			"--debug-actor-shadow"):
		var lighting := main.get_node_or_null(
			"SpringWorldLighting") as SpringWorldLighting
		if lighting != null:
			var debug_texture := _make_shadow_debug_texture(
				lighting.actor_shadow_texture)
			for shadows_value in lighting.analytic_actor_lamp_shadows.values():
				for shadow_value in shadows_value:
					var shadow := shadow_value as Sprite2D
					if shadow != null:
						shadow.texture = debug_texture
						shadow.modulate = Color(1.0, 0.0, 0.0, 1.0)
			lighting.set_process(false)
	if frames == 80 and OS.get_cmdline_user_args().has(
			"--debug-flat-lamp-overlay"):
		var lighting := main.get_node_or_null("SpringWorldLighting")
		if lighting != null:
			for overlay_value in lighting.get("lamp_ground_overlays").values():
				var overlay := overlay_value as Sprite2D
				var material := overlay.material as ShaderMaterial \
					if overlay != null else null
				if material != null:
					material.set_shader_parameter(
						"use_static_shadow", false)
					material.set_shader_parameter(
						"overlay_strength", 1.0)
	if frames == 90:
		_print_lamp_optimization_state()
		_save_first_lamp_cache_mask()
		_save_world_lamp_lightmap()
		_capture("lamp_cache_close_zoom.png")
	if frames == 100:
		var camera: Camera2D = main.get_node("Camera")
		camera.zoom = Vector2(0.7, 0.7)
		camera.force_update_scroll()
	if frames == 125:
		_print_lamp_optimization_state()
		_capture("lamp_cache_wide_zoom.png")
	if frames == 140:
		get_tree().quit()


func _save_first_lamp_cache_mask() -> void:
	var lighting := main.get_node_or_null("SpringWorldLighting")
	if lighting == null:
		return
	for entry_value in lighting.get("lamp_shadow_cache").values():
		var entry: Dictionary = entry_value
		var texture := entry.get("texture") as Texture2D
		if texture == null:
			continue
		var image := texture.get_image()
		if image == null:
			continue
		var path := "res://.tmp/lamp_cache_mask_debug.png"
		var error := image.save_png(path)
		print("[lamp-shot] cache mask -> %s (%s)" % [
			path,
			error_string(error),
		])
		return


func _save_world_lamp_lightmap() -> void:
	var lighting := main.get_node_or_null("SpringWorldLighting")
	if lighting == null:
		return
	var viewport := lighting.get(
		"world_lamp_lightmap_viewport") as SubViewport
	if viewport == null:
		return
	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		return
	var path := "res://.tmp/world_lamp_lightmap_debug.png"
	var error := image.save_png(path)
	print("[lamp-shot] lightmap -> %s (%s)" % [
		path,
		error_string(error),
	])


func _make_shadow_debug_texture(source: Texture2D) -> ImageTexture:
	if source == null:
		return null
	var image := source.get_image()
	if image == null or image.is_empty():
		return null
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var pixel := image.get_pixel(x, y)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, pixel.a))
	return ImageTexture.create_from_image(image)


func _set_hour(hour: float) -> void:
	# 传 0-6 表示凌晨（属于第二天），6-24 表示当天
	var target := hour if hour >= GameClock.DAY_START_HOUR else hour + 24.0
	GameClock.progress = clampf((target - GameClock.DAY_START_HOUR) / 24.0, 0.0, 1.0)
	GameClock.phase = GameClock.Phase.RUNNING
	GameClock.settle_24_done = GameClock.progress >= GameClock.SETTLE_PROGRESS
	GameClock.tick.emit(GameClock.progress, GameClock.current_hour())


func _capture(file_name: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s" % [OUT_DIR, file_name]
	var err := img.save_png(path)
	print("[screenshot] %s -> %s" % [file_name, error_string(err)])
