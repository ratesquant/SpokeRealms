shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Bubbles that rise from a place on the seabed. The origin of the instance is that place.

#include "res://shaders/sea/sea.gdshaderinc"

const float RISE = 7.0;          // m

varying vec3 at;
varying float strength;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec4 own = INSTANCE_CUSTOM;
	float share = fract(own.x + floor(mix(300.0, 520.0, own.y)) * TIME / HOUR);
	float top = min(RISE, -foot.y - 0.1);
	float height = share * top;
	float turn = height * mix(2.0, 3.5, own.z) + own.x * 40.0;
	at = foot + vec3(sin(turn), 0.0, cos(turn)) * (0.06 + 0.09 * height) + vec3((own.y - 0.5) * 0.4, height, (own.z - 0.5) * 0.4);
	float size = mix(0.018, 0.06, own.w * own.w) * (1.0 + 0.6 * share);
	at += (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size * 2.0;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
	strength = smoothstep(0.0, 0.05, share) * smoothstep(1.0, 0.93, share);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float rim = smoothstep(0.55, 0.9, r) * smoothstep(1.0, 0.92, r);
	float spot = smoothstep(0.32, 0.1, length(p - vec2(-0.35, -0.38)));
	ALBEDO = vec3(0.80, 0.97, 1.0);
	ALPHA = clamp(rim * 0.6 + spot * 0.9 + 0.08 * step(r, 1.0), 0.0, 1.0) * strength * (1.0 - sea_fog(at, CAMERA_POSITION_WORLD, 1.0).a);
	FOG = vec4(0.0);
}
