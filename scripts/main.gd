extends Node2D
## 游戏主场景入口。

const ENTRY_FADE_SECONDS := 3.0

var _pending := ""      # _enter_tree() 里取一次就存下来，_ready() 里直接用
var _tool_mode := false


func _enter_tree() -> void:
	# 自动化测试模式要在子节点 _ready 之前设好，避免弹出开始菜单把时钟暂停
	var args := OS.get_cmdline_user_args()
	var dev_tool: bool = args.has("--smoke") \
		or args.has("--screenshot") \
		or args.has("--wake") \
		or args.has("--runtime-main-shot")
	var current_scene_path := ""
	var current_scene := get_tree().current_scene
	if current_scene != null:
		current_scene_path = current_scene.scene_file_path
	var force_async_loading := args.has("--force-async-grass")
	_tool_mode = not force_async_loading and (
		dev_tool
		or DisplayServer.get_name() == "headless"
		or current_scene_path.begins_with("res://tools/"))
	# 详细日志：默认关掉「每次花钱 / 每次存盘」这类刷屏输出，需要排查时加 --verbose
	GameState.verbose_log = args.has("--verbose") or dev_tool
	# 开局模式必须在这里应用：World 是子节点，它的 _ready() 会先于本节点的 _ready() 跑，
	# 而摆建筑时要读 GameState.fame（例如完全测试模式要一次给到 1000）。
	# 开发工具（冒烟测试 / 截图）是直接实例化 main.tscn 的，不走标题界面，
	# 所以只要处于开发工具模式就按 new_game_mode 初始化一次。
	_pending = SaveManager.consume_pending()
	if _pending == "new" or (dev_tool and _pending == ""):
		GameState.reset()
		PlayerStats.reset()
		Exploration.reset()
		GameClock.start_new_day()
		# Autoload 会跨主场景保留状态；开新游戏时必须清掉上一局残留的天气事件。
		WorldWeather.apply_dict({})
		GameState.apply_new_game_mode(SaveManager.new_game_mode)


func _ready() -> void:
	if _pending == "load":
		var data := SaveManager.load_game(SaveManager.active_slot)
		if data.is_empty():
			push_warning("[Main] 读取存档失败，按新游戏处理")
		else:
			SaveManager.apply_save(data)
			print("[Main] 已读取存档 %d（第 %d 天）" % [SaveManager.active_slot, GameState.day])
	else:
		print("[Main] 新游戏：存档 %d，第 1 天" % SaveManager.active_slot)
		SaveManager.save_game()
	print("[Main] 边境度假村启动 —— 第 %d 天" % GameState.day)
	var world_node := get_node_or_null("World") as World
	if world_node != null:
		if not world_node.grass_field_ready.is_connected(
				_on_grass_field_ready):
			world_node.grass_field_ready.connect(_on_grass_field_ready)
		if _tool_mode:
			world_node.load_grass_sync()
		else:
			_start_entry_fade()
			world_node.call_deferred("begin_grass_loading_async")
	if OS.get_cmdline_user_args().has("--smoke"):
		print("[Main] 进入自动化冒烟测试模式")
		add_child(load("res://tools/smoke_runner.gd").new())
	elif OS.get_cmdline_user_args().has("--wake"):
		print("[Main] 进入住客作息专项体检模式")
		add_child(load("res://tools/wake_check.gd").new())
	elif OS.get_cmdline_user_args().has("--runtime-main-shot"):
		print("[Main] 进入真实启动流程截图模式")
		add_child(load("res://tools/runtime_main_observer.gd").new())


func _on_grass_field_ready(_load_seconds: float) -> void:
	var lighting := get_node_or_null("SpringWorldLighting")
	if lighting != null and lighting.has_method(
			"register_dynamic_grass_materials"):
		lighting.call("register_dynamic_grass_materials")


func _start_entry_fade() -> void:
	var layer := CanvasLayer.new()
	layer.name = "EntryFade"
	layer.layer = 4096
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var black := ColorRect.new()
	black.name = "Black"
	black.color = Color.BLACK
	black.modulate = Color.WHITE
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tween := create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(black, "modulate:a", 0.0, ENTRY_FADE_SECONDS)
	tween.tween_callback(layer.queue_free)
