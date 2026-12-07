class_name WastelandField
extends Node2D
## Continuous procedural dirt for wasteland cells.
##
## Grid cells only form the eligibility mask. Color variation, clods, grain and
## pebbles are sampled in world space so adjacent wasteland cells have no seams.

const CELL := 32
const FIELD_NOISE_SIZE := Vector2i(256, 160)
const FIELD_SHADER := preload(
	"res://shaders/wasteland_field/wasteland_field.gdshader")

var field_size_cells := Vector2i.ZERO
var field_size_px := Vector2.ZERO
var shader_material: ShaderMaterial
var _noise_texture: ImageTexture
var _eligibility_image: Image
var _eligibility_texture: ImageTexture
var _field_rect: ColorRect
var _season_id := "spring"


func configure(size_cells: Vector2i) -> void:
	field_size_cells = size_cells
	field_size_px = Vector2(size_cells * CELL)
	_build_noise_texture()
	_build_eligibility_mask()
	_create_layer()
	apply_season("spring")


func get_field_material() -> ShaderMaterial:
	return shader_material


func apply_season(season_id: String) -> void:
	_season_id = season_id if season_id in [
		"spring", "summer", "autumn", "winter"] else "spring"
	var palette := _palette_for_season(_season_id)
	if shader_material == null:
		return
	shader_material.set_shader_parameter("soil_dark", palette["dark"])
	shader_material.set_shader_parameter("soil_mid", palette["mid"])
	shader_material.set_shader_parameter("soil_light", palette["light"])
	shader_material.set_shader_parameter("stone_dark", palette["stone_dark"])
	shader_material.set_shader_parameter("stone_light", palette["stone_light"])
	shader_material.set_shader_parameter("dryness", palette["dryness"])


func rebuild_from_world(world: Node) -> void:
	if world == null or _eligibility_image == null:
		return
	for y in range(field_size_cells.y):
		for x in range(field_size_cells.x):
			_eligibility_image.set_pixel(
				x,
				y,
				Color.WHITE if _is_world_cell_eligible(
					world, Vector2i(x, y)) else Color.BLACK)
	_eligibility_texture.update(_eligibility_image)


func update_cell_from_world(world: Node, cell: Vector2i) -> void:
	if world == null or _eligibility_image == null:
		return
	if cell.x < 0 or cell.y < 0 \
			or cell.x >= field_size_cells.x \
			or cell.y >= field_size_cells.y:
		return
	_eligibility_image.set_pixel(
		cell.x,
		cell.y,
		Color.WHITE if _is_world_cell_eligible(world, cell) else Color.BLACK)
	_eligibility_texture.update(_eligibility_image)


func is_cell_eligible(cell: Vector2i) -> bool:
	if _eligibility_image == null:
		return false
	if cell.x < 0 or cell.y < 0 \
			or cell.x >= field_size_cells.x \
			or cell.y >= field_size_cells.y:
		return false
	return _eligibility_image.get_pixel(cell.x, cell.y).r >= 0.5


func _is_world_cell_eligible(world: Node, cell: Vector2i) -> bool:
	if world.has_method("is_water_cell") \
			and bool(world.call("is_water_cell", cell)):
		return false
	return world.has_method("ground_type") \
		and str(world.call("ground_type", cell)) == World.GROUND_WASTELAND


func _build_noise_texture() -> void:
	var image := Image.create(
		FIELD_NOISE_SIZE.x,
		FIELD_NOISE_SIZE.y,
		false,
		Image.FORMAT_RGBA8)
	var macro := _make_noise(14291, 0.020, 4, 0.56)
	var clods := _make_noise(90521, 0.31, 3, 0.62)
	var detail := _make_noise(37139, 0.96, 2, 0.58)
	var pebbles := _make_noise(68113, 0.86, 2, 0.52)
	for y in range(FIELD_NOISE_SIZE.y):
		var sample_y := float(y) / World.TEXTURE_Y_COMPRESSION
		for x in range(FIELD_NOISE_SIZE.x):
			image.set_pixel(
				x,
				y,
				Color(
					_noise_unit(macro.get_noise_2d(x, sample_y)),
					_noise_unit(clods.get_noise_2d(x, sample_y)),
					_noise_unit(detail.get_noise_2d(x, sample_y)),
					_noise_unit(pebbles.get_noise_2d(x, sample_y))))
	_noise_texture = ImageTexture.create_from_image(image)


func _make_noise(
		seed_value: int,
		frequency: float,
		octaves: int,
		gain: float) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_gain = gain
	return noise


func _noise_unit(value: float) -> float:
	return clampf(value * 0.5 + 0.5, 0.0, 1.0)


func _build_eligibility_mask() -> void:
	_eligibility_image = Image.create(
		field_size_cells.x,
		field_size_cells.y,
		false,
		Image.FORMAT_RGBA8)
	_eligibility_image.fill(Color.BLACK)
	_eligibility_texture = ImageTexture.create_from_image(
		_eligibility_image)


func _create_layer() -> void:
	shader_material = ShaderMaterial.new()
	shader_material.shader = FIELD_SHADER
	shader_material.set_shader_parameter(
		"field_noise_texture", _noise_texture)
	shader_material.set_shader_parameter(
		"eligibility_mask", _eligibility_texture)
	shader_material.set_shader_parameter("field_size_px", field_size_px)
	shader_material.set_shader_parameter(
		"texture_y_compression",
		World.TEXTURE_Y_COMPRESSION)
	_field_rect = ColorRect.new()
	_field_rect.name = "ContinuousWasteland"
	_field_rect.position = Vector2.ZERO
	_field_rect.size = field_size_px
	_field_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_field_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_field_rect.material = shader_material
	_field_rect.z_index = 1
	add_child(_field_rect)


func _palette_for_season(season_id: String) -> Dictionary:
	match season_id:
		"summer":
			return {
				"dark": Color("#432d20"),
				"mid": Color("#6f4b33"),
				"light": Color("#8f6748"),
				"stone_dark": Color("#484039"),
				"stone_light": Color("#8e7b68"),
				"dryness": 0.32,
			}
		"autumn":
			return {
				"dark": Color("#513620"),
				"mid": Color("#825b38"),
				"light": Color("#a77f52"),
				"stone_dark": Color("#55483a"),
				"stone_light": Color("#9b8569"),
				"dryness": 0.70,
			}
		"winter":
			return {
				"dark": Color("#44352d"),
				"mid": Color("#6a574c"),
				"light": Color("#887264"),
				"stone_dark": Color("#4b4945"),
				"stone_light": Color("#8c8378"),
				"dryness": 0.16,
			}
		_:
			return {
				"dark": Color("#3e2b20"),
				"mid": Color("#694a34"),
				"light": Color("#896447"),
				"stone_dark": Color("#4b423a"),
				"stone_light": Color("#8b7966"),
				"dryness": 0.10,
			}
