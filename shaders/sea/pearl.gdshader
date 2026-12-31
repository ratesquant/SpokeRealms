shader_type spatial;
// The large pearl: a little pink and green, depending on the angle, with a soft light of its own.

#include "res://shaders/sea/sea.gdshaderinc"

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 luster = mix(vec3(1.0, 0.95, 0.88), mix(vec3(1.0, 0.70, 0.82), vec3(0.62, 0.95, 0.90), smoothstep(0.55, 0.95, edge)), smoothstep(0.15, 0.7, edge));
	ALBEDO = 0.7 * luster;
	EMISSION = luster * (0.26 + 0.08 * sin(TAU * 700.0 * TIME / HOUR));
	ROUGHNESS = 0.12;
	SPECULAR = 0.8;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
