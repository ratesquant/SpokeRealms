shader_type spatial;
// Vertex colors as in leaves.gdshader.

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;

#include "res://shaders/tree_sway.gdshaderinc"

void vertex() {
	VERTEX = sway(VERTEX, COLOR.g, MODEL_MATRIX[3].xyz);
}

void fragment() {
	ALBEDO = texture(color_map, UV).rgb * vec3(0.95, 0.88, 0.78) * COLOR.r;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
