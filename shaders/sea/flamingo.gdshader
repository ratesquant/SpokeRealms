shader_type spatial;
// Flamingos that stand in shallow water. They look around slowly and turn their heads to the rider who
// comes; those that feed sweep the water with their beaks. All of it is calculated here, so they cost no
// processor time. UV2.x: how far along the neck, from the body to the beak (tools/make_flamingo_poses.gd).

#include "res://shaders/sea/sea.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform bool feeds = false;
uniform float neck_at = 0.25;    // m ahead of the middle, the neck turns around it

varying vec3 at;
varying vec3 up;
varying float own;

void vertex() {
	own = fract(MODEL_MATRIX[3].x * 0.37 + MODEL_MATRIX[3].z * 0.53);
	float slow = TAU * (TIME * 340.0 / HOUR + own);
	float other = TAU * (TIME * 790.0 / HOUR + own * 3.0);
	float turn;
	if (feeds) {
		turn = smoothstep(0.0, 0.9, UV2.x) * (0.20 * sin(other) + 0.10 * sin(slow * 2.0));
		VERTEX.y += 0.03 * UV2.x * UV2.x * sin(TAU * TIME * 1500.0 / HOUR + own * 9.0);
	} else {
		turn = 0.5 * sin(slow) + 0.3 * sin(other);
		vec3 rider = (inverse(MODEL_MATRIX) * vec4(MAIN_CAM_INV_VIEW_MATRIX[3].xyz, 1.0)).xyz;
		float side = atan(rider.x, rider.z);
		float look = clamp(side, -1.3, 1.3) * (1.0 - smoothstep(2.3, 3.0, abs(side)));
		float away = distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
		turn = mix(turn, look, 1.0 - smoothstep(18.0 + 8.0 * own, 30.0 + 8.0 * own, away)) * smoothstep(0.1, 0.95, UV2.x);
		VERTEX.z += 0.025 * UV2.x * sin(other * 2.0);
	}
	mat2 around = mat2(vec2(cos(turn), -sin(turn)), vec2(sin(turn), cos(turn)));
	VERTEX.xz = around * (VERTEX.xz - vec2(0.0, neck_at)) + vec2(0.0, neck_at);
	NORMAL.xz = around * NORMAL.xz;
	TANGENT.xz = around * TANGENT.xz;
	// It balances on one leg.
	VERTEX.x += 0.012 * VERTEX.y * sin(slow * 3.0);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 color = texture(color_map, UV).rgb;
	// No two are equally pink.
	color = mix(color, vec3(dot(color, vec3(0.4, 0.3, 0.3))) * vec3(1.35, 1.05, 1.05), 0.45 * fract(own * 7.3));
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ALBEDO = color * 1.45 * sea_tint(at.y, length(VERTEX)) * (1.0 + 2.0 * caustic_light(at, up.y * 0.7 + 0.3));
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = color * 0.35;        // light comes through the feathers
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
