extends Node2D
class_name Building

const JANITOR := preload("res://scripts/customers/janitor.gd")
const DEFAULT_LIGHT_ON_HOUR := 18.75
const LIGHT_LAYER_INTERIOR := 4
# 熄灯时间不再写死：常规店在打烊后陆续关，跨夜店跟自己的打烊时间（见 lamp_energy_at）
## 单栋建筑：外观、屋顶开关、同时招待人数、员工、升级、展厅展示位、诊所治疗。


const CELL := 32
const FOOTPRINT_GROUND_TILE_PATH := \
	"res://art/generated/building_footprint_tile.png"
const INTERIOR_NAV_STEP := 8
const INTERIOR_BODY_RADIUS := 8.0
const INTERIOR_WALK_MASK_COLOR := Color(0.305882, 0.780392, 0.215686, 1.0)
const INTERIOR_INTERACTION_MASK_COLOR := Color(0.890196, 0.317647, 0.815686, 1.0)
const MASK_COLOR_TOLERANCE_SQ := 0.12 * 0.12
const ENERGY_PER_GUEST := 10.0     # 每接待一位客人，全员合计消耗的体力
const ENERGY_RECOVER_CLOSED := 15.0  # 打烊 / 下班时每游戏小时恢复的体力（夜里一觉基本回满）
const ENERGY_RECOVER_OPEN := 2.5     # 营业中也慢慢回体力（有 3 名员工就扛得住高峰）

var id: String = ""
var data: Dictionary = {}
var cell: Vector2i = Vector2i.ZERO
var footprint: Vector2i = Vector2i(4, 4)
var level: int = 1
var visitors: Array = []
var total_earned: int = 0
var invested: int = 0        # 建造 + 升级一共花掉的钱，拆除时按比例返还
var world: Node2D

var exterior: Sprite2D
var ground_face: Sprite2D           # 地面模式中按 footprint 生成并填满的占地图层
var ground_terrain: Sprite2D        # 地面视图之外的永久地形装饰层
var interior_texture: Sprite2D      # 分层建筑素材的屋内层
var interior: Node2D
var roof_root: Node2D            # 屋顶层：外墙 / 侧面 / 正面 / 屋顶，整体盖在屋内层上面
var roof_sort_proxy: Node2D       # 以 wall 墙脚线参与室外 Y-sort 的锚点
var wall_texture: Sprite2D
var roof_texture: Sprite2D
var window_leak_root: Node2D
var roof_light_root: Node2D
var interior_floor: Sprite2D
var label: Label
var layer_origin := Vector2i.ZERO
var interior_walk_cells: Array[Vector2i] = []
var interior_interaction_cells: Array[Vector2i] = []
var interior_roam_grid: Dictionary = {}
var interior_roam_grid_cells: Array[Vector2i] = []
var interior_walk_image: Image

# 视角：false = 正面视角（星露谷那种，整张贴图铺满占地）；
#       true  = 备用 3/4 俯视（正面贴图 + 梯形屋顶 + 右侧墙，用分类色占位）。
const THREE_QUARTER_VIEW := false

var side_face: Sprite2D
var roof_face: Sprite2D
var front_face: Sprite2D

var staff: Array = []          # [{ energy: float, quality: int }]
var displayed: Array = []      # [{ item_id: String, count: int }]
var patients: Array = []       # 候诊顾客（医院）
var treating: Array = []       # 正在治疗的顾客（医院）
var reserved := 0              # 已被「正在走过来的客人」预定走的使用位（进店时转成 visitors）
var queued: Array = []         # 站在门口预定位上排队的客人
var queue_reserved := 0        # 已被「正在走过来排队的客人」占住的预定位
var guests: Array = []         # 已入住的客人（度假屋）
var reserved_party: Party = null   # 这间度假屋被哪一户订下了（一屋只住一户）
var reserved_room_size := 0        # 订下的名额（整户人数，办入住时就占好）
var check_ins: int = 0         # 办过多少次入住（招待厅）
var cleaned_total: int = 0     # 保洁间累计清理的垃圾数（汇总自保洁工人）
var janitors: Array = []       # 保洁间雇的工人（在外面走动扫地）
var cured_count: int = 0
var failed_count: int = 0
var understaffed_notice := false

var light_on_hour: float:
	get:
		return float(data.get("light_on_hour", DEFAULT_LIGHT_ON_HOUR))
var light_off_hour: float:
	get:
		return float(data.get("light_off_hour", close_hour()))
var rot_step := 0                      # 可旋转建筑的朝向：0=下、1=左、2=上、3=右（顺时针一档 90°）
var _render_chunk_visible := true
var _applied_view_mode: int = World.ViewMode.ROOF
static var _footprint_ground_texture_cache: Dictionary = {}
static var _interior_nav_cache: Dictionary = {}


func setup(
		building_data: Dictionary,
		at_cell: Vector2i,
		world_ref: Node2D,
		preview_only: bool = false) -> void:
	data = building_data
	world = world_ref
	id = str(data.get("id", ""))
	cell = at_cell
	var f: Array = data.get("footprint", [4, 4])
	footprint = Vector2i(int(f[0]), int(f[1]))
	position = world.cell_to_world(cell)
	z_index = int(position.y)
	invested = int(data.get("cost", 0))
	_build_visuals(preview_only)
	apply_view_mode(int(world.view_mode))
	_refresh_label()
	set_process(is_clinic() or service() == "cleaning")   # 医院推进治疗，保洁间维持保洁工人


func is_rotatable() -> bool:
	return bool(data.get("rotatable", false))


func rotation_dir() -> Vector2i:
	# 0=下、1=左、2=上、3=右：顺时针每转一档 90°，灯光就偏到对应的那一格。
	match rot_step:
		1: return Vector2i(-1, 0)
		2: return Vector2i(0, -1)
		3: return Vector2i(1, 0)
		_: return Vector2i(0, 1)


func rotation_text() -> String:
	match rot_step:
		1: return "左"
		2: return "上"
		3: return "右"
		_: return "下"


func rotate_clockwise() -> void:
	if not is_rotatable():
		return
	rot_step = (rot_step + 1) % 4
	_apply_rotation()
	if world != null and world.has_signal("building_proxy_geometry_changed"):
		world.building_proxy_geometry_changed.emit(self)


func dir_rects() -> Array:
	# 四方向素材：sprite.dir_rects 按朝向 0~3（下/左/上/右）给出四帧的裁剪区
	var cfg: Dictionary = data.get("sprite", {})
	return cfg.get("dir_rects", [])


func _apply_rotation() -> void:
	# 旋转只作用在「正面贴图」这一层：优先用四方向素材换帧（dir_rects），
	# 没有分方向素材时才退回「把贴图旋转 90° 的整数倍」。
	# （兜底路径注意：精灵原点在左上角，要先让绘制区以原点居中、节点放到建筑中心，
	#   旋转才是绕建筑中心转，否则会绕角转飞。）
	if not is_rotatable():
		return
	if str(data.get("lighting_kind", "")) == "street_lamp":
		return
	var vis: Sprite2D = exterior
	if vis == null:
		return   # 备用 3/4 视角没有这条路径，需要时再补
	var frames := dir_rects()
	if not frames.is_empty():
		# 有四个方向的素材：直接换帧（灯头朝向由画的那一帧决定，不做节点旋转）
		var r: Array = frames[mini(rot_step, frames.size() - 1)]
		vis.region_rect = Rect2(float(r[0]), float(r[1]), float(r[2]), float(r[3]))
		vis.position = Vector2.ZERO
		vis.offset = Vector2.ZERO
		vis.rotation = 0.0
		return
	# 没有分方向素材时的兜底：只画「朝下」一版，游戏里把贴图转 90° 的整数倍
	vis.position = Vector2(footprint.x, footprint.y) * CELL * 0.5
	vis.offset = -vis.region_rect.size * 0.5
	vis.rotation = float(rot_step) * PI / 2.0


func _exit_tree() -> void:
	for layer_node in [ground_face, ground_terrain, interior]:
		if layer_node != null and is_instance_valid(layer_node):
			layer_node.queue_free()
	if roof_sort_proxy != null and is_instance_valid(roof_sort_proxy):
		roof_sort_proxy.queue_free()
	elif roof_root != null and is_instance_valid(roof_root):
		roof_root.queue_free()
	ground_face = null
	ground_terrain = null
	interior = null
	roof_light_root = null
	roof_root = null
	roof_sort_proxy = null


func _relayer() -> void:
	if roof_light_root != null:
		roof_light_root.z_index = 1
	if label != null:
		label.z_index = 2


func lamp_energy_at(hour: float) -> float:
	var on := light_on_hour
	var off := light_off_hour
	var h := hour
	if h < 12.0:
		h += 24.0
	if off < on:
		off += 24.0
	if h < on:
		return 0.0
	var fade := maxf(float(data.get("light_fade_hours", 0.12)), 0.001)
	if h < off:
		return smoothstep(on, on + fade, h)
	return clampf(1.0 - smoothstep(off, off + fade, h), 0.0, 1.0)


func _process(delta: float) -> void:
	_tick_staff(delta)
	if service() == "cleaning":
		_process_cleaning(delta)
		return
	if treating.is_empty():
		return
	if GameClock.phase == GameClock.Phase.SETTLEMENT or GameClock.paused:
		return
	var scaled := delta * GameClock.time_scale()
	for patient in treating.duplicate():
		if patient == null or not is_instance_valid(patient):
			treating.erase(patient)      # 病人已被释放/离场：清掉引用，别访问到旧对象
			continue
		patient.treatment_left -= scaled
		if patient.treatment_left <= 0.0:
			treating.erase(patient)
			patient.finish_treatment(self)
	_promote_patient()


func _tick_staff(delta: float) -> void:
	# 员工体力恢复：打烊 / 下班时恢复快，营业中也慢慢回一点。
	# 这样 3 名员工就能撑住一家高峰店铺，不再像以前那样一天下来全部见底。
	if staff.is_empty():
		return
	if GameClock.phase == GameClock.Phase.SETTLEMENT or GameClock.paused:
		return
	var hour_seconds := maxf(1.0, GameClock.cycle_length_seconds / 24.0)
	var scaled := delta * GameClock.time_scale()
	for member in staff:
		var rate := ENERGY_RECOVER_OPEN
		if not is_open_at(GameClock.hour_of_day()):
			rate = ENERGY_RECOVER_CLOSED
		elif service() == "cleaning" and not shift_on_duty(str(member.get("shift", "day"))):
			rate = ENERGY_RECOVER_CLOSED      # 保洁：下班的那一班回得快
		member["energy"] = clampf(float(member.get("energy", 100.0)) + rate * scaled / hour_seconds,
			0.0, 100.0)


func _process_cleaning(_delta: float) -> void:
	# 保洁间本身不再"自动扫地"，改由雇来的保洁工人在外面走动清扫：
	# 几位员工就有几位工人，人走了工人也跟着消失。
	_sync_janitors()


func _sync_janitors() -> void:
	# 清掉已经失效的引用
	var alive: Array = []
	for j in janitors:
		if j != null and is_instance_valid(j):
			alive.append(j)
	janitors = alive
	# 只保留「当前在班」的工人（白班 08:00-20:00、夜班 20:00-08:00）。
	# 交班 / 人数变化时整队重建——工人数量少，代价可以忽略，
	# 而且下班的工人会立即从地图上消失，不会留在场上。
	var counts := shift_counts()
	var want_day: int = int(counts.get("day", 0)) if shift_on_duty("day") else 0
	var want_night: int = int(counts.get("night", 0)) if shift_on_duty("night") else 0
	var have_day := 0
	var have_night := 0
	var intact := janitors.size() == want_day + want_night
	if intact:
		for j in janitors:
			if j == null or not is_instance_valid(j):
				intact = false
				break
			if str(j.shift) == "night":
				have_night += 1
			else:
				have_day += 1
		intact = intact and have_day == want_day and have_night == want_night
	if intact:
		return
	for j in janitors:
		if j != null and is_instance_valid(j):
			j.home = null          # 断开引用，工人下一帧会自己清理掉
			j.queue_free()
	janitors.clear()
	if world == null or world.staff_root == null:
		return
	for i in range(want_day):
		_spawn_janitor("day", i)
	for i in range(want_night):
		_spawn_janitor("night", i)


func _spawn_janitor(shift_name: String, index: int) -> void:
	var j: Node2D = JANITOR.new()
	j.name = "Janitor_%s_%s_%d" % [id, shift_name, index]
	world.staff_root.add_child(j)
	j.setup(self, world)
	j.shift = shift_name
	janitors.append(j)


func janitor_total_cleaned() -> int:
	var total := cleaned_total
	for j in janitors:
		if j != null and is_instance_valid(j):
			total += int(j.cleaned_total)
	return total


func remove_janitors() -> void:
	# 建筑被拆掉时调用：工人一并撤走
	for j in janitors:
		if j != null and is_instance_valid(j):
			j.home = null          # 断开引用，工人下一帧会自己清理掉
			j.queue_free()
	janitors.clear()


func unlock_fame() -> int:
	return int(data.get("unlock_fame", 0))


func is_unlocked() -> bool:
	return GameState.fame >= float(unlock_fame())


func service() -> String:
	return str(data.get("service", ""))


func blocks_grass_footprint_growth() -> bool:
	if bool(data.get("grass_footprint_exempt", false)):
		return false
	if str(data.get("category", "")) == "landscape":
		return false
	return str(data.get("lighting_kind", "")) != "street_lamp"


func _build_visuals(preview_only: bool = false) -> void:
	var cfg: Dictionary = data.get("sprite", {})
	var rect_arr: Array = cfg.get("rect", [0, 0, 64, 64])
	var rect := Rect2(rect_arr[0], rect_arr[1], rect_arr[2], rect_arr[3])
	var layered_cfg: Dictionary = data.get("sprite_layers", {})
	var uses_layers := not layered_cfg.is_empty()
	var tex: Texture2D = null
	if not uses_layers:
		tex = load(str(cfg.get("atlas", "")))

	if uses_layers:
		_build_layered_visuals(layered_cfg, preview_only)
	elif THREE_QUARTER_VIEW:
		_build_three_quarter(tex, rect, footprint.x * CELL, footprint.y * CELL)
	else:
		_build_front_view(tex, rect)
	_build_footprint_ground_face()

	# ---------- 三层显示 ----------
	#   地面层：World 里的 Ground / Decor（z 很低，永远在最底下）
	#   屋内层：interior（地板 + 墙框 + 进店的客人）——透视时可见
	#   屋顶层：roof_root（外墙 / 侧面 / 正面 / 屋顶）——盖在屋内层上面
	# 每栋楼内部用相对 z_index 固定层序（0 < 1 < 2），不再依赖添加顺序。
	# 内部（关掉屋顶后可见）
	interior = Node2D.new()
	interior.name = "InteriorLayer"
	interior.z_index = 0
	interior.y_sort_enabled = true
	add_child(interior)

	if _has_interior_visual():
		if uses_layers:
			interior_texture = _make_layer_sprite(
				"InteriorTexture", str(layered_cfg.get("interior", "")))
			interior.add_child(interior_texture)
		else:
			interior_floor = Sprite2D.new()
			interior_floor.texture = load("res://art/placeholder/tiles/interior_floor.png")
			interior_floor.region_enabled = true
			interior_floor.region_rect = Rect2(0, 0, footprint.x * 16, footprint.y * 16)
			interior_floor.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			interior_floor.centered = false
			interior_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			interior_floor.scale = Vector2(DataRegistry.SPRITE_SCALE, DataRegistry.SPRITE_SCALE)
			interior.add_child(interior_floor)

			# 简易墙体边框，让“透视”状态看起来像室内
			var border := 6.0
			var w := footprint.x * CELL
			var h := footprint.y * CELL
			for spec in [
				Rect2(0, 0, w, border),
				Rect2(0, h - border, w, border),
				Rect2(0, 0, border, h),
				Rect2(w - border, 0, border, h),
			]:
				var cr := ColorRect.new()
				cr.color = Color(0.16, 0.12, 0.10, 0.85)
				cr.position = spec.position
				cr.size = spec.size
				cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				interior.add_child(cr)

	if not preview_only:
		_build_label()

	# 把外观相关的节点收进「屋顶层」，其余逻辑（旋转、灯光、显隐）都照旧
	roof_root = Node2D.new()
	roof_root.name = "RoofLayer"
	roof_root.z_index = 0
	add_child(roof_root)
	roof_light_root = Node2D.new()
	roof_light_root.name = "RoofLightLayer"
	roof_light_root.z_index = 1
	roof_root.add_child(roof_light_root)
	if uses_layers:
		wall_texture = _make_layer_sprite(
			"WallTexture", str(layered_cfg.get("wall", layered_cfg.get("roof", ""))))
		roof_texture = _make_layer_sprite(
			"RoofTexture", str(layered_cfg.get("roof", "")))
		roof_root.add_child(wall_texture)
		if str(data.get("lighting_backend", "legacy")) == "next":
			window_leak_root = Node2D.new()
			window_leak_root.name = "WindowLeak"
			window_leak_root.z_index = 0
			roof_root.add_child(window_leak_root)
		roof_root.add_child(roof_texture)
		exterior = roof_texture
	else:
		for node in [exterior, side_face, front_face, roof_face]:
			if node != null and node.get_parent() == self:
				node.reparent(roof_root, false)
	if not preview_only:
		_register_global_layers()
	_relayer()


func _has_interior_visual() -> bool:
	if data.has("has_interior"):
		return bool(data.get("has_interior"))
	return not data.get("sprite_layers", {}).is_empty() \
		or int(data.get("capacity_base", 0)) > 0 \
		or service() != ""


func _build_layered_visuals(
		cfg: Dictionary,
		preview_only: bool = false) -> void:
	var origin_arr: Array = cfg.get("origin", [0, 0])
	layer_origin = Vector2i(int(origin_arr[0]), int(origin_arr[1]))
	var terrain_path := str(cfg.get("ground_terrain", ""))
	if terrain_path != "" and ResourceLoader.exists(terrain_path):
		ground_terrain = _make_layer_sprite("GroundTerrainLayer", terrain_path)
		ground_terrain.z_index = 1
		add_child(ground_terrain)
	if not preview_only:
		_load_interior_walk_cells(cfg)


func _build_footprint_ground_face() -> void:
	ground_face = Sprite2D.new()
	ground_face.name = "BuildingFootprintGround"
	ground_face.texture = _footprint_ground_texture()
	ground_face.centered = false
	ground_face.position = Vector2.ZERO
	ground_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ground_face.z_index = -1
	ground_face.set_meta("building_footprint_fill", true)
	add_child(ground_face)


func _footprint_ground_texture() -> Texture2D:
	if _footprint_ground_texture_cache.has(footprint):
		return _footprint_ground_texture_cache[footprint] as Texture2D
	var tile_texture := load(FOOTPRINT_GROUND_TILE_PATH) as Texture2D
	var source_image: Image = null
	if tile_texture != null:
		source_image = tile_texture.get_image()
	if source_image == null:
		source_image = Image.create(
			CELL,
			CELL,
			false,
			Image.FORMAT_RGBA8)
		source_image.fill(Color("#b8894c"))
	elif source_image.is_compressed():
		source_image.decompress()
	var result := Image.create(
		footprint.x * CELL,
		footprint.y * CELL,
		false,
		Image.FORMAT_RGBA8)
	for y in range(footprint.y):
		for x in range(footprint.x):
			result.blit_rect(
				source_image,
				Rect2i(0, 0, CELL, CELL),
				Vector2i(x * CELL, y * CELL))
	var composite := ImageTexture.create_from_image(result)
	_footprint_ground_texture_cache[footprint] = composite
	return composite


func _make_layer_sprite(node_name: String, texture_path: String) -> Sprite2D:
	var layer_sprite := Sprite2D.new()
	layer_sprite.name = node_name
	if texture_path != "" and ResourceLoader.exists(texture_path):
		layer_sprite.texture = load(texture_path)
	layer_sprite.centered = false
	var render_scale := sprite_layer_scale()
	layer_sprite.scale = Vector2(render_scale, render_scale)
	layer_sprite.position = sprite_layer_render_offset() \
		- sprite_layer_source_origin() * render_scale
	layer_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return layer_sprite


func _register_global_layers() -> void:
	if world == null:
		return
	if interior != null:
		interior.reparent(world.interior_sort, true)
		interior.z_index = 0
	if roof_root != null:
		roof_sort_proxy = Node2D.new()
		roof_sort_proxy.name = "RoofYSortAnchor"
		world.outdoor_sort.add_child(roof_sort_proxy)
		roof_sort_proxy.global_position = global_position + Vector2(
			float(footprint.x) * CELL * 0.5,
			wall_foot_offset_y() - World.ACTOR_FOOT_SORT_OFFSET_PX)
		roof_root.reparent(roof_sort_proxy, true)
		roof_root.z_index = 0
		if roof_light_root != null:
			roof_light_root.z_index = 1
	if ground_face != null:
		ground_face.reparent(world.ground_sort, true)
		ground_face.z_index = 0
	if ground_terrain != null:
		ground_terrain.reparent(world.map_layer_root, true)
		ground_terrain.z_index = 1
	if label != null and label.get_parent() != world.outdoor_sort:
		label.reparent(world.outdoor_sort, true)
		label.z_index = 2
	_refresh_label()


func sprite_layer_scale() -> float:
	var layers: Dictionary = data.get("sprite_layers", {})
	return clampf(float(layers.get("scale", 1.0)), 0.01, 8.0)


func sprite_layer_render_offset() -> Vector2:
	var layers: Dictionary = data.get("sprite_layers", {})
	var offset: Array = layers.get("render_offset", [0.0, 0.0])
	return Vector2(
		float(offset[0]) if offset.size() > 0 else 0.0,
		float(offset[1]) if offset.size() > 1 else 0.0)


func sprite_layer_source_origin() -> Vector2:
	var layers: Dictionary = data.get("sprite_layers", {})
	var origin: Array = layers.get("origin", [])
	if origin.size() >= 2:
		return Vector2(float(origin[0]), float(origin[1]))
	return Vector2(layer_origin)


func sprite_layer_image_to_local(image_point: Vector2) -> Vector2:
	return sprite_layer_render_offset() \
		+ (image_point - sprite_layer_source_origin()) * sprite_layer_scale()


func layer_visual_center_local() -> Vector2:
	var layers: Dictionary = data.get("sprite_layers", {})
	var bounds: Array = layers.get("visual_bounds_px", [])
	if bounds.size() >= 4:
		var center_image := Vector2(
			float(bounds[0]) + float(bounds[2]) * 0.5,
			float(bounds[1]) + float(bounds[3]) * 0.5)
		return sprite_layer_image_to_local(center_image)
	return Vector2(
		float(footprint.x) * CELL * 0.5,
		float(footprint.y) * CELL * 0.5)


func wall_foot_offset_y() -> float:
	var layers: Dictionary = data.get("sprite_layers", {})
	if layers.is_empty():
		return float(footprint.y) * CELL
	var source_origin := sprite_layer_source_origin()
	var origin_y := source_origin.y
	var foot_y := float(layers.get(
		"wall_foot_y_px",
		origin_y + float(footprint.y) * CELL))
	var wall_region: Array = layers.get("wall_region_px", [])
	if wall_region.size() >= 4:
		foot_y = float(wall_region[1]) + float(wall_region[3])
	return sprite_layer_image_to_local(Vector2(
		source_origin.x,
		foot_y)).y


func _load_interior_walk_cells(cfg: Dictionary) -> void:
	interior_walk_cells.clear()
	interior_interaction_cells.clear()
	interior_roam_grid.clear()
	interior_roam_grid_cells.clear()
	interior_walk_image = null
	var mask_path := str(cfg.get("walk_mask", ""))
	if mask_path == "" or not ResourceLoader.exists(mask_path):
		return
	var cache_key := "%s|%d,%d|%d,%d" % [
		mask_path,
		layer_origin.x,
		layer_origin.y,
		footprint.x,
		footprint.y,
	]
	var cached_value: Variant = _interior_nav_cache.get(cache_key, null)
	if cached_value is Dictionary:
		var cached: Dictionary = cached_value
		interior_walk_image = cached.get("image") as Image
		for cell_value in cached.get("walk_cells", []):
			interior_walk_cells.append(cell_value)
		for cell_value in cached.get("interaction_cells", []):
			interior_interaction_cells.append(cell_value)
		interior_roam_grid = cached.get("roam_grid", {})
		for cell_value in cached.get("roam_grid_cells", []):
			interior_roam_grid_cells.append(cell_value)
		return
	var texture: Texture2D = load(mask_path)
	if texture == null:
		return
	var image: Image = texture.get_image()
	if image == null:
		return
	if image.is_compressed():
		image.decompress()
	interior_walk_image = image
	var sample_step := 2
	var samples_per_side := CELL / sample_step
	var required := int(ceil(float(samples_per_side * samples_per_side) * 0.35))
	for cy in range(footprint.y):
		for cx in range(footprint.x):
			var walk_samples := 0
			var interaction_samples := 0
			for sy in range(0, CELL, sample_step):
				for sx in range(0, CELL, sample_step):
					var px := layer_origin.x + cx * CELL + sx
					var py := layer_origin.y + cy * CELL + sy
					if px < 0 or py < 0 or px >= image.get_width() or py >= image.get_height():
						continue
					var color := image.get_pixel(px, py)
					if _mask_color_matches(color, INTERIOR_WALK_MASK_COLOR):
						walk_samples += 1
					elif _mask_color_matches(color, INTERIOR_INTERACTION_MASK_COLOR):
						interaction_samples += 1
			if walk_samples >= required:
				interior_walk_cells.append(Vector2i(cx, cy))
			if interaction_samples >= required:
				interior_interaction_cells.append(Vector2i(cx, cy))
	_build_interior_roam_grid(image)
	_interior_nav_cache[cache_key] = {
		"image": image,
		"walk_cells": interior_walk_cells.duplicate(),
		"interaction_cells": interior_interaction_cells.duplicate(),
		"roam_grid": interior_roam_grid,
		"roam_grid_cells": interior_roam_grid_cells.duplicate(),
	}


static func debug_interior_nav_cache_size() -> int:
	return _interior_nav_cache.size()


func _mask_color_matches(color: Color, target: Color) -> bool:
	if color.a <= 0.05:
		return false
	var dr := color.r - target.r
	var dg := color.g - target.g
	var db := color.b - target.b
	return dr * dr + dg * dg + db * db <= MASK_COLOR_TOLERANCE_SQ


func _build_interior_roam_grid(image: Image) -> void:
	var footprint_px := Vector2(footprint * CELL)
	var grid_size := Vector2i(
		int(ceil(float(image.get_width()) / INTERIOR_NAV_STEP)),
		int(ceil(float(image.get_height()) / INTERIOR_NAV_STEP)))
	for gy in range(grid_size.y):
		for gx in range(grid_size.x):
			var image_center := Vector2(
				gx * INTERIOR_NAV_STEP + INTERIOR_NAV_STEP * 0.5,
				gy * INTERIOR_NAV_STEP + INTERIOR_NAV_STEP * 0.5)
			var local_center := image_center - Vector2(layer_origin)
			if local_center.x < INTERIOR_BODY_RADIUS or local_center.y < INTERIOR_BODY_RADIUS \
					or local_center.x > footprint_px.x - INTERIOR_BODY_RADIUS \
					or local_center.y > footprint_px.y - INTERIOR_BODY_RADIUS:
				continue
			if not _mask_clearance(image, image_center, INTERIOR_BODY_RADIUS):
				continue
			var grid_cell := Vector2i(gx, gy)
			interior_roam_grid[grid_cell] = true
			interior_roam_grid_cells.append(grid_cell)


func _mask_clearance(image: Image, center: Vector2, radius: float) -> bool:
	var diagonal := radius * 0.70710678
	var samples: Array[Vector2] = [
		Vector2.ZERO,
		Vector2(radius, 0.0),
		Vector2(-radius, 0.0),
		Vector2(0.0, radius),
		Vector2(0.0, -radius),
		Vector2(diagonal, diagonal),
		Vector2(-diagonal, diagonal),
		Vector2(diagonal, -diagonal),
		Vector2(-diagonal, -diagonal),
	]
	for offset in samples:
		var sample := Vector2i(roundi(center.x + offset.x), roundi(center.y + offset.y))
		if sample.x < 0 or sample.y < 0 \
				or sample.x >= image.get_width() or sample.y >= image.get_height():
			return false
		if not _mask_color_matches(
				image.get_pixel(sample.x, sample.y), INTERIOR_WALK_MASK_COLOR):
			return false
	return true


func _build_front_view(tex: Texture2D, rect: Rect2) -> void:
	# 旧的前视角：整张贴图铺满占地
	exterior = Sprite2D.new()
	exterior.name = "Exterior"
	exterior.texture = tex
	exterior.region_enabled = true
	exterior.region_rect = rect
	exterior.centered = false
	exterior.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	exterior.scale = Vector2(
		float(footprint.x * CELL) / maxf(rect.size.x, 1.0),
		float(footprint.y * CELL) / maxf(rect.size.y, 1.0))
	add_child(exterior)


func _build_three_quarter(tex: Texture2D, rect: Rect2, width: float, height: float) -> void:
	var cap_h := height * 0.26           # 屋顶顶面高度
	var side_w := width * 0.16           # 右侧墙宽度
	var base_color := DataRegistry.get_category_color(category())
	var roof_color := base_color.darkened(0.30)
	var side_color := base_color.darkened(0.55)
	var line := Color(0.08, 0.07, 0.10, 0.85)

	# 右侧墙：一块斜的深色面，接在正面右边
	side_face = Sprite2D.new()
	side_face.name = "SideFace"
	var side_poly := Polygon2D.new()
	side_poly.color = side_color
	side_poly.polygon = PackedVector2Array([
		Vector2(width - side_w * 0.2, 0),
		Vector2(width + side_w * 0.8, -cap_h * 0.75),
		Vector2(width + side_w * 0.8, height - cap_h * 0.75),
		Vector2(width - side_w * 0.2, height),
	])
	side_face.add_child(side_poly)
	add_child(side_face)

	# 正面：整张贴图保持原比例（不切图，避免把招牌、门窗切断）
	front_face = Sprite2D.new()
	front_face.name = "FrontFace"
	front_face.texture = tex
	front_face.region_enabled = true
	front_face.region_rect = rect
	front_face.centered = false
	front_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	front_face.scale = Vector2(width / rect.size.x, height / rect.size.y)
	front_face.position = Vector2.ZERO
	add_child(front_face)

	# 屋顶顶面：一块上窄下宽的梯形色块，盖在建筑上方
	roof_face = Sprite2D.new()
	roof_face.name = "RoofFace"
	var roof_poly := Polygon2D.new()
	roof_poly.color = roof_color
	roof_poly.polygon = PackedVector2Array([
		Vector2(0, 0),
		Vector2(width, 0),
		Vector2(width + side_w * 0.8, -cap_h),
		Vector2(side_w * 0.8, -cap_h),
	])
	roof_face.add_child(roof_poly)
	var roof_edge := Line2D.new()
	roof_edge.points = PackedVector2Array([
		Vector2(0, 0), Vector2(width, 0), Vector2(width + side_w * 0.8, -cap_h),
		Vector2(side_w * 0.8, -cap_h), Vector2(0, 0),
	])
	roof_edge.width = 2.0
	roof_edge.default_color = line
	roof_face.add_child(roof_edge)
	add_child(roof_face)

	exterior = front_face    # 兼容旧逻辑：用正面墙代表整体外观


func _build_label() -> void:
	label = Label.new()
	label.text = display_name()
	label.visible = false
	label.add_theme_font_size_override("font_size", 20)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("outline_size", 4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var layered_cfg: Dictionary = data.get("sprite_layers", {})
	var label_top: float = (
		sprite_layer_render_offset().y
			+ (-sprite_layer_source_origin().y - 28.0) * sprite_layer_scale()
	) if not layered_cfg.is_empty() else -30.0
	label.position = Vector2(-CELL, label_top)
	label.size = Vector2(footprint.x * CELL + CELL * 2, 28)
	add_child(label)


func display_name() -> String:
	var extra := ""
	if is_clinic() and doctor_quality() > 1:
		extra = " 名医%d" % doctor_quality()
	return "%s Lv.%d%s" % [str(data.get("name", id)), level, extra]


func set_level(new_level: int) -> void:
	level = max(1, new_level)
	_refresh_label()
	if world != null and world.has_signal("building_proxy_geometry_changed"):
		world.building_proxy_geometry_changed.emit(self)


func _refresh_label() -> void:
	if label:
		label.text = display_name()
		label.visible = world != null \
			and bool(world.get("building_labels_visible")) \
			and bool(data.get("show_label", true)) \
			and _render_chunk_visible


func category() -> String:
	return str(data.get("category", ""))


func is_clinic() -> bool:
	return category() == "medical"


func is_showroom() -> bool:
	return category() == "special"


func is_lodging() -> bool:
	return category() == "lodging"


func has_people_inside() -> bool:
	for collection in [guests, visitors]:
		for person in collection:
			if person != null and is_instance_valid(person) \
					and person.get_parent() == interior:
				return true
	return false


func interior_light_enabled(current_hour: float = -1.0) -> bool:
	if not is_lodging():
		return is_open_at(GameClock.hour_of_day())
	var hour := current_hour if current_hour >= 0.0 \
		else GameClock.current_hour()
	return hour < 24.0 and has_people_inside()


func is_reception() -> bool:
	return id == "reception"


func can_demolish_directly() -> bool:
	if bool(data.get("direct_demolish", false)):
		return true
	if is_reception() or is_lodging() or is_showroom() or is_clinic():
		return false
	return capacity() <= 0 and staff_slots() <= 0 and spend_value() <= 0


func room_capacity() -> int:
	# 能住几位客人：普通 1 人、自然风 2 人、现代风 3 人
	return maxi(1, int(data.get("room_slots", 1)))


func has_free_room(party_size: int = 1, party_ref: Party = null) -> bool:
	# 一屋只住一户：空房时按「整户人数」占名额（双人组要 2 人间、三人组要 3 人间）；
	# 已经有住客时，只放同一户的其他人进来，别的户一律看不到空位
	if not is_lodging():
		return false
	if guests.is_empty() and reserved_party == null:
		return party_size <= room_capacity()
	return party_ref != null and party_ref == reserved_party


func reserve_room_for_party(party_ref: Party, party_size: int) -> void:
	# 办入住时把整户的名额一次占好：同一户其他人随后到也不用再抢位子
	if party_ref == null:
		return
	reserved_party = party_ref
	reserved_room_size = maxi(party_size, 1)


func clear_room_reservation_if_empty() -> void:
	if guests.is_empty():
		reserved_party = null
		reserved_room_size = 0


func needs_staff() -> bool:
	# 度假屋和招待厅不需要雇员工
	return not (is_lodging() or is_reception())


func staff_slots() -> int:
	return mini(4, int(data.get("staff_slots", 1)))      # 一栋楼最多雇 4 名员工


func is_self_service() -> bool:
	# 自助设施（公共卫生间、共享单车租借所）：压根没有员工编制，
	# 所以既不该因为「没人上班」被扣心情，也不该因为「有人上班」被加心情。
	return staff_slots() <= 0


func add_guest(customer: Node2D) -> void:
	guests.append(customer)


func remove_guest(customer: Node2D) -> void:
	guests.erase(customer)
	clear_room_reservation_if_empty()      # 一户走光了：这间房才算重新空出来


func charge_stay(_customer: Node2D, nights: int) -> int:
	# 住宿费在结账时才产生
	if not is_lodging() or nights <= 0:
		return 0
	var fee := spend_value() * nights
	total_earned += fee
	return fee


func open_hour() -> float:
	return float(data.get("open_hour", 6))


func close_hour() -> float:
	return float(data.get("close_hour", 24))


func is_night_business() -> bool:
	# 营业时间跨过 24 点（例如 22 点到凌晨 4 点）
	return close_hour() < open_hour()


func is_open_at(hour: float) -> bool:
	var o := open_hour()
	var c := close_hour()
	if c > o:
		return hour >= o and hour < c
	return hour >= o or hour < c


func hours_text() -> String:
	return "%02d:00 - %02d:00" % [int(open_hour()), int(close_hour())]


func night_income_estimate() -> int:
	# 只在夜里营业的店（酒吧一类）：玩家选择休息 / 探索时按估算自动结算
	if not is_night_business():
		return 0
	var base := float(spend_value()) * float(capacity()) * 0.55
	var reputation_factor := clampf(0.6 + GameState.reputation / 120.0, 0.5, 1.8)
	var staff_factor := 0.25
	if not staff.is_empty():
		staff_factor = 0.35 + 0.65 * (staff_energy() / 100.0)
	return int(round(base * reputation_factor * staff_factor * (0.7 + 0.3 * PlayerStats.fame_multiplier())))


func capacity() -> int:
	# 最大同时招待人数：默认 1 级 3 人、每升一级 +1
	# （数据里可用 capacity_base / capacity_per_level 覆盖；不接客的设施如路灯写 capacity_base: 0，
	#  这样它永远不会被客人选中，也不会被算进「开门店铺」）
	var base := int(data.get("capacity_base", 3))
	if base <= 0:
		return 0
	return base + (level - 1) * int(data.get("capacity_per_level", 1))


func spend_value() -> int:
	var base := float(data.get("spend", 50))
	return int(round(base * (1.0 + 0.25 * float(level - 1))))


func mood_bonus() -> float:
	return float(data.get("mood_bonus", 0)) * float(level) + staff_mood_bonus()


func staff_mood_bonus() -> float:
	if not needs_staff():
		return 0.0      # 度假屋 / 招待厅没有员工也不影响心情
	if is_self_service():
		return 0.0      # 自助设施（卫生间 / 共享单车）没有员工编制
	if staff.is_empty():
		return -14.0    # 一个人都没有，客人体验很差
	var energy := staff_energy()
	if energy >= 60.0:
		return 4.0
	if energy >= 30.0:
		return 0.0
	return -12.0        # 全员状态很低


# ---------- 使用位 / 预定位（排队）----------
# 每个「使用位」配一个「预定位」：使用位是客人真正在店里消费的位子；
# 预定位是门口那一列排队位。客人拿到使用位（哪怕还在路上）就算占用；
# 使用位满了之后，别的客人会来占预定位、走到门口排着，等使用位空出来再顶上去。

func queue_slots() -> int:
	return capacity()


func _prune_slots() -> void:
	# 兜底：清掉已释放的客人引用。正常情况客人销毁时会自己还位子（customer 的 PREDELETE），
	# 这里只是保险，避免个别漏网路径让店铺的名单里留下「僵尸占位」。
	if not visitors.is_empty():
		for i in range(visitors.size() - 1, -1, -1):
			if not is_instance_valid(visitors[i]):
				visitors.remove_at(i)
	if not queued.is_empty():
		for i in range(queued.size() - 1, -1, -1):
			if not is_instance_valid(queued[i]):
				queued.remove_at(i)


func has_use_slot() -> bool:
	_prune_slots()
	return visitors.size() + reserved < capacity()


func has_queue_slot() -> bool:
	_prune_slots()
	return capacity() > 0 and queued.size() + queue_reserved < queue_slots()


func reserve_use_slot() -> bool:
	# 客人定下这家店时占住使用位：别的客人不会再选这家，直到他消费完（或改道 / 离场）
	if not has_use_slot():
		return false
	reserved += 1
	return true


func release_use_slot() -> void:
	# 使用位释放：客人改道 / 离场 / 进店（预定转正式占位）时都会走这里；
	# 空出来的位子立刻让排队的第一位顶上去
	reserved = maxi(0, reserved - 1)
	promote_queue()


func reserve_queue_slot() -> bool:
	# 占一个预定位（客人正在走过来排队的路上）
	if not has_queue_slot():
		return false
	queue_reserved += 1
	return true


func join_queue(customer: Node2D) -> void:
	# 走到门口：把「在途预定位」转成「站在队里」
	queue_reserved = maxi(0, queue_reserved - 1)
	if not queued.has(customer):
		queued.append(customer)


func leave_queue(customer: Node2D) -> void:
	# 客人不等了 / 离场：在队里就摘掉，还在半路就把在途预定位还回来
	if queued.has(customer):
		queued.erase(customer)
	else:
		queue_reserved = maxi(0, queue_reserved - 1)


func promote_queue() -> void:
	# 使用位空出来：让排队最前面的客人顶上（他会直接进店）
	_prune_slots()
	while visitors.size() + reserved < capacity() and not queued.is_empty():
		var next: Node2D = queued.pop_front()
		if next == null or not is_instance_valid(next):
			continue
		if next.has_method("promote_from_queue"):
			next.promote_from_queue(self)


func queue_cell(index: int) -> Vector2i:
	# 预定位：门口那一列往街上一格格排开（走不通就停在最后一格，客人会叠在一起）
	var door := door_cell()
	if index <= 0 or world == null:
		return door
	var last := door
	for i in range(1, index + 1):
		var candidate := door + Vector2i(0, i)
		if not world.is_walkable(candidate):
			break
		last = candidate
	return last


func queue_point(customer: Node2D) -> Vector2:
	_prune_slots()
	var idx: int = maxi(queued.find(customer), 0)
	return world.cell_center(queue_cell(idx))


func add_visitor(customer: Node2D) -> void:
	visitors.append(customer)


func remove_visitor(customer: Node2D) -> void:
	visitors.erase(customer)
	promote_queue()      # 有人消费完出来了：排队的第一位顶上


func on_guest_served() -> void:
	if is_self_service():
		return          # 自助设施没有员工编制，不算「没人上班」
	if staff.is_empty():
		if not understaffed_notice:
			understaffed_notice = true
			GameState.notice.emit("%s 没有员工，客人体验受影响" % str(data.get("name", id)))
		return
	var per := ENERGY_PER_GUEST / float(staff.size())
	for member in staff:
		member["energy"] = clampf(float(member.get("energy", 100.0)) - per, 0.0, 100.0)


# ---------- 员工 ----------

func hire_staff(quality: int = 1) -> bool:
	if staff.size() >= staff_slots():
		return false
	var member := {"energy": 85.0, "quality": quality}
	if service() == "cleaning":
		member["shift"] = next_shift()      # 保洁分白班/夜班，往人少的那班补
	staff.append(member)
	understaffed_notice = false
	_refresh_label()
	return true


func fill_staff() -> int:
	# 按编制把员工招满（完全测试模式用：所有建筑直接进入「人员齐备」状态）
	var hired := 0
	while hire_staff():
		hired += 1
	return hired


func fire_staff() -> bool:
	if staff.is_empty():
		return false
	staff.pop_back()
	_refresh_label()
	return true


# ---------- 班次（保洁间：白班 08:00-20:00，夜班 20:00-08:00；其它建筑不排班） ----------

func shift_counts() -> Dictionary:
	var day := 0
	var night := 0
	for m in staff:
		if str(m.get("shift", "day")) == "night":
			night += 1
		else:
			day += 1
	return {"day": day, "night": night}


func next_shift() -> String:
	# 下一名员工编入哪一班：哪班人少去哪个（一样多时先补白班）
	var counts := shift_counts()
	return "day" if int(counts.get("day", 0)) <= int(counts.get("night", 0)) else "night"


func shift_on_duty(shift_name: String, hour: float = -1.0) -> bool:
	# 白班 08:00-20:00，夜班 20:00-08:00；hour 省略时取当前游戏时间
	var h := hour if hour >= 0.0 else GameClock.hour_of_day()
	var is_day := h >= 8.0 and h < 20.0
	return is_day if shift_name != "night" else not is_day


func staff_energy() -> float:
	if staff.is_empty():
		return 0.0
	var total := 0.0
	for member in staff:
		total += float(member.get("energy", 0.0))
	return total / float(staff.size())


func daily_wage() -> int:
	return int(data.get("staff_wage", 0)) * staff.size()


func doctor_quality() -> int:
	if not is_clinic() or staff.is_empty():
		return 1
	var best := 1
	for member in staff:
		best = maxi(best, int(member.get("quality", 1)))
	return best


func upgrade_doctor_cost() -> int:
	var q := doctor_quality()
	if q >= 3:
		return 0
	return 1200 * q


func can_upgrade_doctor() -> bool:
	return is_clinic() and doctor_quality() < 3


func upgrade_doctor() -> bool:
	if not can_upgrade_doctor():
		return false
	var cost := upgrade_doctor_cost()
	if not GameState.spend(cost, "聘请名医"):
		return false
	for member in staff:
		member["quality"] = int(member.get("quality", 1)) + 1
		break
	if staff.is_empty():
		hire_staff(doctor_quality() + 1)
	_refresh_label()
	return true


# ---------- 升级 ----------

func max_level() -> int:
	return int(data.get("max_level", 3))


func upgrade_cost() -> int:
	var base := float(data.get("cost", 500))
	return int(round(base * (0.8 * float(level) + 0.4)))


func upgrade_items() -> Dictionary:
	var table: Dictionary = data.get("upgrade_items", {})
	return table.get(str(level + 1), {})


func can_upgrade() -> bool:
	if level >= max_level():
		return false
	if not GameState.can_afford(upgrade_cost()):
		return false
	for item_id in upgrade_items().keys():
		if GameState.item_count(item_id) < int(upgrade_items()[item_id]):
			return false
	return true


func upgrade_block_reason() -> String:
	if level >= max_level():
		return "已是最高等级"
	if not GameState.can_afford(upgrade_cost()):
		return "资金不足"
	for item_id in upgrade_items().keys():
		var need := int(upgrade_items()[item_id])
		if GameState.item_count(item_id) < need:
			return "缺少 %s ×%d" % [DataRegistry.item_name(item_id), need - GameState.item_count(item_id)]
	return ""


func upgrade() -> bool:
	if not can_upgrade():
		return false
	var cost := upgrade_cost()
	GameState.spend(cost, "升级")
	invested += cost
	for item_id in upgrade_items().keys():
		GameState.remove_item(item_id, int(upgrade_items()[item_id]))
	level += 1
	_refresh_label()
	return true


func refund_value() -> int:
	# 拆除时返还一半投入（升级花掉的也算进去）
	return int(round(float(invested) * 0.5))


func evacuate() -> void:
	# 拆除前把店里的客人 / 病人请出去，避免出现悬空引用
	for customer in visitors.duplicate():
		if is_instance_valid(customer):
			customer.force_leave(self)
	visitors.clear()
	for patient in patients.duplicate():
		if is_instance_valid(patient):
			patient.force_leave(self)
	patients.clear()
	for patient in treating.duplicate():
		if is_instance_valid(patient):
			patient.force_leave(self)    # 正在治疗的也要通知，否则他们会永远停在「治疗中」
	treating.clear()
	for guest in guests.duplicate():
		if is_instance_valid(guest):
			guest.force_leave(self)
	guests.clear()
	remove_janitors()      # 保洁间被拆：工人一并撤走


# ---------- 展厅 ----------

func display_capacity() -> int:
	var base := int(data.get("display_slots", 0))
	if base <= 0:
		return 0
	return base + (level - 1) * 3


func display_used() -> int:
	var total := 0
	for entry in displayed:
		total += int(entry.get("count", 0))
	return total


func display_score() -> int:
	var total := 0
	for entry in displayed:
		total += DataRegistry.rarity_weight(str(entry.get("item_id", ""))) * int(entry.get("count", 1))
	return total


func add_display(item_id: String, count: int = 1) -> bool:
	if not is_showroom():
		return false
	if display_used() + count > display_capacity():
		return false
	if not GameState.remove_item(item_id, count):
		return false
	for entry in displayed:
		if str(entry.get("item_id", "")) == item_id:
			entry["count"] = int(entry.get("count", 0)) + count
			return true
	displayed.append({"item_id": item_id, "count": count})
	return true


func remove_display(index: int, count: int = 1) -> bool:
	if index < 0 or index >= displayed.size():
		return false
	var entry: Dictionary = displayed[index]
	var take: int = mini(count, int(entry.get("count", 0)))
	if take <= 0:
		return false
	GameState.add_item(str(entry.get("item_id", "")), take)
	entry["count"] = int(entry.get("count", 0)) - take
	if int(entry["count"]) <= 0:
		displayed.remove_at(index)
	return true


func settle_display_sales() -> int:
	# 每天结算时，展厅里的东西会按稀有度与客流概率被买走
	if not is_showroom() or displayed.is_empty():
		return 0
	var income := 0
	var score := display_score()
	var chance := DevEvents.chance(
		"economy.showroom_sale",
		clampf(
			0.10 + 0.01 * float(score)
				+ 0.004 * float(GameState.daily_visitors),
			0.05,
			0.7))
	for entry in displayed.duplicate():
		if randf() > chance:
			continue
		var item_id := str(entry.get("item_id", ""))
		var price := int(round(float(DataRegistry.item_value(item_id)) * randf_range(1.05, 1.35) * PlayerStats.bargain_multiplier()))
		entry["count"] = int(entry.get("count", 0)) - 1
		income += price
		GameState.earn_item_sale(price)
		GameState.add_reputation(0.4)
		GameState.notice.emit("展厅成交：%s +%s" % [DataRegistry.item_name(item_id), GameState.format_money(price)])
		if int(entry["count"]) <= 0:
			displayed.erase(entry)
	return income


# ---------- 医院 ----------

func treat_level() -> int:
	return level if is_clinic() else 0


func treat_capacity() -> int:
	if not is_clinic():
		return 0
	return maxi(1, level + doctor_quality() - 1)


func treatment_seconds(illness: Dictionary) -> float:
	var hours := float(illness.get("treat_hours", 2.0))
	var quality := float(doctor_quality())
	# 一天 24 小时，按比例换算成游戏内秒数
	return hours * (GameClock.cycle_length_seconds / 24.0) / quality


func accept_patient(customer: Node2D) -> bool:
	if not is_clinic():
		return false
	patients.append(customer)
	_promote_patient()
	return true


func release_patient(customer: Node2D) -> void:
	patients.erase(customer)
	treating.erase(customer)


func _promote_patient() -> void:
	while treating.size() < treat_capacity() and not patients.is_empty():
		var next: Node2D = patients.pop_front()
		if next == null or not is_instance_valid(next):
			continue                     # 已经离场的病人：跳过，别塞进治疗列表
		treating.append(next)
		next.begin_treatment(self)


func door_point() -> Vector2:
	return global_position + Vector2(footprint.x * CELL * 0.5, footprint.y * CELL - 4)


func door_cell() -> Vector2i:
	# 门口：建筑正下方那一格。它是「首选」出入口（贴图上的门在这边），
	# 但不再是唯一出入口 —— 见 perimeter_cells()。
	@warning_ignore("integer_division")
	return cell + Vector2i(int(footprint.x / 2), footprint.y)


func perimeter_cells() -> Array:
	# 建筑外圈一圈格子（占地四周各向外一格），也就是「可以进出这栋楼的位置」。
	# 只返回格子，是否可通行由 world 判断。
	var out: Array = []
	var x0 := cell.x - 1
	var y0 := cell.y - 1
	var x1 := cell.x + footprint.x
	var y1 := cell.y + footprint.y
	for x in range(x0, x1 + 1):
		out.append(Vector2i(x, y0))
		out.append(Vector2i(x, y1))
	for y in range(y0 + 1, y1):
		out.append(Vector2i(x0, y))
		out.append(Vector2i(x1, y))
	return out


func entry_point() -> Vector2:
	# 入口的世界坐标（贴图上的门那一格中心），供朝向/距离判断用
	return Vector2(door_cell()) * float(CELL) + Vector2(CELL, CELL) * 0.5


func interior_point() -> Vector2:
	if not interior_walk_cells.is_empty():
		var walk_cell: Vector2i = interior_walk_cells.pick_random()
		return interior_cell_center(walk_cell)
	var margin := 20.0
	var w := footprint.x * CELL
	var h := footprint.y * CELL
	return global_position + Vector2(
		randf_range(margin, w - margin),
		randf_range(margin, h - margin))


func interior_mode() -> String:
	return str(data.get("interior_mode", "fixed"))


func can_roam_interior() -> bool:
	return interior_mode() == "roam" and not interior_roam_grid_cells.is_empty()


func interior_cell_center(local_cell: Vector2i) -> Vector2:
	return global_position + (Vector2(local_cell) + Vector2(0.5, 0.5)) * float(CELL)


func nearest_interior_walk_cell(from_world: Vector2) -> Vector2i:
	if interior_walk_cells.is_empty():
		return Vector2i.ZERO
	var best: Vector2i = interior_walk_cells[0]
	var best_dist := INF
	for local_cell in interior_walk_cells:
		var dist := from_world.distance_squared_to(interior_cell_center(local_cell))
		if dist < best_dist:
			best_dist = dist
			best = local_cell
	return best


func interior_entry_point(from_world: Vector2) -> Vector2:
	if interior_roam_grid_cells.is_empty():
		return interior_point()
	var grid_cell := nearest_interior_roam_grid_cell(from_world)
	return interior_roam_grid_point(grid_cell)


func interior_roam_target(from_world: Vector2) -> Vector2:
	var route := interior_roam_route(from_world)
	if route.is_empty():
		return interior_point()
	return route[route.size() - 1]


func interior_roam_grid_point(grid_cell: Vector2i) -> Vector2:
	var image_center := (Vector2(grid_cell) + Vector2(0.5, 0.5)) * float(INTERIOR_NAV_STEP)
	return global_position + image_center - Vector2(layer_origin)


func interior_roam_can_stand(world_point: Vector2, radius: float = INTERIOR_BODY_RADIUS) -> bool:
	if interior_walk_image == null:
		return false
	var image_center := world_point - global_position + Vector2(layer_origin)
	var local_center := image_center - Vector2(layer_origin)
	var footprint_px := Vector2(footprint * CELL)
	if local_center.x < radius or local_center.y < radius \
			or local_center.x > footprint_px.x - radius \
			or local_center.y > footprint_px.y - radius:
		return false
	return _mask_clearance(interior_walk_image, image_center, radius)


func nearest_interior_roam_grid_cell(from_world: Vector2) -> Vector2i:
	if interior_roam_grid_cells.is_empty():
		return Vector2i(-9999, -9999)
	var best: Vector2i = interior_roam_grid_cells[0]
	var best_dist := INF
	for grid_cell in interior_roam_grid_cells:
		var dist := from_world.distance_squared_to(interior_roam_grid_point(grid_cell))
		if dist < best_dist:
			best_dist = dist
			best = grid_cell
	return best


func interior_roam_route(from_world: Vector2) -> Array[Vector2]:
	var route: Array[Vector2] = []
	if interior_roam_grid_cells.is_empty():
		return route
	var start := nearest_interior_roam_grid_cell(from_world)
	for _attempt in range(16):
		var target: Vector2i = interior_roam_grid_cells.pick_random()
		if target == start:
			continue
		var cells := _interior_roam_grid_path(start, target)
		if cells.size() <= 1:
			continue
		for grid_cell in cells:
			route.append(interior_roam_grid_point(grid_cell))
		return route
	route.append(interior_roam_grid_point(start))
	return route


func _interior_roam_grid_path(from_cell: Vector2i, to_cell: Vector2i) -> Array[Vector2i]:
	var path: Array[Vector2i] = []
	if not interior_roam_grid.has(from_cell) or not interior_roam_grid.has(to_cell):
		return path
	var queue: Array[Vector2i] = [from_cell]
	var previous: Dictionary = {}
	previous[from_cell] = from_cell
	var head := 0
	var found := false
	var offsets: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
	while head < queue.size():
		var current: Vector2i = queue[head]
		head += 1
		if current == to_cell:
			found = true
			break
		for offset in offsets:
			var neighbor: Vector2i = current + offset
			if not interior_roam_grid.has(neighbor) or previous.has(neighbor):
				continue
			previous[neighbor] = current
			queue.append(neighbor)
	if not found:
		return path
	var cursor: Vector2i = to_cell
	while cursor != from_cell:
		path.push_front(cursor)
		var parent: Vector2i = previous[cursor]
		cursor = parent
	path.push_front(from_cell)
	return path


func apply_view_mode(mode: int) -> void:
	# 三种显示层：屋顶 / 屋内 / 地面。
	# 屋顶层和地面层都隐藏整组 InteriorLayer —— 里面的游客自然也不显示；
	# 只有「屋内」模式会打开 InteriorLayer。
	_applied_view_mode = mode
	_apply_view_mode_visibility()


func set_render_chunk_visible(value: bool) -> void:
	if _render_chunk_visible == value:
		return
	_render_chunk_visible = value
	_apply_view_mode_visibility()
	_refresh_label()


func render_chunk_visible() -> bool:
	return _render_chunk_visible


func render_world_bounds() -> Rect2:
	var bounds := Rect2(
		global_position - Vector2(CELL * 2.0, CELL * 4.0),
		Vector2(footprint * CELL) + Vector2(CELL * 4.0, CELL * 8.0))
	for sprite in [
		exterior,
		ground_face,
		ground_terrain,
		interior_texture,
		wall_texture,
		roof_texture,
		side_face,
		front_face,
		roof_face,
	]:
		var item := sprite as Sprite2D
		if item == null or not is_instance_valid(item) \
				or item.texture == null:
			continue
		var local_rect := item.get_rect()
		var corners := [
			item.to_global(local_rect.position),
			item.to_global(Vector2(
				local_rect.end.x,
				local_rect.position.y)),
			item.to_global(Vector2(
				local_rect.position.x,
				local_rect.end.y)),
			item.to_global(local_rect.end),
		]
		for corner in corners:
			bounds = bounds.expand(corner)
	return bounds.grow(CELL)


func _apply_view_mode_visibility() -> void:
	var show_roof_layer := _applied_view_mode == World.ViewMode.ROOF
	var show_interior_layer := _applied_view_mode == World.ViewMode.INTERIOR
	var show_ground_layer := _applied_view_mode == World.ViewMode.GROUND
	visible = _render_chunk_visible
	if ground_face:
		ground_face.visible = _render_chunk_visible and show_ground_layer
	if ground_terrain:
		ground_terrain.visible = _render_chunk_visible and show_roof_layer
	if roof_root:
		roof_root.visible = show_roof_layer
	if roof_sort_proxy:
		roof_sort_proxy.visible = _render_chunk_visible and show_roof_layer
	if interior:
		interior.visible = _render_chunk_visible and show_interior_layer
	if wall_texture:
		wall_texture.visible = _render_chunk_visible and show_roof_layer
	if roof_texture:
		roof_texture.visible = _render_chunk_visible and show_roof_layer
	if window_leak_root:
		window_leak_root.visible = _render_chunk_visible \
			and show_roof_layer
	if roof_light_root:
		roof_light_root.visible = _render_chunk_visible \
			and show_roof_layer
	if bool(data.get("always_visible", false)):
		if ground_face:
			ground_face.visible = false
		if ground_terrain:
			ground_terrain.visible = false
		if roof_root:
			roof_root.visible = true
		if roof_sort_proxy:
			roof_sort_proxy.visible = _render_chunk_visible
		if interior:
			interior.visible = false


func apply_roof_mode(show_roof: bool) -> void:
	# 兼容旧调用：true = 屋顶，false = 屋内
	apply_view_mode(World.ViewMode.ROOF if show_roof else World.ViewMode.INTERIOR)


func roof_visible() -> bool:
	return roof_root != null and roof_root.visible


func interior_visible() -> bool:
	return interior != null and interior.visible


func save_data() -> Dictionary:
	var staff_save: Array = []
	for member in staff:
		staff_save.append({
			"energy": float(member.get("energy", 100.0)),
			"quality": int(member.get("quality", 1)),
			"shift": str(member.get("shift", "day")),
		})
	return {
		"id": id,
		"cell": [cell.x, cell.y],
		"level": level,
		"rot": rot_step,
		"staff": staff_save,
		"displayed": displayed.duplicate(true),
	}


func apply_save(d: Dictionary) -> void:
	set_level(int(d.get("level", 1)))
	staff.clear()
	for member in d.get("staff", []):
		var staff_entry := {
			"energy": float(member.get("energy", 100.0)),
			"quality": int(member.get("quality", 1)),
		}
		if member.has("shift"):
			staff_entry["shift"] = str(member["shift"])
		staff.append(staff_entry)
	_ensure_staff_shifts()
	displayed.clear()
	for entry in d.get("displayed", []):
		displayed.append({"item_id": str(entry.get("item_id", "")), "count": int(entry.get("count", 1))})
	rot_step = int(d.get("rot", 0)) % 4
	_apply_rotation()
	_refresh_label()


func _ensure_staff_shifts() -> void:
	# 旧存档的保洁员工没有班次字段：按「往人少的一班补」的规则补上，保证白夜两班均衡
	if service() != "cleaning":
		return
	var missing := false
	for m in staff:
		if not m.has("shift"):
			missing = true
			break
	if not missing:
		return
	for m in staff:
		if not m.has("shift"):
			m["shift"] = next_shift()
