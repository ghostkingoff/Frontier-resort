class_name GrassFieldProfile
extends Resource
## Data-only description for a continuous grass field.
##
## World cells only decide where the field is allowed. Rendering parameters,
## density and palettes live here so lawn, dense grass and other ground types can
## reuse the same GrassField implementation later.

@export var profile_id := "wild_grass"
@export var allowed_kinds: Array[String] = ["grass"]

@export_range(4, 64, 1) var chunk_cells := 16
@export_range(0, 12, 1) var blades_per_cell_min := 2
@export_range(0, 12, 1) var blades_per_cell_max := 7
@export_range(0.25, 8.0, 0.25) var density_scale := 4.0
@export_range(1.0, 64.0, 0.5) var blade_height_min_px := 10.0
@export_range(1.0, 96.0, 0.5) var blade_height_max_px := 24.0
@export_range(1.0, 64.0, 0.5) var blade_width_px := 14.0
@export_range(0.0, 24.0, 0.5) var wind_amplitude_px := 3.2
@export_range(0.01, 8.0, 0.01) var wind_speed := 0.16
@export_range(32.0, 4096.0, 8.0) var wind_wavelength_px := 460.0
@export var wind_direction := Vector2(0.94, 0.34).normalized()
@export_range(1.0, 4.0, 0.05) var lod_near_zoom := 1.45
@export_range(1.0, 4.0, 0.05) var lod_far_zoom := 0.80
@export_range(0.1, 1.0, 0.01) var lod_far_instance_ratio := 0.58
@export_range(1, 16, 1) var render_column_cells := 8
@export_range(0, 8, 1) var full_density_margin_cells := 1
@export_range(0, 16, 1) var offscreen_margin_cells := 4
@export_range(0.0, 1.0, 0.05) var offscreen_density_ratio := 0.5
@export_range(0, 16, 1) var cull_release_margin_cells := 1

@export_group("Spring")
@export var spring_ground_dark := Color("#286b31")
@export var spring_ground_mid := Color("#3f8738")
@export var spring_ground_light := Color("#65a64a")
@export var spring_blade_dark := Color("#2f7b32")
@export var spring_blade_light := Color("#7cbb54")

@export_group("Summer")
@export var summer_ground_dark := Color("#246a2c")
@export var summer_ground_mid := Color("#387f32")
@export var summer_ground_light := Color("#61a340")
@export var summer_blade_dark := Color("#2c7530")
@export var summer_blade_light := Color("#75b54a")

@export_group("Autumn")
@export var autumn_ground_dark := Color("#675621")
@export var autumn_ground_mid := Color("#88722a")
@export var autumn_ground_light := Color("#a58b38")
@export var autumn_blade_dark := Color("#746326")
@export var autumn_blade_light := Color("#b59a45")

@export_group("Winter")
@export var winter_ground_dark := Color("#555844")
@export var winter_ground_mid := Color("#686a4e")
@export var winter_ground_light := Color("#7d7e5c")
@export var winter_blade_dark := Color("#5b5d45")
@export var winter_blade_light := Color("#8b8b66")


func palette_for_season(season_id: String) -> Dictionary:
	match season_id:
		"summer":
			return {
				"ground_dark": summer_ground_dark,
				"ground_mid": summer_ground_mid,
				"ground_light": summer_ground_light,
				"blade_dark": summer_blade_dark,
				"blade_light": summer_blade_light,
			}
		"autumn":
			return {
				"ground_dark": autumn_ground_dark,
				"ground_mid": autumn_ground_mid,
				"ground_light": autumn_ground_light,
				"blade_dark": autumn_blade_dark,
				"blade_light": autumn_blade_light,
			}
		"winter":
			return {
				"ground_dark": winter_ground_dark,
				"ground_mid": winter_ground_mid,
				"ground_light": winter_ground_light,
				"blade_dark": winter_blade_dark,
				"blade_light": winter_blade_light,
			}
		_:
			return {
				"ground_dark": spring_ground_dark,
				"ground_mid": spring_ground_mid,
				"ground_light": spring_ground_light,
				"blade_dark": spring_blade_dark,
				"blade_light": spring_blade_light,
			}
