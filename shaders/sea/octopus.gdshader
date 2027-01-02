shader_type spatial;
// Octopuses on the seabed. They stay where they are, but their arms never rest, and they wave at the rider.
// All of it is calculated here, so they cost no processor time. UV2: how far along an arm, and which arm
// (tools/make_octopus_arms.gd). Those that swim use swim.gdshader.

#include "res://shaders/sea/sea.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float brightness = 1.0;
uniform float reach = 1.0;       // m from the middle to the tips of the arms
uniform float body_from = 0.5;   // m, height where the body begins
const float GREETS = 0.9;        // the arm that waves, as an angle from the front

varying vec3 at;
varying vec3 up;

void vertex() {
	float own = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53);
	float along = UV2.x;
	float arm = TAU * UV2.y;
	// A wave runs along every arm, each at another moment: to the side, and up from the sand.
	float wave = TAU * (TIME * 1000.0 / HOUR + own) - 3.4 * along;
	float slow = TAU * (TIME * 430.0 / HOUR + own * 3.0) - 1.6 * along;
	float bend = reach * along * sqrt(along);
	vec2 outward = normalize(VERTEX.xz + vec2(0.0001));
	float aside = bend * (0.17 * sin(wave + 2.0 * arm) + 0.12 * sin(slow + 3.0 * arm));
	VERTEX.xz += aside * vec2(outward.y, -outward.x) + 0.10 * bend * sin(slow + 2.0 * arm) * outward;
	VERTEX.y += bend * (0.13 + 0.13 * sin(wave + 3.0 * arm + 1.0));
	// When the rider comes it lifts an arm or two to wave.
	float near = 1.0 - smoothstep(9.0, 20.0, distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
	float waves = near * smoothstep(0.55, 0.9, cos(arm - GREETS));
	VERTEX.y += waves * bend * 0.55;
	VERTEX.xz += waves * bend * 0.28 * sin(TAU * TIME * 3000.0 / HOUR) * vec2(outward.y, -outward.x);
	// The body breathes, and rocks a little from side to side.
	float body = smoothstep(0.8 * body_from, 1.5 * body_from, VERTEX.y) * (1.0 - smoothstep(0.0, 0.15, along));
	float breath = 0.5 + 0.5 * sin(TAU * (TIME * 1300.0 / HOUR + own));
	VERTEX.xz *= 1.0 + 0.10 * body * breath;
	VERTEX.y += 0.05 * reach * body * breath;
	VERTEX.x += 0.07 * reach * smoothstep(0.3 * body_from, 2.0 * body_from, VERTEX.y) * (1.0 - smoothstep(0.0, 0.5, along)) * sin(TAU * (TIME * 520.0 / HOUR + own));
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
