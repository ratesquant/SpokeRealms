shader_type spatial;
// Crabs on the beaches. Each one walks sideways, as crabs do, stops to wave its claws, and hurries away
// from the road when the rider comes near. All of it is calculated here, from the time and the distance
// to the camera. INSTANCE_CUSTOM: its own time, the way it runs along x (m, with a sign), another random
// number, and its color (0 = red, 1 = yellow).

#include "res://shaders/sea/sea.gdshaderinc"
#include "res://shaders/sea/crab_wave.gdshaderinc"

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float holds_sign = 0.0;  // 1 = it stands still and waves a sign (crab_sign.gdshader)

const vec3 RED = vec3(0.86, 0.045, 0.03);
const vec3 YELLOW = vec3(1.0, 0.55, 0.02);
const float FAR = 17.0;          // m to the camera where it starts to run
const float NEAR = 9.5;          // and where it has arrived
const vec2 SHOULDER = vec2(0.115, 0.125);  // m, of the model

varying vec3 shape;
varying vec3 at;
varying flat vec3 shell;
varying flat float is_blinking;

void vertex() {
	shape = VERTEX;
	float fright = 1.0 - smoothstep(NEAR, FAR, distance(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz));
	float turn = fract(floor(340.0 + 130.0 * INSTANCE_CUSTOM.z) * TIME / HOUR + INSTANCE_CUSTOM.x);
	float walk = smoothstep(0.0, 0.16, turn) - smoothstep(0.5, 0.66, turn);
	float moved = (1.0 - holds_sign) * INSTANCE_CUSTOM.y * max(fright, 0.35 * walk);
	float side = sign(VERTEX.x);
	float outward = abs(VERTEX.x);

	// Legs: three on each side, one after the other.
	float leg = (1.0 - smoothstep(0.06, 0.10, VERTEX.y)) * smoothstep(0.10, 0.13, outward);
	float number = VERTEX.z > 0.03 ? 0.0 : (VERTEX.z > -0.03 ? 0.4 : 0.8);
	float step_of = moved * 42.0 + PI * (number + (side > 0.0 ? 1.0 : 0.0));
	VERTEX.y += leg * 0.028 * max(sin(step_of), 0.0);
	VERTEX.x += leg * 0.022 * cos(step_of);

	// Claws: waved in turns while it stands, both up when it is afraid.
	float claw = smoothstep(0.115, 0.15, outward) * smoothstep(0.115, 0.15, VERTEX.y);
	float stands = side > 0.0 ? smoothstep(0.18, 0.22, turn) * (1.0 - smoothstep(0.42, 0.46, turn))
			: smoothstep(0.70, 0.74, turn) * (1.0 - smoothstep(0.92, 0.96, turn));
	float beat = sin(TAU * (9000.0 * TIME / HOUR + INSTANCE_CUSTOM.x));
	float raised = (1.0 - holds_sign) * claw * side * mix(stands * (0.2 + 0.32 * beat), 0.35 + 0.15 * beat, fright);
	vec2 arm = VERTEX.xy - vec2(side * SHOULDER.x, SHOULDER.y);
	VERTEX.xy += mat2(vec2(cos(raised), sin(raised)), vec2(-sin(raised), cos(raised))) * arm - arm;

	VERTEX.xy = waved(VERTEX.xy, holds_sign * claw);
	VERTEX.y += holds_sign * hop() * (1.0 - leg);

	VERTEX.y += 0.008 * abs(sin(moved * 42.0)) * (1.0 - leg);
	VERTEX.x += moved;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shell = mix(RED, YELLOW, INSTANCE_CUSTOM.w);
	is_blinking = step(fract(floor(800.0 + 200.0 * INSTANCE_CUSTOM.z) * TIME / HOUR + INSTANCE_CUSTOM.x * 7.0), 0.04);
}

void fragment() {
	vec3 color = texture(color_map, UV).rgb;
	float light = max(color.r, max(color.g, color.b));
	float is_colored = smoothstep(0.35, 0.65, (light - min(color.r, min(color.g, color.b))) / max(light, 0.01)) * smoothstep(0.1, 0.3, light);
	color = mix(color, shell * mix(0.5, 1.1, light), max(is_colored, is_blinking));
	// A smile on the side of the eyes.
	if (shape.z > 0.05 && shape.y < 0.13) {
		float off = abs(shape.y - 0.072 - 9.0 * shape.x * shape.x);
		float smile = (1.0 - smoothstep(0.0022, 0.0048, off)) * (1.0 - smoothstep(0.040, 0.046, abs(shape.x)));
		color = mix(color, vec3(0.10, 0.01, 0.01), smile);
	}
	ALBEDO = color * sea_tint(at.y, length(VERTEX));
	ROUGHNESS = 0.42;
	SPECULAR = 0.5;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
