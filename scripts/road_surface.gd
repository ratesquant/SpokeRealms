class_name RoadSurface
extends RefCounted
## Road material: a seamless asphalt texture plus lines, wear and edges (road.gdshader).

const SHADER := preload("res://shaders/road.gdshader")
const FOLDER := "res://textures/road"

## The choices for TrackData.road_texture. tile_size is the metres covered by one copy;
## brightness evens out the textures, which were photographed in different light.
const TEXTURES: Dictionary[String, Dictionary] = {
	"asphalt_020l": {"tile_size": 4.6, "brightness": 0.75},      # clean gray, dark patches
	"asphalt_031": {"tile_size": 2.5, "brightness": 0.62},       # older, visible stones
	"asphalt_pit_lane": {"tile_size": 2.0, "brightness": 1.35},  # new and dark
}


static func create(texture: String, lap_length: float, dash_spacing: float,
		half_width: float, ground: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = SHADER
	var parameters: Dictionary[String, Variant] = {
		"lap_length": lap_length,
		"dash_spacing": dash_spacing,
		"half_width": half_width,
		"ground_color": ground,
	}
	parameters.merge(TEXTURES[texture])
	for map: String in ["color", "normal", "roughness"]:  # only this track's maps are loaded
		parameters[map + "_map"] = load("%s/%s/%s.jpg" % [FOLDER, texture, map])
	for key in parameters:
		material.set_shader_parameter(key, parameters[key])
	return material
