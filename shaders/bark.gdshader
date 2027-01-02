shader_type spatial;
// Vertex colors as in leaves.gdshader.

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;

#include "res://shaders/tree_sway.gdshaderinc"
#include "res://shaders/detail.gdshaderinc"

void vertex() {
	VERTEX = sway(VERTEX, COLOR.g, MODEL_MATRIX[3].xyz);
	version = version_at(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (is_unseen(version)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (is_other_version(FRAGCOORD.xy)) {
		discard;
	}
	ALBEDO = texture(color_map, UV).rgb * vec3(0.95, 0.88, 0.78) * COLOR.r;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = 1.3;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
