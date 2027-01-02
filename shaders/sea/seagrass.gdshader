shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;

#include "res://shaders/sea/sea.gdshaderinc"

uniform sampler2D tuft_map : source_color, filter_linear_mipmap, repeat_disable;
uniform float visible_to = 60.0;  // m, times detail_reach
global uniform float detail_reach;

varying vec3 at;
varying vec3 tint;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float size = 1.0 - smoothstep(0.6, 1.0, distance(foot, CAMERA_POSITION_WORLD) / (visible_to * detail_reach));
	VERTEX *= size;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float height = at.y - foot.y;
	float own = foot.x * 0.25 + foot.z * 0.18;
	vec2 move = vec2(0.32, 0.18) * height * sin(TIME * TAU * 700.0 / HOUR + own - height * 1.2);
	at.xz += move;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
	tint = COLOR.rgb;
}

void fragment() {
	vec4 tuft = texture(tuft_map, UV);
	float light = dot(tuft.rgb, vec3(0.333)) * mix(0.45, 1.25, 1.0 - UV.y);
	ALBEDO = tint * light * 2.6 * sea_tint(at.y, length(VERTEX)) * (1.0 + caustic_light(at, 0.7));
	ALPHA = tuft.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 1.0;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
