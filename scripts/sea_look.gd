class_name SeaLook
extends RefCounted
## Materials of an undersea track. The shaders are in shaders/sea/. All of them are preloaded, because
## sections of the track are built by another processor core (see SectionLoader).

const FOLDER := "res://textures/sea/"
const GROUND := preload("res://shaders/sea/sea_ground.gdshader")
const ROAD := preload("res://shaders/sea/sea_road.gdshader")
const WATER := preload("res://shaders/sea/water.gdshader")
const OBJECT := preload("res://shaders/sea/sea_object.gdshader")
const PLANT := preload("res://shaders/sea/sea_plant.gdshader")
const CORAL := preload("res://shaders/sea/sea_coral.gdshader")
const SEAGRASS := preload("res://shaders/sea/seagrass.gdshader")
const SWIM := preload("res://shaders/sea/swim.gdshader")
const GLASS := preload("res://shaders/sea/glass.gdshader")
const FRAME := preload("res://shaders/sea/tube_frame.gdshader")
const SHAFTS := preload("res://shaders/sea/shafts.gdshader")
const BUBBLES := preload("res://shaders/sea/bubbles.gdshader")
const FLAME := preload("res://shaders/sea/flame.gdshader")
const CRAB := preload("res://shaders/sea/crab.gdshader")
const CRAB_SIGN := preload("res://shaders/sea/crab_sign.gdshader")
const OCTOPUS := preload("res://shaders/sea/octopus.gdshader")
const FLAMINGO := preload("res://shaders/sea/flamingo.gdshader")
const PEARL := preload("res://shaders/sea/pearl.gdshader")
const WALL := preload("res://shaders/sea/sea_wall.gdshader")
const BOAT := preload("res://shaders/sea/boat.gdshader")
const WAKE := preload("res://shaders/sea/wake.gdshader")
const VOLCANO := preload("res://shaders/sea/volcano.gdshader")

const CAUSTICS := preload("res://textures/sea/caustics.png")

static var _made: Dictionary[String, ShaderMaterial] = {}
static var _calm: Dictionary[ShaderMaterial, ShaderMaterial] = {}


## A new material with the pictures of the sand.
static func sandy(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	set_sand(material)
	return material


static func set_sand(material: ShaderMaterial) -> void:
	material.set_shader_parameter("caustics_map", CAUSTICS)
	material.set_shader_parameter("sand_map", preload("res://textures/sea/sand_color.jpg"))
	material.set_shader_parameter("sand_far_map", preload("res://textures/sea/sand_color.jpg"))
	material.set_shader_parameter("sand_normal_map", preload("res://textures/sea/sand_normal.jpg"))
	material.set_shader_parameter("sea_variation_map", Clouds.NOISE)


static func water() -> ShaderMaterial:
	var material := sandy(WATER)
	material.set_shader_parameter("waves_map", preload("res://textures/sea/waves.png"))
	return material


## One that is shared by everything of a kind. settings: more shader parameters.
static func shared(name: String, shader: Shader, settings: Dictionary = {}) -> ShaderMaterial:
	if name not in _made:
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("caustics_map", CAUSTICS)
		for key: String in settings:
			material.set_shader_parameter(key, settings[key])
		_made[name] = material
	return _made[name]


## The same look without the slower shader for plants that are changing to another version.
static func calm(changing: ShaderMaterial) -> ShaderMaterial:
	if changing not in _calm:
		var material: ShaderMaterial = changing.duplicate()
		material.shader = OBJECT
		_calm[changing] = material
	return _calm[changing]


## Of a model in models/sea.
static func model(name: String, shader: Shader, settings: Dictionary = {}) -> ShaderMaterial:
	if name in _made:
		return _made[name]
	var maps := {}
	if not settings.get("is_far", false):
		maps["color_map"] = load(FOLDER + name + "_color.jpg")
	if shader in [OBJECT, PLANT, CORAL, OCTOPUS] and not settings.get("is_far", false):
		maps["normal_map"] = load(FOLDER + name + "_normal.jpg")
	return shared(name, shader, maps.merged(settings))
