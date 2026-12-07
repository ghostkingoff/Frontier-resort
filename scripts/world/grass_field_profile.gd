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
@export_range(0.25, 4.0, 0.05) var lod_full_zoom := 1.45
@export_range(0.25, 4.0, 0.05) var lod_three_quarter_zoom := 1.15
@export_range(0.25, 4.0, 0.05) var lod_half_zoom := 0.85
@export_range(0.25, 4.0, 0.05) var lod_quarter_zoom := 0.70
@export_range(1, 16, 1) var render_column_cells := 8
@export_range(0, 8, 1) var full_density_margin_cells := 1
@export_range(0, 16, 1) var offscreen_margin_cells := 4
@export_range(0.0, 1.0, 0.05) var offscreen_density_ratio := 0.5
@export_range(0, 16, 1) var cull_release_margin_cells := 1

@export_group("Seasonal Geometry")
@export_range(0.1, 2.0, 0.01) var spring_density_multiplier := 1.0
@export_range(0.1, 2.0, 0.01) var summer_density_multiplier := 1.08
@export_range(0.1, 2.0, 0.01) var autumn_density_multiplier := 0.82
@export_range(0.1, 2.0, 0.01) var winter_density_multiplier := 0.48
@export_range(0.1, 2.0, 0.01) var spring_height_scale := 1.0
@export_range(0.1, 2.0, 0.01) var summer_height_scale := 1.02
@export_range(0.1, 2.0, 0.01) var autumn_height_scale := 0.92
@export_range(0.0, 2.0, 0.01) var spring_wind_multiplier := 1.0
@export_range(0.0, 2.0, 0.01) var summer_wind_multiplier := 1.05
@export_range(0.0, 2.0, 0.01) var autumn_wind_multiplier := 1.12
@export_range(0.0, 2.0, 0.01) var winter_wind_multiplier := 0.0
@export_range(1.0, 32.0, 0.5) var winter_short_height_px := 6.0
@export_range(1.0, 32.0, 0.5) var winter_tall_height_px := 11.0

@export_group("Spring")
@export var spring_ground_dark := Color("#286b31")
@export var spring_ground_mid := Color("#3f8738")
@export var spring_ground_light := Color("#65a64a")
@export var spring_blade_dark := Color("#2f7b32")
@export var spring_blade_light := Color("#7cbb54")

@export_group("Summer")
@export var summer_ground_dark := Color("#27682c")
@export var summer_ground_mid := Color("#3b7f34")
@export var summer_ground_light := Color("#60a043")
@export var summer_blade_dark := Color("#265d2b")
@export var summer_blade_light := Color("#659844")

@export_group("Autumn")
@export var autumn_ground_dark := Color("#675621")
@export var autumn_ground_mid := Color("#88722a")
@export var autumn_ground_light := Color("#a58b38")
@export var autumn_blade_dark := Color("#746326")
@export var autumn_blade_light := Color("#b59a45")

@export_group("Winter")
@export var winter_ground_dark := Color("#5e5843")
@export var winter_ground_mid := Color("#777052")
@export var winter_ground_light := Color("#938765")
@export var winter_blade_dark := Color("#6b6044")
@export var winter_blade_light := Color("#b09d6c")


func density_multiplier_for_season(season_id: String) -> float:
	match season_id:
		"summer":
			return summer_density_multiplier
		"autumn":
			return autumn_density_multiplier
		"winter":
			return winter_density_multiplier
		_:
			return spring_density_multiplier


func height_scale_for_season(season_id: String) -> float:
	match season_id:
		"summer":
			return summer_height_scale
		"autumn":
			return autumn_height_scale
		_:
			return spring_height_scale


func wind_multiplier_for_season(season_id: String) -> float:
	match season_id:
		"summer":
			return summer_wind_multiplier
		"autumn":
			return autumn_wind_multiplier
		"winter":
			return winter_wind_multiplier
		_:
			return spring_wind_multiplier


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
