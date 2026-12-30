class_name RoadSurface
extends RefCounted
## Road material: a seamless asphalt texture plus lines, wear and edges (road.gdshader).

const SHADER := preload("res://shaders/road.gdshader")
## The same look, see Junction.
const JUNCTION := preload("res://shaders/junction.gdshader")
const JUNCTION_MIX := preload("res://shaders/junction_mix.gdshader")
const FOLDER := "res://textures/road"

## The choices for TrackData.road_texture. tile_size is the metres covered by one copy;
## brightness evens out the textures, which were photographed in different light. average is how
## bright the road then is (linear, printed by tools/make_road_marks.gd).
const TEXTURES: Dictionary[String, Dictionary] = {
	"asphalt_020l": {"tile_size": 4.6, "brightness": 0.75, "average": 0.116},      # clean gray, dark patches
	"asphalt_031": {"tile_size": 2.5, "brightness": 0.62, "average": 0.123},       # older, visible stones
	"asphalt_pit_lane": {"tile_size": 2.0, "brightness": 1.35, "average": 0.065},  # new and dark
}


static func create(texture: String, lap_length: float, dash_spacing: float,
		half_width: float, autumn: float, shader := SHADER) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	var parameters: Dictionary[String, Variant] = {
		"lap_length": lap_length,
		"dash_spacing": dash_spacing,
		"half_width": half_width,
	}
	for key: String in ["tile_size", "brightness"]:
		parameters[key] = TEXTURES[texture][key]
	for map: String in ["color", "normal", "roughness"]:  # only this track's maps are loaded
		parameters[map + "_map"] = load("%s/%s/%s.jpg" % [FOLDER, texture, map])
	for key in parameters:
		material.set_shader_parameter(key, parameters[key])
	set_grass(material, autumn)
	return material


## For every shader that includes grass.gdshaderinc.
static func set_grass(material: ShaderMaterial, autumn: float) -> void:
	material.set_shader_parameter("autumn_grass", autumn)
	material.set_shader_parameter("grass_map", preload("res://textures/grass/color.jpg"))
	material.set_shader_parameter("variation_map", Clouds.NOISE)
