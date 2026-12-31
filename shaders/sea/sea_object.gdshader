shader_type spatial;
render_mode cull_disabled;
// Corals, rocks, palms and the frame of the tube. The color of the instance colors the picture.

#include "res://shaders/sea/sea.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float painted : hint_range(0.0, 1.0) = 0.0;  // 1 = all color comes from the instance
uniform float brightness = 1.0;
uniform bool is_far = false;     // no pictures; the color is in UV and UV2, see convert_sea_models.gd
uniform float sway = 0.0;        // m per m of height

varying vec3 at;
varying vec3 up;
varying vec3 tint;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float own = foot.x * 0.35 + foot.z * 0.27;
	float bend = sway * max(at.y - foot.y, 0.0);
	at.x += bend * sin(TIME * TAU * 800.0 / HOUR + own);
	at.z += bend * 0.6 * sin(TAU * TIME * 590.0 / HOUR + own * 1.7);
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	tint = COLOR.rgb;
}

void fragment() {
	vec3 color;
	if (is_far) {
		color = pow(vec3(UV, UV2.x), vec3(2.2));
	} else {
		color = texture(color_map, UV).rgb;
		NORMAL_MAP = texture(normal_map, UV).rgb;
	}
	float light = dot(color, vec3(0.3, 0.5, 0.2));
	color = mix(color, tint * mix(0.18, 1.25, smoothstep(0.02, 0.55, light)), painted) * brightness;
	ALBEDO = color * sea_tint(at.y, length(VERTEX)) * (1.0 + 2.6 * caustic_light(at, up.y * 0.7 + 0.3));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
