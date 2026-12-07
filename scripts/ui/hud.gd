extends CanvasLayer
## 界面：顶部信息栏、建造菜单、提示、每日结算面板。

var world: Node2D
var build_system: Node2D
var building_panel: CanvasLayer
var inventory_panel: CanvasLayer
var exploration_panel: CanvasLayer
var stats_panel: CanvasLayer
var visitor_panel: CanvasLayer
var console_panel: CanvasLayer

var money_label: Label
var day_label: Label
var clock_label: Label
var facility_label: Label
var guest_label: Label
var fame_label: Label
var reputation_label: Label
var _guest_timer := 0.0
var pause_button: Button
var roof_button: Button
var build_button: Button
var inventory_button: Button
var stats_button: Button
var visitors_button: Button
var build_panel: PanelContainer
var build_list: VBoxContainer
var build_category_expanded: Dictionary = {}
var notice_label: Label
var settlement: Control
var settlement_box: VBoxContainer
var speed_buttons: Dictionary = {}
var pause_menu: Control
var pause_menu_button: Button
var pan_button: Button
var build_status: Label
var water_button: Button
var _cycle_settled := false
var _settlement_can_choose := true     # 当天还没做过选择时才显示「休息 / 探索 / 夜晚管理」
var ui_root: Control
var hide_button: Button
var ui_hidden := false
var player_button: Button
var player_hint: Label
var player_confirm: PanelContainer
var player_control := false               # 是否处于「自我操纵模式」

var celebrity_notice_seconds := 3.0       # 明星 / 富商到来提示的显示时长（秒）
var _notice_tween: Tween                  # 当前提示的淡出动画（新提示会顶掉旧的）
var _panel_button_signature := ""


func _ready() -> void:
	world = get_tree().get_first_node_in_group("world")
	build_system = get_node_or_null("../BuildSystem")
	building_panel = get_node_or_null("../BuildingPanel")
	inventory_panel = get_node_or_null("../InventoryPanel")
	exploration_panel = get_node_or_null("../ExplorationPanel")
	stats_panel = get_node_or_null("../StatsPanel")
	visitor_panel = get_node_or_null("../VisitorPanel")
	console_panel = get_node_or_null("../ConsolePanel")
	var root := UIKit.root_control()
	root.name = "UIRoot"
	add_child(root)

	# 常规界面统一挂在 ui_root 下，方便一键隐藏
	ui_root = Control.new()
	ui_root.name = "GameUI"
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ui_root)

	_build_top_bar(ui_root)
	_build_menu(ui_root)
	_build_hint(ui_root)
	_build_player_hint(ui_root)
	_build_player_confirm(ui_root)
	_build_notice(ui_root)
	_build_settlement(ui_root)
	_build_pause_menu(ui_root)
	_build_hide_button(root)
	if build_panel != null:
		build_panel.visibility_changed.connect(
			_on_build_panel_visibility_changed)
	if visitor_panel != null \
			and visitor_panel.has_signal("panel_visibility_changed"):
		visitor_panel.panel_visibility_changed.connect(
			_on_visitor_panel_visibility_changed)

	GameState.money_changed.connect(_on_money_changed)
	GameState.day_changed.connect(_on_day_changed)
	GameState.reputation_changed.connect(_on_reputation_changed)
	GameState.fame_changed.connect(_on_fame_changed)
	GameState.notice.connect(show_notice)
	GameState.celebrity_notice.connect(_on_celebrity_notice)
	GameClock.tick.connect(_on_tick)
	GameClock.day_finished.connect(_on_day_finished)
	GameClock.morning_started.connect(_on_morning_started)
	if console_panel and console_panel.has_signal("opened"):
		console_panel.opened.connect(_on_console_opened)
	if world:
		world.building_placed.connect(func(_b): _refresh_facility_label())
	if build_system and build_system.has_signal("selection_changed"):
		build_system.selection_changed.connect(_on_build_selection_changed)
	if build_system and build_system.has_signal("building_clicked"):
		build_system.building_clicked.connect(_on_build_mode_building_clicked)
	if build_system and build_system.has_signal("demolish_prompt_requested"):
		build_system.demolish_prompt_requested.connect(_on_demolish_prompt_requested)
	_refresh_all()
	_hide_pause_menu()
	_refresh_panel_button_highlights()


func _on_build_selection_changed(_what: String) -> void:
	_refresh_build_status()


func _on_build_panel_visibility_changed() -> void:
	if world != null:
		world.call("set_building_labels_visible", build_panel.visible)


func _on_visitor_panel_visibility_changed(is_visible: bool) -> void:
	if world != null:
		world.call("set_visitor_labels_visible", is_visible)


func _on_build_mode_building_clicked(building: Building) -> void:
	if build_system == null or build_system.is_painting() or build_system.is_demolishing():
		return
	if building_panel and _prepare_exclusive_ui("building", false, true):
		building_panel.open(building)


func _on_demolish_prompt_requested(building: Building) -> void:
	if building_panel and _prepare_exclusive_ui("building", true):
		building_panel.open_for_demolition(building)


func _refresh_build_status() -> void:
	# 明确告诉玩家：现在处于建造模式、拿着什么工具、怎么退出
	if build_status == null or build_system == null:
		return
	var what := ""
	if build_system.is_demolishing():
		what = "拆除模式：地砖与无交互设施直接拆除；商店等打开面板确认"
	elif build_system.is_painting():
		what = "铺地面：点或按住拖动地面生效"
	elif str(build_system.selected_id) != "":
		var data: Dictionary = DataRegistry.get_building(str(build_system.selected_id))
		what = "放置 %s：点地面放下" % str(data.get("name", build_system.selected_id))
	if what == "":
		build_status.text = "未选择工具：点上面的项目开始建造。"
		build_status.add_theme_color_override("font_color", Color(0.78, 0.80, 0.88))
	else:
		build_status.text = "▶ %s　｜　右键（或 ESC）退出建造模式" % what
		build_status.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	# 建造模式下把顶栏按钮高亮，一眼能看出当前状态
	if build_button:
		build_button.text = "建造中… (B)" if what != "" else "建造 (B)"


func _process(delta: float) -> void:
	# 累计游玩时长（会写进存档，标题界面里显示）
	if not GameClock.paused:
		GameState.playtime += delta
	_guest_timer += delta
	if _guest_timer >= 1.0:
		_guest_timer = 0.0
		_refresh_guest_label()
	if player_control and player_hint:
		var avatar := _player_avatar()
		player_hint.text = avatar.interaction_hint() if avatar != null else ""
	_refresh_panel_button_highlights()


func _refresh_panel_button_highlights() -> void:
	var active := ""
	if pause_menu and pause_menu.visible:
		active = "pause"
	elif build_panel and build_panel.visible:
		active = "build"
	elif visitor_panel and visitor_panel.is_open():
		active = "visitor"
	elif inventory_panel and inventory_panel.is_open():
		active = "inventory"
	elif stats_panel and stats_panel.is_open():
		active = "stats"
	if active == _panel_button_signature:
		return
	_panel_button_signature = active
	var pairs: Array = [
		[build_button, "build"],
		[visitors_button, "visitor"],
		[inventory_button, "inventory"],
		[stats_button, "stats"],
		[pause_menu_button, "pause"],
	]
	for pair in pairs:
		var button: Button = pair[0]
		if button:
			button.set_pressed_no_signal(active == str(pair[1]))


func _make_theme() -> Theme:
	return UIKit.theme()


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	return UIKit.panel_style(bg, border)


func _style_button(b: Button) -> void:
	var styles := {
		"normal": _panel_style(Color(0.16, 0.14, 0.20, 0.92), Color(0.42, 0.38, 0.52)),
		"hover": _panel_style(Color(0.24, 0.21, 0.30, 0.95), Color(0.72, 0.62, 0.35)),
		"pressed": _panel_style(Color(0.30, 0.26, 0.16, 0.98), Color(0.95, 0.80, 0.40)),
		"focus": _panel_style(Color(0.22, 0.20, 0.28, 0.95), Color(0.72, 0.62, 0.35)),
	}
	b.add_theme_font_size_override("font_size", 24)
	for key in styles.keys():
		b.add_theme_stylebox_override(key, styles[key])


func _build_top_bar(root: Control) -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 12
	bar.offset_top = 12
	bar.offset_right = -12
	bar.offset_bottom = 136
	bar.add_theme_stylebox_override("panel", _panel_style(Color(0.10, 0.09, 0.13, 0.88), Color(0.35, 0.32, 0.42)))
	root.add_child(bar)

	# 分两行排，避免按钮被挤出屏幕右边
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	bar.add_child(column)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	column.add_child(row)

	money_label = _make_label("", 30, Color(0.98, 0.85, 0.35))
	day_label = _make_label("", 26, Color(0.92, 0.92, 0.96))
	clock_label = _make_label("", 26, Color(0.80, 0.90, 1.0))
	reputation_label = _make_label("", 24, Color(0.90, 0.82, 1.0))
	for l: Label in [money_label, day_label, clock_label, reputation_label]:
		row.add_child(l)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	# 注意：这是「时间暂停」，和右上角的「菜单」（暂停菜单）是两件事
	pause_button = _make_button("暂停时间")
	pause_button.tooltip_text = "只停住时间，不打开菜单。"
	pause_button.pressed.connect(_toggle_pause)
	row.add_child(pause_button)

	for pair in [[GameClock.Speed.X1, "1x"], [GameClock.Speed.X2, "2x"], [GameClock.Speed.X4, "4x"]]:
		var b := _make_button(str(pair[1]))
		b.pressed.connect(_set_speed.bind(pair[0]))
		row.add_child(b)
		speed_buttons[pair[0]] = b

	# 64 倍速：调试 / 测试用，正式发布前删掉
	var fast := _make_button("64x")
	fast.tooltip_text = "测试用：64 倍速（正式版会移除）"
	fast.pressed.connect(_set_speed.bind(GameClock.Speed.X64))
	row.add_child(fast)
	speed_buttons[GameClock.Speed.X64] = fast

	# 第二行：设施概况与功能按钮
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 18)
	column.add_child(row2)

	facility_label = _make_label("", 24, Color(0.80, 0.94, 0.80))
	guest_label = _make_label("", 24, Color(0.95, 0.88, 0.75))
	fame_label = _make_label("", 24, Color(0.98, 0.86, 0.98))
	for l: Label in [facility_label, guest_label, fame_label]:
		row2.add_child(l)

	var spacer2 := Control.new()
	spacer2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(spacer2)

	roof_button = _make_button("当前显示：屋顶")
	roof_button.tooltip_text = "点击切换显示层：屋顶（看外观）→ 屋内（看店内顾客）→ 地面（只看地砖和路面）"
	roof_button.pressed.connect(_toggle_roof)
	row2.add_child(roof_button)

	inventory_button = _make_button("物资")
	inventory_button.toggle_mode = true
	inventory_button.pressed.connect(_toggle_inventory)
	row2.add_child(inventory_button)

	stats_button = _make_button("属性")
	stats_button.toggle_mode = true
	stats_button.pressed.connect(_toggle_stats)
	row2.add_child(stats_button)

	visitors_button = _make_button("游客状态")
	visitors_button.toggle_mode = true
	visitors_button.tooltip_text = "查看度假村里每位游客的状态；点名字让相机跟过去并用橙色括号标记"
	visitors_button.pressed.connect(_toggle_visitor_panel)
	row2.add_child(visitors_button)

	build_button = _make_button("建造 (B)")
	build_button.toggle_mode = true
	build_button.pressed.connect(_toggle_build_panel)
	row2.add_child(build_button)

	# 移动视口模式：进入后按住左键拖动即可平移视角（触控板 / 单键鼠标也方便）
	player_button = _make_button("自我操纵")
	player_button.tooltip_text = "进入后可用 WASD / 方向键走动、按 F 与建筑交互；再点一次退出（角色停在原地）"
	player_button.pressed.connect(_toggle_player_control)
	row2.add_child(player_button)

	pan_button = _make_button("移动视口")
	pan_button.tooltip_text = "进入后按住鼠标左键拖动即可移动视角，再点一次退出。"
	pan_button.pressed.connect(_toggle_pan_mode)
	row2.add_child(pan_button)

	# 暂停菜单的鼠标入口（原本只能按 ESC 打开，纯鼠标玩家无法存盘 / 回主菜单）
	pause_menu_button = _make_button("菜单")
	pause_menu_button.toggle_mode = true
	pause_menu_button.tooltip_text = "继续游戏 / 保存进度 / 回到主菜单（等同 ESC）"
	pause_menu_button.pressed.connect(_toggle_pause_menu)
	row2.add_child(pause_menu_button)


func _toggle_pan_mode() -> void:
	var cam := get_node_or_null("../Camera")
	if cam == null or not cam.has_method("toggle_pan_mode"):
		GameState.notice.emit("找不到相机，无法进入移动视口模式")
		return
	var on: bool = cam.toggle_pan_mode()
	pan_button.text = "移动视口：开" if on else "移动视口"
	if on:
		show_notice("移动视口模式：按住左键拖动视角，再点一次按钮退出")
	else:
		show_notice("已退出移动视口模式")


# ---------- 玩家角色（自我操纵模式） ----------

func _player_avatar() -> Node2D:
	return get_tree().get_first_node_in_group("player_avatar")


func player_control_on() -> bool:
	return player_control


func _toggle_player_control() -> void:
	set_player_control(not player_control)


func set_player_control(on: bool) -> void:
	var avatar := _player_avatar()
	if avatar == null:
		GameState.notice.emit("找不到玩家角色")
		return
	if on and visitor_panel:
		visitor_panel.clear_selection(false)   # 高亮与选中让位给自我操纵模式，相机由下面接管
	player_control = on
	avatar.set_controlled(on)
	if not avatar.use_reception_requested.is_connected(_on_use_reception_requested):
		avatar.use_reception_requested.connect(_on_use_reception_requested)
	var cam := get_node_or_null("../Camera")
	if cam and cam.has_method("set_follow"):
		if on:
			cam.set_follow(avatar, 2.4)
		else:
			cam.clear_follow()
	player_button.text = "退出操纵" if on else "自我操纵"
	if player_hint:
		player_hint.visible = on
	if player_confirm:
		player_confirm.visible = false
	if on:
		show_notice("自我操纵模式：WASD / 方向键走动，按 F 与建筑交互")
	else:
		show_notice("已退出自我操纵模式（角色停在原地）")


func _player_interact() -> void:
	var avatar := _player_avatar()
	if avatar == null:
		return
	var result: String = avatar.try_interact()
	match result:
		"leave":
			show_notice("已离开招待厅")
		"rent_bike":
			show_notice("租了共享单车（免费）：移动加速 2 游戏小时")
		"use_reception":
			pass    # 由 use_reception_requested 信号弹确认框
		_:
			show_notice("附近没有可以交互的东西")


func _on_use_reception_requested() -> void:
	if player_confirm:
		player_confirm.visible = true


func _on_player_confirm_yes() -> void:
	if player_confirm:
		player_confirm.visible = false
	var avatar := _player_avatar()
	if avatar:
		avatar.enter_reception()
	set_player_control(false)
	show_notice("已回到招待厅，退出自我操纵模式")


func reset_player_if_idle() -> void:
	# 24 点结算时调用：不在操纵模式就把角色放回招待厅里
	if player_control:
		return
	var avatar := _player_avatar()
	if avatar != null:
		avatar.reset_to_reception()


func _build_player_hint(root: Control) -> void:
	player_hint = _make_label("", 22, Color(0.98, 0.94, 0.72))
	player_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	player_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_hint.offset_left = -460
	player_hint.offset_right = 460
	player_hint.offset_top = -70
	player_hint.offset_bottom = -28
	player_hint.visible = false
	root.add_child(player_hint)


func _build_player_confirm(root: Control) -> void:
	player_confirm = PanelContainer.new()
	player_confirm.set_anchors_preset(Control.PRESET_CENTER)
	player_confirm.offset_left = -320
	player_confirm.offset_right = 320
	player_confirm.offset_top = -110
	player_confirm.offset_bottom = 110
	player_confirm.add_theme_stylebox_override("panel",
		_panel_style(Color(0.10, 0.09, 0.13, 0.97), Color(0.75, 0.62, 0.35)))
	player_confirm.visible = false
	root.add_child(player_confirm)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	player_confirm.add_child(box)
	var text := _make_label("确认回到招待厅并退出自我操纵模式？", 24, Color(0.98, 0.92, 0.75))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var yes := _make_button("是")
	yes.custom_minimum_size = Vector2(140, 56)
	yes.pressed.connect(_on_player_confirm_yes)
	row.add_child(yes)
	var no := _make_button("否")
	no.custom_minimum_size = Vector2(140, 56)
	no.pressed.connect(func() -> void:
		player_confirm.visible = false)
	row.add_child(no)
	box.add_child(row)


func _build_menu(root: Control) -> void:
	build_panel = PanelContainer.new()
	build_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	build_panel.offset_left = 16
	build_panel.offset_top = 148
	# 宽度用 offset_right 钉死。只设 size= 的话和锚点预设会互相覆盖，
	# 实测面板会缩到约 275 宽，按钮文字右边被切掉。
	build_panel.offset_right = 16 + 420
	build_panel.offset_bottom = 148 + 560
	build_panel.custom_minimum_size = Vector2(420, 0)
	build_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.10, 0.09, 0.13, 0.94), Color(0.40, 0.36, 0.50)))
	build_panel.visible = false
	root.add_child(build_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	# 必须显式横向填满：否则 VBox 只按子控件最小宽度排布，
	# 面板明明 420 宽，按钮和文字却被挤在约 285 宽的位置、右边被切掉
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_panel.add_child(box)

	box.add_child(_make_label("建造", 32, Color(0.98, 0.88, 0.55)))

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380, 600)
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	# 地面工具放最前面，铺路是最常用的操作
	list.add_child(_make_label("地面", 26, Color(0.85, 0.78, 0.55)))
	# 当前建造状态：告诉玩家现在拿着什么工具、怎么退出
	build_status = _make_label("", 21, Color(1.0, 0.85, 0.45))
	build_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(build_status)
	var demolish_button := _make_button("")
	demolish_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	demolish_button.text = "拆除建筑（返还一半投入）"
	demolish_button.tooltip_text = "先点建筑选中，再点一次确认拆除。展厅里的展品会退回仓库。"
	demolish_button.pressed.connect(_on_demolish_selected)
	list.add_child(demolish_button)
	var path_button := _make_button("")
	path_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	path_button.text = "铺地砖   %s/格" % GameState.format_money(3)
	path_button.tooltip_text = "客人可以在上面行走。按住左键可以连着铺。"
	path_button.pressed.connect(_on_ground_selected.bind(World.GROUND_PATH))
	list.add_child(path_button)
	var stone_button := _make_button("")
	stone_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	stone_button.text = "铺设石砖地   %s/格" % GameState.format_money(30)
	stone_button.tooltip_text = "Ninja Adventure 石砖占位素材。客人可以在上面行走。"
	stone_button.pressed.connect(_on_ground_selected.bind(World.GROUND_STONE_TILE))
	list.add_child(stone_button)
	var lawn_button := _make_button("")
	lawn_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	lawn_button.text = "铺设修剪草坪   %s/格" % GameState.format_money(1)
	lawn_button.tooltip_text = "修剪过的可行走草坪，客人可以行走。"
	lawn_button.pressed.connect(_on_ground_selected.bind(World.GROUND_LAWN))
	list.add_child(lawn_button)
	water_button = _make_button("")
	water_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	water_button.text = "开凿水地块   %s/格" % GameState.format_money(45)
	water_button.tooltip_text = "逐格绘制可连通水域。水格不可行走，也不能直接盖建筑。"
	water_button.pressed.connect(_on_ground_selected.bind(World.GROUND_WATER))
	list.add_child(water_button)
	var grass_button := _make_button("")
	grass_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	grass_button.text = "恢复草地   %s/格" % GameState.format_money(1)
	grass_button.tooltip_text = "未修剪的草地，客人不会走上去。可以用来撤掉铺错的地面。"
	grass_button.pressed.connect(_on_ground_selected.bind(World.GROUND_WILD))
	list.add_child(grass_button)
	var walk_hint := _make_label("客人只走地砖、石砖地和修剪草坪，记得把店门口连到主路。水和草地不可通行，建筑不能盖在水面上。", 19, Color(0.85, 0.85, 0.9))
	walk_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(walk_hint)

	# 建筑清单单独放一个容器：知名度涨上去以后要能重新生成，
	# 否则「（知名度 XXX 解锁）」的置灰按钮会一直灰着，直到重开游戏。
	build_list = VBoxContainer.new()
	build_list.add_theme_constant_override("separation", 8)
	build_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(build_list)
	_refresh_build_list()


func _refresh_build_list() -> void:
	for child in build_list.get_children():
		build_list.remove_child(child)
		child.queue_free()
	for cat_id in DataRegistry.category_order:
		var cat: Dictionary = DataRegistry.categories[cat_id]
		var category_box := VBoxContainer.new()
		category_box.add_theme_constant_override("separation", 4)
		build_list.add_child(category_box)
		var expanded := bool(build_category_expanded.get(cat_id, true))
		var header := _make_button("")
		header.alignment = HORIZONTAL_ALIGNMENT_LEFT
		header.toggle_mode = true
		header.button_pressed = expanded
		header.custom_minimum_size = Vector2(0, 48)
		header.add_theme_font_size_override("font_size", 24)
		header.add_theme_color_override(
			"font_color",
			DataRegistry.get_category_color(cat_id))
		var category_content := VBoxContainer.new()
		category_content.add_theme_constant_override("separation", 6)
		category_content.visible = expanded
		category_box.add_child(header)
		category_box.add_child(category_content)
		header.toggled.connect(_on_build_category_toggled.bind(
			cat_id,
			header,
			category_content))
		var item_count := 0
		for id in DataRegistry.building_order:
			var data: Dictionary = DataRegistry.get_building(id)
			if str(data.get("category", "")) != str(cat_id):
				continue
			if bool(data.get("hidden", false)):
				continue      # 已淘汰的旧建筑不再显示
			item_count += 1
			var b := _make_button("")
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var unlock_fame := int(data.get("unlock_fame", 0))
			if GameState.fame < float(unlock_fame):
				b.text = "%s   （知名度 %d 解锁）" % [str(data.get("name", id)), unlock_fame]
				b.disabled = true
			else:
				b.text = "%s   %s" % [str(data.get("name", id)), GameState.format_money(int(data.get("cost", 0)))]
			b.tooltip_text = "%s\n造价 %s ｜ 同时招待 %d 人（1 级，每升一级 +1）｜ 平均消费 %d" % [
				str(data.get("description", "")),
				GameState.format_money(int(data.get("cost", 0))),
				int(data.get("capacity_base", 3)),
				int(data.get("spend", 0)),
			]
			b.pressed.connect(_on_build_selected.bind(id))
			category_content.add_child(b)
		_update_build_category_header(
			header,
			str(cat.get("name", cat_id)),
			item_count,
			expanded)


func _on_build_category_toggled(
		expanded: bool,
		cat_id: String,
		header: Button,
		content: VBoxContainer) -> void:
	build_category_expanded[cat_id] = expanded
	content.visible = expanded
	var item_count := content.get_child_count()
	_update_build_category_header(
		header,
		str(DataRegistry.categories.get(
			cat_id,
			{}).get("name", cat_id)),
		item_count,
		expanded)


func _update_build_category_header(
		header: Button,
		category_name: String,
		item_count: int,
		expanded: bool) -> void:
	header.text = "%s %s  (%d)" % [
		"▼" if expanded else "▶",
		category_name,
		item_count,
	]


func _build_hint(root: Control) -> void:
	# 提示条：键盘都是快捷方式，鼠标都能做（右键退出建造、顶栏「菜单」存盘）
	var hint := _make_label("点建筑查看详情 ｜ 建造：顶栏「建造」→ 点地面，右键退出 ｜ 视角：中键拖 / 「移动视口」后左键拖 / 滚轮缩放 ｜ 顶栏：物资 属性 显示层 倍速 菜单 ｜ 快捷键 B V R H 空格 1/2/3/4 ESC", 20, Color(0.85, 0.85, 0.92, 0.85))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_top = -46
	hint.offset_bottom = -12
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)


func _build_hide_button(root: Control) -> void:
	# 右下角：一键隐藏 / 显示界面（放在 ui_root 之外，隐藏后依然能点回来）
	hide_button = _make_button("隐藏界面 (H)")
	hide_button.custom_minimum_size = Vector2(200, 56)
	hide_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hide_button.offset_left = -220
	hide_button.offset_right = -16
	hide_button.offset_top = -74
	hide_button.offset_bottom = -18
	hide_button.pressed.connect(_toggle_ui)
	root.add_child(hide_button)


func _toggle_ui() -> void:
	ui_hidden = not ui_hidden
	ui_root.visible = not ui_hidden
	if ui_hidden:
		_prepare_exclusive_ui("", true)
	hide_button.text = "显示界面 (H)" if ui_hidden else "隐藏界面 (H)"
	if ui_hidden:
		show_notice("界面已隐藏，按 H 或点右下角按钮可以恢复")


func _build_pause_menu(root: Control) -> void:
	pause_menu = Control.new()
	pause_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(pause_menu)

	var dim := ColorRect.new()
	dim.color = Color(0.04, 0.04, 0.06, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_menu.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.12, 0.11, 0.16, 0.98), Color(0.85, 0.72, 0.40)))
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	box.add_child(_make_label("游戏暂停", 52, Color(0.98, 0.88, 0.55)))
	box.add_child(_make_label("时间已经停住，慢慢安排就好。按 ESC 也可以回到游戏。", 22, Color(0.85, 0.88, 0.95)))
	box.add_child(_make_label("提示：点建筑可以升级、雇员工；右上角「物资」「属性」是仓库与属性面板。", 20, Color(0.78, 0.80, 0.88)))
	box.add_child(_make_label("按「/」打开指令台：查某位游客的完整状态（/who 名字）、找疑似卡住的客人（/stuck）、把问题记进日志（/mark 备注）。", 20, Color(0.78, 0.80, 0.88)))
	box.add_child(UIKit.spacer(6))

	var resume := _make_button("继续游戏")
	resume.custom_minimum_size = Vector2(360, 64)
	resume.pressed.connect(_toggle_pause_menu)
	box.add_child(resume)

	var save_button := _make_button("保存进度")
	save_button.custom_minimum_size = Vector2(360, 64)
	save_button.pressed.connect(_manual_save)
	box.add_child(save_button)

	var menu_button := _make_button("回到主菜单")
	menu_button.custom_minimum_size = Vector2(360, 64)
	menu_button.pressed.connect(_back_to_title)
	box.add_child(menu_button)

	box.add_child(_make_label("每天 24 点结算时会自动保存到当前存档。", 20, Color(0.8, 0.83, 0.9)))


func _hide_pause_menu() -> void:
	# 主菜单已经在标题界面处理，这里不再弹开始菜单
	_set_pause_menu_visible(false)


func _toggle_pause_menu() -> void:
	if pause_menu.visible:
		_set_pause_menu_visible(false)
		return
	if not _prepare_exclusive_ui("pause", true):
		return
	_set_pause_menu_visible(true)


func _set_pause_menu_visible(on: bool) -> void:
	if pause_menu:
		pause_menu.visible = on
	GameClock.paused = on
	if pause_button:
		pause_button.text = "继续时间" if on else "暂停时间"
	_refresh_panel_button_highlights()


func _on_console_opened() -> void:
	if not _prepare_exclusive_ui("console", true) and console_panel:
		console_panel.close_console()


func _prepare_exclusive_ui(except_name: String, cancel_build: bool = true,
		preserve_build_panel: bool = false) -> bool:
	# 所有主界面弹窗走同一个互斥入口：先退出建造状态，再关闭其余面板。
	if exploration_panel and exploration_panel.is_open() and except_name != "exploration":
		return false
	if cancel_build and build_system:
		build_system.cancel()
	if except_name != "build" and not preserve_build_panel and build_panel:
		build_panel.visible = false
	if except_name != "building" and building_panel and building_panel.is_open():
		building_panel.close()
	if except_name != "inventory" and inventory_panel and inventory_panel.is_open():
		inventory_panel.close()
	if except_name != "stats" and stats_panel and stats_panel.is_open():
		stats_panel.close()
	if except_name != "visitor" and visitor_panel and visitor_panel.is_open():
		visitor_panel.close()
	if except_name != "console" and console_panel and console_panel.is_open():
		console_panel.close_console()
	if except_name != "pause" and pause_menu and pause_menu.visible:
		_set_pause_menu_visible(false)
	if player_confirm:
		player_confirm.visible = false
	_refresh_panel_button_highlights()
	return true


func _manual_save() -> void:
	if SaveManager.save_game():
		GameState.notice.emit("已保存到存档 %d" % SaveManager.active_slot)
		show_notice("已保存到存档 %d（%s）" % [
			SaveManager.active_slot,
			SeasonCalendar.format_date(GameState.day),
		])
	else:
		GameState.notice.emit("保存失败")


func _back_to_title() -> void:
	SaveManager.save_game()
	pause_menu.visible = false
	GameClock.paused = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _toggle_inventory() -> void:
	if inventory_panel == null:
		return
	if inventory_panel.is_open():
		inventory_panel.close()
		_refresh_panel_button_highlights()
		return
	if _prepare_exclusive_ui("inventory", true):
		inventory_panel.toggle()
		_refresh_panel_button_highlights()


func _toggle_stats() -> void:
	if stats_panel == null:
		return
	if stats_panel.is_open():
		stats_panel.close()
		_refresh_panel_button_highlights()
		return
	if _prepare_exclusive_ui("stats", true):
		stats_panel.toggle()
		_refresh_panel_button_highlights()


func _toggle_visitor_panel() -> void:
	if visitor_panel == null:
		GameState.notice.emit("游客状态面板不可用")
		return
	if visitor_panel.is_focused():
		visitor_panel.exit_focus()      # 对焦中：先退出对焦（面板保持打开，相机停在原地）
		return
	if visitor_panel.is_open():
		visitor_panel.close()
		_refresh_panel_button_highlights()
		return
	if _prepare_exclusive_ui("visitor", true):
		visitor_panel.toggle()
		_refresh_panel_button_highlights()


func _build_notice(root: Control) -> void:
	notice_label = _make_label("", 26, Color(1, 1, 1))
	notice_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	notice_label.offset_top = -110
	notice_label.offset_bottom = -70
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notice_label.modulate.a = 0.0
	root.add_child(notice_label)


func _build_settlement(root: Control) -> void:
	settlement = Control.new()
	settlement.set_anchors_preset(Control.PRESET_FULL_RECT)
	settlement.visible = false
	root.add_child(settlement)

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	settlement.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	settlement.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.12, 0.11, 0.16, 0.98), Color(0.85, 0.72, 0.40)))
	panel.custom_minimum_size = Vector2(720, 0)
	center.add_child(panel)

	settlement_box = VBoxContainer.new()
	settlement_box.add_theme_constant_override("separation", 14)
	panel.add_child(settlement_box)


func _make_label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	return l


func _make_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(96, 56)
	_style_button(b)
	return b


# ---------- 交互 ----------

func _unhandled_input(event: InputEvent) -> void:
	if console_panel and console_panel.is_open():
		return      # 指令台打开时游戏快捷键全部让位（ESC 由指令台自己处理）
	if pause_menu and pause_menu.visible:
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_toggle_pause_menu()
		return
	if exploration_panel and exploration_panel.is_open():
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			exploration_panel.close()
		return
	if stats_panel and stats_panel.is_open():
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			stats_panel.close()
		return
	if visitor_panel and visitor_panel.is_open() \
			and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if visitor_panel.is_focused():
			visitor_panel.exit_focus()      # 第一次 ESC：退出对焦（相机停在原地）
		else:
			visitor_panel.close()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_handle_world_click(event.position)
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	match key:
		KEY_SPACE:
			_toggle_pause()
		KEY_R:
			_toggle_roof()
		KEY_B:
			_toggle_build_panel()
		KEY_V:
			_toggle_inventory()
		KEY_H:
			_toggle_ui()
		KEY_ESCAPE:
			if player_confirm and player_confirm.visible:
				player_confirm.visible = false
				return
			if building_panel and building_panel.is_open():
				building_panel.close()
				return
			if inventory_panel and inventory_panel.is_open():
				inventory_panel.close()
				return
			if build_panel and build_panel.visible:
				build_panel.visible = false
				if build_system:
					build_system.cancel()
				return
			if build_system and (build_system.selected_id != "" or build_system.is_painting() or build_system.is_demolishing()):
				build_system.cancel()
				return
			_toggle_pause_menu()
		KEY_F:
			if player_control:
				_player_interact()
			else:
				GameClock.skip_to_end_of_day()
		KEY_1:
			_set_speed(GameClock.Speed.X1)
		KEY_2:
			_set_speed(GameClock.Speed.X2)
		KEY_3:
			_set_speed(GameClock.Speed.X4)
		KEY_4:
			_set_speed(GameClock.Speed.X64)


func _handle_world_click(screen_pos: Vector2) -> void:
	if world == null:
		return
	if build_system and (build_system.selected_id != "" \
			or build_system.is_painting() or build_system.is_demolishing()):
		return   # 建造 / 铺地 / 拆除模式下的世界点击由建造系统处理
	var canvas := get_viewport().get_canvas_transform()
	var world_pos: Vector2 = canvas.affine_inverse() * screen_pos
	var cell: Vector2i = world.world_to_cell(world_pos)
	var picked: Building = world.building_at(cell)
	if picked:
		if building_panel and _prepare_exclusive_ui("building", true):
			building_panel.open(picked)
	elif building_panel and building_panel.is_open():
		building_panel.close()


func _toggle_pause() -> void:
	GameClock.toggle_pause()
	pause_button.text = "继续时间" if GameClock.paused else "暂停时间"


func _set_speed(speed: int) -> void:
	GameClock.set_speed(speed)
	for key in speed_buttons.keys():
		var b: Button = speed_buttons[key]
		b.modulate = Color(1, 1, 1) if key == speed else Color(0.62, 0.62, 0.68)


func _toggle_roof() -> void:
	if world == null:
		return
	world.cycle_view_mode()
	_refresh_view_button()


func _refresh_view_button() -> void:
	if roof_button == null or world == null:
		return
	roof_button.text = "当前显示：%s" % world.view_mode_name()


func _toggle_build_panel() -> void:
	if build_panel.visible:
		build_panel.visible = false
		if build_system:
			build_system.cancel()
		_refresh_panel_button_highlights()
		return
	if not _prepare_exclusive_ui("build", false):
		return
	build_panel.visible = true
	_refresh_build_list()      # 打开时重算一次解锁状态
	_refresh_panel_button_highlights()


func _on_build_selected(id: String) -> void:
	if build_system:
		build_system.select(id)
	show_notice("已选择：%s ｜ 点击地面放置，右键或 ESC 取消" % str(DataRegistry.get_building(id).get("name", id)))


func _on_ground_selected(kind: String) -> void:
	if build_system:
		build_system.select_ground(kind)
	var ground_name := "地砖"
	if kind == World.GROUND_LAWN:
		ground_name = "修剪草坪"
	elif kind == World.GROUND_WILD:
		ground_name = "草地"
	elif kind == World.GROUND_STONE_TILE:
		ground_name = "石砖地"
	elif kind == World.GROUND_WATER:
		ground_name = "水地块"
	show_notice("铺设%s：点击或按住左键刷，右键 / ESC 取消" % ground_name)


func _on_demolish_selected() -> void:
	enter_demolish_mode()


func enter_demolish_mode() -> void:
	if build_system == null:
		return
	if not _prepare_exclusive_ui("build", true):
		return
	build_system.select_demolish()
	build_panel.visible = true
	_refresh_build_list()
	_refresh_build_status()
	_refresh_panel_button_highlights()
	show_notice("拆除模式：地砖和路灯直接拆除；商店等会先打开面板确认。ESC 取消")


func _on_money_changed(_value: int) -> void:
	_refresh_money()


func _on_day_changed(_day: int) -> void:
	_refresh_day()


func _on_reputation_changed(_value: float) -> void:
	_refresh_reputation()


func _on_fame_changed(_value: float) -> void:
	_refresh_fame()
	# 知名度跨过门槛时，建造菜单里的置灰项要立刻变成可点
	if build_panel and build_panel.visible:
		_refresh_build_list()


func _on_tick(_progress: float, _hour: float) -> void:
	clock_label.text = "时间 %s" % GameClock.time_text()


func _refresh_all() -> void:
	_refresh_money()
	_refresh_day()
	_refresh_facility_label()
	_refresh_guest_label()
	_refresh_reputation()
	_refresh_fame()
	_refresh_view_button()
	clock_label.text = "时间 %s" % GameClock.time_text()


func _refresh_money() -> void:
	money_label.text = "资金 %s" % GameState.format_money(GameState.money)


func _refresh_day() -> void:
	day_label.text = SeasonCalendar.format_date(GameState.day)


func _refresh_facility_label() -> void:
	var count: int = world.buildings.size() if world else 0
	facility_label.text = "设施 %d 座" % count


func _refresh_guest_label() -> void:
	if world == null:
		return
	# 按「customers」组统计：进店消费 / 回房休息的顾客会被换到建筑内部节点下，
	# 只数 customers_root 的子节点会漏掉一大截（和游客状态面板的数对不上）
	var n := 0
	for node in get_tree().get_nodes_in_group("customers"):
		if not (node is Customer):
			continue
		var c: Customer = node
		if c.is_queued_for_deletion() or c.state == Customer.State.DONE:
			continue
		n += 1
	guest_label.text = "游客 %d 人" % n


func _refresh_reputation() -> void:
	reputation_label.text = "口碑 %.1f" % GameState.reputation


func _refresh_fame() -> void:
	fame_label.text = "知名度 %.0f" % GameState.fame


func show_notice(text: String) -> void:
	show_notice_for(text, 2.2, Color(1, 1, 1))


func _on_celebrity_notice(text: String) -> void:
	# 明星 / 富商到来：金色、3 秒
	show_notice_for(text, celebrity_notice_seconds, Color(0.98, 0.80, 0.38))


func show_notice_for(text: String, seconds: float, color: Color) -> void:
	notice_label.text = text
	notice_label.add_theme_color_override("font_color", color)
	notice_label.modulate.a = 1.0
	# 顶掉上一条提示的淡出动画：否则旧动画会继续把 alpha 拉低，
	# 新提示（尤其是 3 秒的贵客提示）会半透明地「灰」在那里
	if _notice_tween != null and _notice_tween.is_valid():
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(seconds)
	_notice_tween.tween_property(notice_label, "modulate:a", 0.0, 0.8)


func _on_day_finished() -> void:
	# 每日结算顺序：展厅成交 → 发工资 → 夜间带回物资 → 生成结算报告 → 自动存档
	# 玩家角色：不在自我操纵模式就放回招待厅（不会让他停在野外过夜的位置）
	reset_player_if_idle()
	if world and not _cycle_settled:
		_cycle_settled = true
		world.settle_showroom_sales()
		world.pay_daily_wages()
		var gained: Array = world.night_yield()
		if not gained.is_empty():
			var parts: Array = []
			for entry in gained:
				parts.append("%s×%d" % [DataRegistry.item_name(str(entry.get("id", ""))), int(entry.get("count", 1))])
			GameState.notice.emit("夜间带回：" + ", ".join(parts))
	var report := GameState.day_report()
	var fame_report := GameState.apply_daily_fame()
	SaveManager.save_game()
	GameClock.paused = true
	pause_button.text = "继续时间"
	_settlement_can_choose = true        # 新的一次结算：重新给出三个选择
	_show_settlement(report)
	if not fame_report.is_empty():
		show_notice("知名度 %+.0f（游客 %d 人 ｜ 明星 +%d ｜ 日常 -1）" % [
			float(fame_report.get("delta", 0.0)), int(fame_report.get("visitors", 0)),
			int(fame_report.get("star", 0.0))])


func _show_settlement(report: Dictionary) -> void:
	# 先藏起来再重建，避免 queue_free 还没生效时新旧按钮同时显示
	for child in settlement_box.get_children():
		settlement_box.remove_child(child)
		child.queue_free()
	settlement.visible = true
	settlement_box.add_child(_make_label("%s · 结算" % SeasonCalendar.format_date(
		int(report.get("day", 1))), 40, Color(0.98, 0.88, 0.55)))
	settlement_box.add_child(_make_label("本日营业额：%s" % GameState.format_money(int(report.get("revenue", 0))), 28, Color(0.98, 0.85, 0.35)))
	settlement_box.add_child(_make_label("其中展厅成交：%s" % GameState.format_money(int(report.get("item_income", 0))), 22, Color(0.90, 0.80, 0.95)))
	settlement_box.add_child(_make_label("员工工资支出：-%s" % GameState.format_money(int(report.get("wages", 0))), 22, Color(0.95, 0.75, 0.75)))
	settlement_box.add_child(_make_label("到访客人：%d 位" % int(report.get("visitors", 0)), 26, Color(0.90, 0.92, 1.0)))
	settlement_box.add_child(_make_label("当前口碑：%.1f" % float(report.get("reputation", 0.0)), 26, Color(0.90, 0.82, 1.0)))
	settlement_box.add_child(_make_label("仓库物资：%d 种，估值 %s" % [GameState.inventory.size(), GameState.format_money(GameState.inventory_value())], 22, Color(0.85, 0.92, 1.0)))
	settlement_box.add_child(_make_label("自动存档已完成（探索系统开放后会另存一个探索前的存档点）", 20, Color(0.75, 0.78, 0.85)))

	if not _settlement_can_choose:
		# 今天已经做过选择（休息过 / 探索回来了）：只给一个「开始第二天」
		settlement_box.add_child(_make_label("今天已经安排过了。", 22, Color(0.85, 0.88, 0.95)))
		var actions_done := HBoxContainer.new()
		actions_done.add_theme_constant_override("separation", 16)
		settlement_box.add_child(actions_done)
		var next_day := _make_button("开始第二天")
		next_day.custom_minimum_size = Vector2(300, 64)
		next_day.pressed.connect(_start_next_day)
		actions_done.add_child(next_day)
		return

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	settlement_box.add_child(actions)

	var rest := _make_button("休息一晚（自动结算夜间收益）")
	rest.custom_minimum_size = Vector2(360, 64)
	rest.pressed.connect(_rest_for_night)
	actions.add_child(rest)

	var explore := _make_button("外出探索")
	explore.custom_minimum_size = Vector2(260, 64)
	explore.disabled = false
	explore.pressed.connect(_open_exploration)
	actions.add_child(explore)

	if GameClock.night_available():
		var night := _make_button("夜晚继续管理")
		night.custom_minimum_size = Vector2(260, 64)
		night.pressed.connect(_manage_night)
		actions.add_child(night)

	var night_preview: int = world.night_income_total() if world else 0
	if GameClock.night_available() and night_preview > 0:
		settlement_box.add_child(_make_label("若现在休息或出发探索：酒吧等夜间店铺自动结算约 %s" % GameState.format_money(night_preview), 22, Color(0.95, 0.85, 0.6)))
	elif not GameClock.night_available():
		settlement_box.add_child(_make_label("夜晚已经营业结束，直接开始第二天。", 22, Color(0.85, 0.88, 0.95)))


func _open_exploration() -> void:
	if exploration_panel == null:
		GameState.notice.emit("探索界面不可用")
		return
	if not _prepare_exclusive_ui("exploration", true):
		return
	_apply_auto_night_income()
	settlement.visible = false
	exploration_panel.open()


func _apply_auto_night_income() -> int:
	# 选择休息 / 探索时，夜间营业的店铺（酒吧等）自动结算一次
	if world == null or not GameClock.night_available():
		return 0
	var total: int = world.apply_night_income()
	if total > 0:
		GameState.notice.emit("夜间自动营业收益 +%s" % GameState.format_money(total))
	return total


func _rest_for_night() -> void:
	# 先结算夜间营业收益，再把场地上的顾客位置统一重置：
	# 有房间的回房睡觉，当日往返的直接离开（回来时已经是第二天早上）
	var night_income := _apply_auto_night_income()
	if world:
		var reset: Dictionary = world.rest_night()
		if int(reset.get("slept", 0)) + int(reset.get("left", 0)) > 0:
			show_notice("住客回房休息 %d 位 ｜ 当日往返 %d 位已在夜里离开%s" % [
				int(reset.get("slept", 0)), int(reset.get("left", 0)),
				"" if night_income <= 0 else " ｜ 夜间收益 +%s" % GameState.format_money(night_income)])
	_start_next_day()


func _manage_night() -> void:
	settlement.visible = false
	# 天数先翻页：0 点到 6 点的收益算进新的一天，合并到下一次 24 点结算
	GameState.finish_day()
	GameState.start_next_day()
	_cycle_settled = false
	GameClock.resume_night()
	GameClock.paused = false
	pause_button.text = "暂停时间"
	show_notice("夜晚继续经营：只有酒吧这类夜间店铺接客；0 点到 6 点的收益会并到下一次 24 点结算")


func _on_morning_started() -> void:
	# 夜里走到早上 6 点：不再弹结算，直接开始新一天的营业
	PlayerStats.daily_restore()
	show_notice("早上 6 点，度假村开门营业")


func on_exploration_closed() -> void:
	# 从探索界面返回时，如果还停在当天结算，就把结算面板重新显示出来。
	# 这时候今天已经安排过了，只给「开始第二天」，不再重复摆出三个选择。
	if GameClock.phase == GameClock.Phase.SETTLEMENT and not GameState.last_report().is_empty():
		_settlement_can_choose = false
		_show_settlement(GameState.last_report())


func begin_next_day() -> void:
	_start_next_day()


func _start_next_day() -> void:
	settlement.visible = false
	PlayerStats.daily_restore()
	GameState.finish_day()
	_cycle_settled = false
	GameState.start_next_day()
	GameClock.start_new_day()
	GameClock.paused = false
	pause_button.text = "暂停时间"
	_refresh_all()
	show_notice("%s开始了" % SeasonCalendar.format_date(GameState.day))
