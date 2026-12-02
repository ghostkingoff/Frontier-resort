extends Node2D
## Clean-shore water style v2 demo.
## Blue water meets green terrain directly; only north-facing contour lines remain.

const OUT_DIR := "res://.tmp/water_clean_v2_demo"
const TERRAIN_PATH := \
	"res://art/generated/water_clean_v2/stone_riverbed_map.png"
const ATLAS_PATH := \
	"res://art/generated/water_clean_v2/water_preview_atlas.png"
const DEPTH_PATH := \
	"res://art/generated/water_clean_v2/water_depth_map.png"
const WATERLINE_PATH := \
	"res://art/generated/water_clean_v2/waterline_map.png"
const NOISE_PATH := \
	"res://art/generated/water_clean_v2/flow_noise.png"
const SHADER_PATH := \
	"res://shaders/water_clean_v2/clean_water.gdshader"
const FONT_PATH := "res://art/fonts/ark-pixel-12px-zh_hans.ttf"

var map_sprite: Sprite2D
var water_material: ShaderMaterial
var water_level_slider: HSlider
var water_level_label: Label
var debug_mode := 0
var water_level := 0.62
var hold_seconds := 0.0
var elapsed := 0.0
var started_at := 0
var ready_written := false
var font: FontFile


func _ready() -> void:
	SaveManager.read_only = true
	GameClock.paused = true
	font = load(FONT_PATH) as FontFile
	_parse_args()
	_build_background()
	_build_water_map()
	_build_interface()
	_apply_debug_mode(debug_mode)
	_set_water_level(water_level)
	started_at = Time.get_ticks_msec()
	print("[water-clean-v2-demo] no bank contact; waterline only N/NW/NE")


func _process(delta: float) -> void:
	elapsed += delta
	if water_material != null:
		water_material.set_shader_parameter(
			"time_seconds",
			elapsed)
	if hold_seconds > 0.0 and not ready_written and elapsed >= 0.5:
		_write_hold_ready()
	if hold_seconds > 0.0 and elapsed >= hold_seconds:
		get_tree().quit(0)


func _build_background() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -10
	add_child(layer)
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = Color("#111a18")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(background)


func _build_water_map() -> void:
	var frame := ColorRect.new()
	frame.position = Vector2(42.0, 146.0)
	frame.size = Vector2(978.0, 550.0)
	frame.color = Color(0.025, 0.045, 0.045, 0.92)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	map_sprite = Sprite2D.new()
	map_sprite.name = "CleanWaterMapV2"
	map_sprite.texture = load(TERRAIN_PATH)
	map_sprite.centered = false
	map_sprite.position = Vector2(50.0, 154.0)
	map_sprite.scale = Vector2(0.75, 0.75)
	map_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	water_material = ShaderMaterial.new()
	water_material.shader = load(SHADER_PATH)
	water_material.set_shader_parameter(
		"depth_texture",
		load(DEPTH_PATH))
	water_material.set_shader_parameter(
		"waterline_texture",
		load(WATERLINE_PATH))
	water_material.set_shader_parameter(
		"noise_texture",
		load(NOISE_PATH))
	map_sprite.material = water_material
	add_child(map_sprite)


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var title := _label(
		"清水边缘方案 V2",
		28,
		Color(0.92, 0.86, 0.65))
	title.position = Vector2(48.0, 28.0)
	layer.add_child(title)
	var subtitle := _label(
		"正俯视 · 石质河床 · 无棕色岸带 · 仅北 / 西北 / 东北水位线",
		18,
		Color(0.64, 0.76, 0.73))
	subtitle.position = Vector2(50.0, 66.0)
	layer.add_child(subtitle)

	var side_panel := PanelContainer.new()
	side_panel.position = Vector2(1050.0, 150.0)
	side_panel.size = Vector2(430.0, 545.0)
	side_panel.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.045, 0.07, 0.07, 0.96)))
	layer.add_child(side_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	side_panel.add_child(box)
	box.add_child(_label(
		"16 MASK ATLAS",
		19,
		Color(0.78, 0.87, 0.70)))
	var atlas_preview := TextureRect.new()
	atlas_preview.texture = load(ATLAS_PATH)
	atlas_preview.custom_minimum_size = Vector2(288.0, 288.0)
	atlas_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	atlas_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	atlas_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(atlas_preview)
	box.add_child(_label(
		"DEPTH MAP",
		19,
		Color(0.78, 0.87, 0.70)))
	var depth_preview := TextureRect.new()
	depth_preview.texture = load(DEPTH_PATH)
	depth_preview.custom_minimum_size = Vector2(288.0, 166.0)
	depth_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	depth_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	depth_preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	box.add_child(depth_preview)

	var control_panel := PanelContainer.new()
	control_panel.position = Vector2(50.0, 710.0)
	control_panel.size = Vector2(970.0, 116.0)
	control_panel.add_theme_stylebox_override(
		"panel",
		_panel_style(Color(0.04, 0.06, 0.06, 0.96)))
	layer.add_child(control_panel)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	control_panel.add_child(controls)
	water_level_label = _label(
		"",
		20,
		Color(0.78, 0.90, 0.88))
	controls.add_child(water_level_label)
	water_level_slider = HSlider.new()
	water_level_slider.min_value = 0.18
	water_level_slider.max_value = 0.95
	water_level_slider.step = 0.01
	water_level_slider.custom_minimum_size = Vector2(920.0, 26.0)
	water_level_slider.value_changed.connect(_set_water_level)
	controls.add_child(water_level_slider)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	controls.add_child(row)
	for entry in [
		["最终效果", 0],
		["草地", 1],
		["水深图", 2],
		["北侧水位线", 3],
		["水覆盖", 4],
	]:
		var button := _button(str(entry[0]))
		button.pressed.connect(_apply_debug_mode.bind(int(entry[1])))
		row.add_child(button)


func _apply_debug_mode(mode: int) -> void:
	debug_mode = clampi(mode, 0, 4)
	if water_material != null:
		water_material.set_shader_parameter(
			"debug_mode",
			debug_mode)


func _set_water_level(value: float) -> void:
	water_level = clampf(value, 0.18, 0.95)
	if water_material != null:
		water_material.set_shader_parameter(
			"water_level",
			water_level)
	if water_level_label != null:
		water_level_label.text = "当前水位：%d%%" % \
			roundi(water_level * 100.0)
	if water_level_slider != null \
			and not is_equal_approx(water_level_slider.value, water_level):
		water_level_slider.set_value_no_signal(water_level)


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--hold-seconds="):
			hold_seconds = maxf(
				float(arg.trim_prefix("--hold-seconds=")),
				0.0)
		elif arg.begins_with("--water-level="):
			water_level = clampf(
				float(arg.trim_prefix("--water-level=")),
				0.18,
				0.95)
		elif arg.begins_with("--view="):
			debug_mode = clampi(
				int(arg.trim_prefix("--view=")),
				0,
				4)


func _write_hold_ready() -> void:
	ready_written = true
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var path := "%s/os_hold_ready.json" % OUT_DIR
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({
		"pid": OS.get_process_id(),
		"water_level": water_level,
		"debug_mode": debug_mode,
		"waterline": WATERLINE_PATH,
		"started_after_ms": Time.get_ticks_msec() - started_at,
	}, "\t"))
	file.close()
	print("[water-clean-v2-demo] OS_HOLD_READY %s" % path)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override(
		"font_outline_color",
		Color(0.02, 0.035, 0.035, 0.95))
	label.add_theme_constant_override("outline_size", 3)
	if font != null:
		label.add_theme_font_override("font", font)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(150.0, 44.0)
	button.add_theme_font_size_override("font_size", 18)
	if font != null:
		button.add_theme_font_override("font", font)
	return button


func _panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.24, 0.38, 0.36, 0.88)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10.0)
	return style
