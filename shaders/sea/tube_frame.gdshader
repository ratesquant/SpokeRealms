shader_type spatial;
// Ribs and bars of the tube. Vertex color alpha 0: a lamp, which is brighter in deep water.

#include "res://shaders/sea/sea.gdshaderinc"

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float lamp = 1.0 - COLOR.a;
	float dark = smoothstep(0.0, 26.0, -at.y);
	ALBEDO = COLOR.rgb * mix(vec3(1.0), sea_tint(at.y, 40.0), 0.6);
	EMISSION = COLOR.rgb * lamp * mix(0.35, 1.7, dark);
	ROUGHNESS = 0.45;
	SPECULAR = 0.5;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, mix(0.85, mix(0.85, 0.42, dark), lamp));
}
