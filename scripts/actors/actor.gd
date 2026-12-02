extends Node2D
## 场地上的「会走路的角色」基类：格子寻路、沿路径行走、走路取帧、卡住检测。
## 顾客（Customer）和保洁工人（Janitor）都继承它，避免两边各写一套走位代码。
##
## 子类需要：
##   - 在 setup() 里给 world 赋值（world 为空时所有走位函数都会安全退出）
##   - 调 _build_sprite_base(贴图路径) 建精灵
##   - 覆盖 _walk_speed() 与 _anim_fps()（默认按顾客的 74 像素/秒、8 帧/秒）
##   - 卡住时想自定义处理就覆盖 _on_stuck()

const CELL := 32
# 这套素材的走路图是「列 = 方向，行 = 走路帧」
const DIR_DOWN := 0
const DIR_UP := 1
const DIR_LEFT := 2
const DIR_RIGHT := 3
# 视角风格：false = 按移动方向取帧（四方向，素材自带）；
#           true  = 开罗式正面视角（永远正面朝镜头，只播走路帧 + 小跳步）
const FRONT_FACING_ONLY := false

const DEFAULT_SPEED := 74.0
const DEFAULT_ANIM_FPS := 8.0
const WAYPOINT_REACHED := 3.0     # 离路径点这么近就算走到了
const STUCK_SECONDS := 5.0        # 位置多久没变算卡住
const FOOT_BOTTOM_OFFSET := 16.0
const FOOT_HALF_WIDTH := 6.0
const WATER_BANK_SAFE_LANE_Y := 4.0
const ICE_SPEED_MULT := 2.0 / 3.0
const ICE_ACCELERATION := 190.0
const ICE_FRICTION := 48.0
const ICE_STOP_SPEED := 0.5

var world: Node2D = null
var sprite: Sprite2D
var walk_texture: Texture2D
var idle_texture: Texture2D
var speed := DEFAULT_SPEED

var _path: Array = []
var _path_index := 0
var _walk_clock := 0.0
var _idle_blink_clock := 0.0
var _idle_blink_left := 0.0
var _idle_vframes := 1
var _moving_this_frame := false
var _facing_column := DIR_DOWN
var _stuck_time := 0.0
var _last_pos := Vector2.ZERO
var _ice_velocity := Vector2.ZERO


func _build_sprite_base(atlas: String, idle_atlas: String = "") -> void:
	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	walk_texture = load(atlas)
	sprite.texture = walk_texture
	sprite.hframes = 4
	sprite.vframes = 4
	sprite.frame = DIR_DOWN
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2(DataRegistry.SPRITE_SCALE, DataRegistry.SPRITE_SCALE)
	add_child(sprite)
	if idle_atlas != "" and ResourceLoader.exists(idle_atlas):
		idle_texture = load(idle_atlas)
		if idle_texture != null:
			var idle_frame_width := maxf(idle_texture.get_width() / 4.0, 1.0)
			_idle_vframes = maxi(1, roundi(idle_texture.get_height() / idle_frame_width))


# ---------- 可覆盖的钩子 ----------

func _walk_speed() -> float:
	# 走动速度（像素/游戏秒）。顾客会被共享单车改速，所以走这个函数取
	return speed


func _anim_fps() -> float:
	return DEFAULT_ANIM_FPS


func _on_stuck() -> void:
	# 默认处理：把位置纠正到最近的可通行格，并清掉当前路径
	if world == null:
		return
	var fixed: Vector2i = world.nearest_walkable(world.world_to_cell(global_position), 12)
	if fixed.x != -9999:
		global_position = world.cell_center(fixed)
	clear_path()


# ---------- 寻路与行走 ----------

func clear_path() -> void:
	_path = []
	_path_index = 0
	_ice_velocity = Vector2.ZERO


func has_path() -> bool:
	return (not _path.is_empty() and _path_index < _path.size()) \
		or not _ice_velocity.is_zero_approx()


func _start_path_to(target_cell: Vector2i) -> bool:
	if world == null:
		return false
	var from_cell: Vector2i = world.world_to_cell(global_position)
	if world.is_walkable(from_cell):
		return _commit_path(from_cell, target_cell)
	# 站在建筑内部/门里（不可通行格）：逐个候选口试，**只在真正算出路时才移动**，
	# 否则会把角色挪到一个同样走不出去的地方（实测会让客人站在不可通行格上）
	for candidate in _start_cell_candidates(from_cell):
		if not world.is_walkable(candidate):
			continue
		var path: Array = world.find_path_cells(candidate, target_cell)
		if path.is_empty():
			continue
		_on_start_cell_moved(candidate)
		global_position = world.cell_center(candidate)
		_path = path
		_path_index = 0
		reset_stuck_timer()
		return true
	clear_path()
	return false


func _commit_path(from_cell: Vector2i, target_cell: Vector2i) -> bool:
	var path: Array = world.find_path_cells(from_cell, target_cell)
	if path.is_empty():
		clear_path()
		return false
	_path = path
	_path_index = 0
	reset_stuck_timer()
	return true


func _start_cell_candidates(from_cell: Vector2i) -> Array:
	# 想从建筑里走出来时优先试哪些格子。基类只给「最近的可通行格」，
	# 顾客会覆盖成「这栋楼的所有出入口（门口优先）」。
	return [world.nearest_walkable(from_cell, 12)]


func _on_start_cell_moved(_to_cell: Vector2i) -> void:
	# 从建筑里挪出来之后的收尾（顾客会在这里清掉 _inside_building 并把节点挂回场地层）
	pass


func _follow_path(delta: float) -> bool:
	# 返回 true = 路径走完了（或没有路径需要走）。调用方据此进入「到达」判定。
	if _path.is_empty():
		return _settle_ice_motion(delta)
	while _path_index < _path.size():
		var waypoint := _path_waypoint(_path[_path_index])
		if global_position.distance_to(waypoint) < WAYPOINT_REACHED:
			_path_index += 1
			continue
		_step_towards(waypoint, delta)
		return false
	return _settle_ice_motion(delta)


func _path_waypoint(cell: Vector2i) -> Vector2:
	var waypoint: Vector2 = world.cell_center(cell)
	var near_north_bank: bool = bool(
			world.is_water_north_bank_cell(cell)) \
		or bool(world.is_water_north_bank_cell(
			cell + Vector2i.LEFT)) \
		or bool(world.is_water_north_bank_cell(
			cell + Vector2i.RIGHT))
	if near_north_bank:
		waypoint.y = float(cell.y * CELL) + WATER_BANK_SAFE_LANE_Y
	return waypoint


func _step_towards(point: Vector2, delta: float) -> void:
	if _is_on_ice():
		_step_on_ice_towards(point, delta)
		return
	_ice_velocity = Vector2.ZERO
	var from := global_position
	var dist := from.distance_to(point)
	if dist < 1.0:
		return
	var dir := (point - from) / dist
	# 高倍速下一帧能走很远，必须夹住步长，否则会冲过路径拐点
	var step := minf(_walk_speed() * delta, dist)
	var next_position := _resolve_water_bank_step(
		from,
		from + dir * step)
	if next_position.is_equal_approx(from):
		return
	global_position = next_position
	_update_animation(dir, delta)


func _is_on_ice() -> bool:
	if world == null or not world.has_method("is_ice_at"):
		return false
	return bool(world.call("is_ice_at", global_position))


func current_ice_velocity() -> Vector2:
	return _ice_velocity


func has_ice_velocity() -> bool:
	return not _ice_velocity.is_zero_approx()


func _step_on_ice_towards(point: Vector2, delta: float) -> void:
	var from := global_position
	var offset := point - from
	var dist := offset.length()
	var dir := offset / dist if dist > 0.001 else Vector2.ZERO
	var target_velocity := dir * _walk_speed() * ICE_SPEED_MULT
	_ice_velocity = _ice_velocity.move_toward(
		target_velocity,
		ICE_ACCELERATION * delta)
	if _ice_velocity.length() <= ICE_STOP_SPEED:
		_ice_velocity = Vector2.ZERO
	if _ice_velocity == Vector2.ZERO:
		return
	_move_ice_displacement(_ice_velocity * delta)
	_update_animation(_ice_velocity.normalized(), delta)


func _settle_ice_motion(delta: float) -> bool:
	if not _is_on_ice():
		_ice_velocity = Vector2.ZERO
		return true
	_ice_velocity = _ice_velocity.move_toward(
		Vector2.ZERO,
		ICE_FRICTION * delta)
	if _ice_velocity.length() <= ICE_STOP_SPEED:
		_ice_velocity = Vector2.ZERO
		return true
	_move_ice_displacement(_ice_velocity * delta)
	_update_animation(_ice_velocity.normalized(), delta)
	return false


func _move_ice_displacement(displacement: Vector2) -> void:
	var remaining := displacement.length()
	if remaining <= 0.001:
		return
	var move_dir := displacement.normalized()
	var guard := 0
	while remaining > 0.001 and guard < 24:
		guard += 1
		var chunk := minf(remaining, 8.0)
		remaining -= chunk
		var from := global_position
		var desired := _resolve_water_bank_step(
			from,
			from + move_dir * chunk)
		var moved := from
		var x_target := _resolve_water_bank_step(
			from,
			Vector2(desired.x, from.y))
		if _actor_position_walkable(x_target):
			moved.x = x_target.x
		else:
			_ice_velocity.x = 0.0
		var y_target := _resolve_water_bank_step(
			moved,
			Vector2(moved.x, desired.y))
		if _actor_position_walkable(y_target):
			moved.y = y_target.y
		else:
			_ice_velocity.y = 0.0
		if moved.is_equal_approx(from):
			break
		global_position = moved


func _actor_position_walkable(at: Vector2) -> bool:
	if world == null:
		return false
	if _actor_foot_blocked_at_water_bank(at):
		return false
	var foot_y := at.y + FOOT_BOTTOM_OFFSET - 1.0
	for offset_x in [-FOOT_HALF_WIDTH, 0.0, FOOT_HALF_WIDTH]:
		var cell: Vector2i = world.world_to_cell(
			Vector2(at.x + float(offset_x), foot_y))
		if not world.is_walkable(cell) or world.wall_cells.has(cell):
			return false
	return true


func _resolve_water_bank_step(from: Vector2, to: Vector2) -> Vector2:
	if world == null \
			or not world.has_method("is_water_north_bank_blocked_at"):
		return to
	if _actor_foot_blocked_at_water_bank(from) \
			or not _actor_foot_blocked_at_water_bank(to):
		return to
	var moved := from
	if not _actor_foot_blocked_at_water_bank(Vector2(to.x, from.y)):
		moved.x = to.x
	if not _actor_foot_blocked_at_water_bank(Vector2(moved.x, to.y)):
		moved.y = to.y
	return moved


func _actor_foot_blocked_at_water_bank(at: Vector2) -> bool:
	var foot_y := at.y + FOOT_BOTTOM_OFFSET
	return world.is_water_north_bank_blocked_at(
			Vector2(at.x - FOOT_HALF_WIDTH, foot_y)) \
		or world.is_water_north_bank_blocked_at(
			Vector2(at.x, foot_y)) \
		or world.is_water_north_bank_blocked_at(
			Vector2(at.x + FOOT_HALF_WIDTH, foot_y))


func _update_animation(dir: Vector2, delta: float) -> void:
	if sprite == null:
		return
	_moving_this_frame = true
	if walk_texture != null and sprite.texture != walk_texture:
		sprite.texture = walk_texture
		sprite.hframes = 4
		sprite.vframes = 4
	_walk_clock += delta
	var column := DIR_DOWN
	if not FRONT_FACING_ONLY:
		if absf(dir.x) > absf(dir.y):
			column = DIR_LEFT if dir.x < 0.0 else DIR_RIGHT
		else:
			column = DIR_DOWN if dir.y > 0.0 else DIR_UP
	_facing_column = column
	var step := int(_walk_clock * _anim_fps()) % 4
	sprite.frame = step * sprite.hframes + column
	# 正面视角下用小跳步表现走动，避免看起来像在滑行
	sprite.position.y = -2.0 if (FRONT_FACING_ONLY and step % 2 == 0) else 0.0


func _tick_idle_animation(scaled_delta: float) -> void:
	if sprite == null or idle_texture == null:
		return
	if _moving_this_frame:
		_moving_this_frame = false
		_idle_blink_clock = 0.0
		_idle_blink_left = 0.0
		return
	if sprite.texture != idle_texture:
		sprite.texture = idle_texture
		sprite.hframes = 4
		sprite.vframes = _idle_vframes
		sprite.position.y = 0.0
	_idle_blink_clock += scaled_delta
	if _idle_blink_left <= 0.0 and _idle_blink_clock >= 8.0:
		_idle_blink_clock = 0.0
		_idle_blink_left = 0.5
	var row := 0
	if _idle_vframes > 1 and _idle_blink_left > 0.0:
		row = 1
		_idle_blink_left = maxf(0.0, _idle_blink_left - scaled_delta)
	sprite.frame = row * sprite.hframes + _facing_column


# ---------- 卡住检测 ----------

func reset_stuck_timer() -> void:
	_stuck_time = 0.0
	_last_pos = global_position


func _check_stuck(delta: float) -> void:
	if _is_standing_still():
		# 站着不动是正常状态，不算卡住，否则会被反复传送
		reset_stuck_timer()
		return
	if global_position.distance_to(_last_pos) > 1.0:
		_last_pos = global_position
		_stuck_time = 0.0
		return
	_stuck_time += delta
	if _stuck_time < STUCK_SECONDS:
		return
	_stuck_time = 0.0
	_on_stuck()


func _is_standing_still() -> bool:
	# 子类覆盖：返回 true 表示「现在本来就不该动」
	return false
