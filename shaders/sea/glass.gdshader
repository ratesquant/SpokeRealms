shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The panes of the tube: nearly invisible, brighter where they are seen at a flat angle.
// UV.x = metres around the tube, UV.y = metres along the rail.

#include "res://shaders/sea/sea.gdshaderinc"

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float flat_angle = 1.0 - abs(dot(normalize(NORMAL), VIEW));
	float shine = 0.02 + 0.20 * pow(flat_angle, 4.0);
	// Two soft diagonal streaks on every pane.
	float streak = abs(fract((UV.y + 0.6 * UV.x) / 6.25) - 0.5);
	shine += 0.035 * smoothstep(0.06, 0.03, streak) + 0.02 * smoothstep(0.03, 0.02, abs(streak - 0.12));
	vec4 fog = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
	ALBEDO = mix(vec3(0.70, 0.95, 0.97) * sea_tint(at.y, 20.0), fog.rgb, fog.a);
	ALPHA = shine * (1.0 - 0.8 * fog.a);
	FOG = vec4(0.0);
}
