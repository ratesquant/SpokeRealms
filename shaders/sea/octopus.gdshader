shader_type spatial;
// Octopuses in their dens. They stay where they are: the arms curl slowly, one after the other, and the
// body breathes. All of it is calculated here, so they cost no processor time.

#include "res://shaders/sea/sea.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float brightness = 1.0;
uniform float reach = 1.0;       // m from the middle to the tips of the arms
uniform float body_from = 0.5;   // m, height where the body begins

varying vec3 at;
varying vec3 up;

void vertex() {
	float own = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53);
	float out_by = length(VERTEX.xz);
	float angle = atan(VERTEX.x, VERTEX.z);
	// Further out the arms move more, and a little later than near the body.
	float arm = smoothstep(0.3, 1.0, out_by / reach) * (1.0 - smoothstep(0.9 * body_from, 1.3 * body_from, VERTEX.y));
	float turn = TAU * (TIME * 420.0 / HOUR + own) - 2.2 * out_by / reach;
	float slow = TAU * (TIME * 260.0 / HOUR + own * 3.0);
	VERTEX.y += arm * reach * 0.07 * (1.0 + sin(turn + 3.0 * angle));
	float aside = arm * reach * (0.10 * sin(turn + 2.0 * angle) + 0.05 * sin(slow + 5.0 * angle));
	VERTEX.xz += aside * vec2(cos(angle), -sin(angle));
	// Breathing.
	float body = smoothstep(0.8 * body_from, 1.5 * body_from, VERTEX.y) * (1.0 - smoothstep(0.5, 0.8, out_by / reach));
	float breath = 0.5 + 0.5 * sin(TAU * (TIME * 900.0 / HOUR + own));
	VERTEX.xz *= 1.0 + 0.06 * body * breath;
	VERTEX.y += 0.03 * reach * body * breath;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ALBEDO = texture(color_map, UV).rgb * brightness * sea_tint(at.y, length(VERTEX)) * (1.0 + 2.0 * caustic_light(at, up.y * 0.7 + 0.3));
	ROUGHNESS = 0.45;
	SPECULAR = 0.5;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
