extends Node
## Validates the tutorial-faithful water asset set and demo wiring.

const BED := "res://art/generated/water_tutorial/river_bed_map.png"
const ATLAS := "res://art/generated/water_tutorial/river_bed_atlas.png"
const DEPTH := "res://art/generated/water_tutorial/river_depth_map.png"
const HIGHLIGHT := \
	"res://art/generated/water_tutorial/river_highlight_map.png"
const NOISE := "res://art/generated/water_tutorial/flow_noise.png"
const AUDIT := \
	"res://art/generated/water_tutorial/water_asset_audit.json"
const SHADER := \
	"res://shaders/water_tutorial/tutorial_water.gdshader"
const DEMO := "res://tools/water_tutorial_demo.tscn"


func _ready() -> void:
	var failed := 0
	var images := {}
	for path in [BED, ATLAS, DEPTH, HIGHLIGHT, NOISE]:
		var texture := load(path) as Texture2D
		images[path] = texture.get_image() if texture != null else null
		failed += _check(
			path.get_file(),
			texture != null and images[path] != null,
			"loaded")
	var bed := images[BED] as Image
	var atlas := images[ATLAS] as Image
	var depth := images[DEPTH] as Image
	var highlight := images[HIGHLIGHT] as Image
	var noise := images[NOISE] as Image
	failed += _check(
		"完整地图尺寸",
		bed != null and bed.get_size() == Vector2i(1280, 704),
		str(bed.get_size()) if bed != null else "null")
	failed += _check(
		"16 格图集尺寸",
		atlas != null and atlas.get_size() == Vector2i(128, 128),
		str(atlas.get_size()) if atlas != null else "null")
	failed += _check(
		"水深 / 高光与河床对齐",
		depth != null and highlight != null
			and depth.get_size() == bed.get_size()
			and highlight.get_size() == bed.get_size(),
		"%s / %s" % [
			str(depth.get_size()) if depth != null else "null",
			str(highlight.get_size()) if highlight != null else "null",
		])
	failed += _check(
		"无缝噪声尺寸",
		noise != null and noise.get_size() == Vector2i(128, 128),
		str(noise.get_size()) if noise != null else "null")
	failed += _check(
		"教程 Shader 存在",
		ResourceLoader.exists(SHADER),
		SHADER)
	var audit: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(AUDIT))
	failed += _check(
		"图块连接与北侧水位线审计",
		audit is Dictionary
			and int(audit.get("connected_edges", 0)) == 16
			and int(audit.get("seam_issues", 1)) == 0
			and int(audit.get("north_waterline_segments", 0)) > 0
			and int(audit.get("south_waterline_pixels", 1)) == 0
			and int(audit.get("west_waterline_pixels", 1)) == 0
			and int(audit.get("east_waterline_pixels", 1)) == 0
			and int(audit.get("southwest_waterline_pixels", 1)) == 0
			and int(audit.get("southeast_waterline_pixels", 1)) == 0,
		JSON.stringify(audit))
	var unique_tiles: Dictionary = {}
	if atlas != null:
		for tile_y in range(4):
			for tile_x in range(4):
				var tile := atlas.get_region(Rect2i(
					tile_x * 32,
					tile_y * 32,
					32,
					32))
				unique_tiles[str(tile.get_data())] = true
	failed += _check(
		"双网格 16 组合素材齐全",
		unique_tiles.size() == 16,
		"unique=%d" % unique_tiles.size())
	var demo := (load(DEMO) as PackedScene).instantiate()
	add_child(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	demo._set_water_level(0.42)
	var material := demo.water_material as ShaderMaterial
	var low_level := float(material.get_shader_parameter(
		"water_level"))
	demo._set_water_level(0.84)
	var high_level := float(material.get_shader_parameter(
		"water_level"))
	failed += _check(
		"教程阈值实时切换",
		is_equal_approx(low_level, 0.42)
			and is_equal_approx(high_level, 0.84),
		"low=%.2f high=%.2f" % [low_level, high_level])
	print("[water-tutorial-check] result: %s (failed %d)" % [
		"PASS" if failed == 0 else "FAIL",
		failed,
	])
	get_tree().quit(0 if failed == 0 else 1)


func _check(label: String, ok: bool, detail: String) -> int:
	print("[water-tutorial-check] %s：%s（%s）" % [
		label,
		"PASS" if ok else "FAIL",
		detail,
	])
	return 0 if ok else 1
