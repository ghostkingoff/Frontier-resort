extends Node
## Validates the clean-shore water style v2 assets and demo.

const ATLAS := \
	"res://art/generated/water_clean_v2/water_preview_atlas.png"
const MASK_ATLAS := \
	"res://art/generated/water_clean_v2/water_mask_atlas.png"
const TERRAIN := \
	"res://art/generated/water_clean_v2/stone_riverbed_map.png"
const DEPTH := \
	"res://art/generated/water_clean_v2/water_depth_map.png"
const WATERLINE := \
	"res://art/generated/water_clean_v2/waterline_map.png"
const NOISE := \
	"res://art/generated/water_clean_v2/flow_noise.png"
const AUDIT := \
	"res://art/generated/water_clean_v2/water_style_audit.json"
const SHADER := \
	"res://shaders/water_clean_v2/clean_water.gdshader"
const DEMO := "res://tools/water_clean_v2_demo.tscn"


func _ready() -> void:
	var failed := 0
	var paths := [
		ATLAS,
		MASK_ATLAS,
		TERRAIN,
		DEPTH,
		WATERLINE,
		NOISE,
	]
	var images := {}
	for path in paths:
		var texture := load(path) as Texture2D
		var image := texture.get_image() if texture != null else null
		images[path] = image
		failed += _check(
			path.get_file(),
			image != null,
			"loaded")
	failed += _check(
		"图集尺寸",
		(images[ATLAS] as Image).get_size() == Vector2i(128, 128)
			and (images[MASK_ATLAS] as Image).get_size()
				== Vector2i(128, 128),
		"%s / %s" % [
			str((images[ATLAS] as Image).get_size()),
			str((images[MASK_ATLAS] as Image).get_size()),
		])
	failed += _check(
		"完整图层尺寸",
		(images[TERRAIN] as Image).get_size() == Vector2i(1280, 704)
			and (images[DEPTH] as Image).get_size()
				== Vector2i(1280, 704)
			and (images[WATERLINE] as Image).get_size()
				== Vector2i(1280, 704),
		"%s / %s / %s" % [
			str((images[TERRAIN] as Image).get_size()),
			str((images[DEPTH] as Image).get_size()),
			str((images[WATERLINE] as Image).get_size()),
		])
	var audit: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(AUDIT))
	failed += _check(
		"连接与水位线方向审计",
		audit is Dictionary
			and int(audit.get("connected_edges", 0)) == 16
			and int(audit.get("seam_issues", 1)) == 0
			and int(audit.get("north_waterline_segments", 0)) > 0
			and int(audit.get("northwest_waterline_segments", 0)) > 0
			and int(audit.get("northeast_waterline_segments", 0)) > 0
			and int(audit.get("non_north_waterline_pixels", 1)) == 0,
		JSON.stringify(audit))
	var unique_tiles: Dictionary = {}
	var atlas_image := images[ATLAS] as Image
	var terrain_image := images[TERRAIN] as Image
	var has_brown_bank := false
	for tile_y in range(4):
		for tile_x in range(4):
			var tile := atlas_image.get_region(Rect2i(
				tile_x * 32,
				tile_y * 32,
				32,
				32))
			unique_tiles[str(tile.get_data())] = true
	for y in range(atlas_image.get_height()):
		for x in range(atlas_image.get_width()):
			var color := atlas_image.get_pixel(x, y)
			if color.r > color.g * 1.15 \
					and color.b < color.g * 0.65:
				has_brown_bank = true
	for y in range(0, terrain_image.get_height(), 3):
		for x in range(0, terrain_image.get_width(), 3):
			var color := terrain_image.get_pixel(x, y)
			if color.r > color.g * 1.10 \
					and color.b < color.g * 0.72:
				has_brown_bank = true
	failed += _check(
		"16 组合齐全且无棕色岸带",
		unique_tiles.size() == 16 and not has_brown_bank,
		"unique=%d brown=%s" % [
			unique_tiles.size(),
			str(has_brown_bank),
		])
	failed += _check(
		"方案 Shader 存在",
		ResourceLoader.exists(SHADER),
		SHADER)
	var demo := (load(DEMO) as PackedScene).instantiate()
	add_child(demo)
	await get_tree().process_frame
	await get_tree().process_frame
	demo._set_water_level(0.44)
	var material := demo.water_material as ShaderMaterial
	var low := float(material.get_shader_parameter("water_level"))
	demo._set_water_level(0.82)
	var high := float(material.get_shader_parameter("water_level"))
	failed += _check(
		"水位实时切换",
		is_equal_approx(low, 0.44)
			and is_equal_approx(high, 0.82),
		"low=%.2f high=%.2f" % [low, high])
	print("[water-clean-v2-check] result: %s (failed %d)" % [
		"PASS" if failed == 0 else "FAIL",
		failed,
	])
	get_tree().quit(0 if failed == 0 else 1)


func _check(label: String, ok: bool, detail: String) -> int:
	print("[water-clean-v2-check] %s：%s（%s）" % [
		label,
		"PASS" if ok else "FAIL",
		detail,
	])
	return 0 if ok else 1
