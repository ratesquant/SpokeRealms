shader_type spatial;
// The sign that a crab waves, see SeaProps.crab_sign.

#include "res://shaders/sea/sea.gdshaderinc"
#include "res://shaders/sea/crab_wave.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

varying vec3 at;

void vertex() {
	VERTEX.xy = waved(VERTEX.xy, 1.0);
	VERTEX.y += hop();
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	ALBEDO = texture(color_map, UV).rgb * sea_tint(at.y, length(VERTEX));
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
