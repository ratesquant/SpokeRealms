shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// UV: metres from the middle of the hexagon. Vertex color r: 1 on the rim.

uniform float radius = 2.6;
uniform vec3 teal : source_color = vec3(0.06, 0.62, 0.63);
uniform vec3 orange : source_color = vec3(0.94, 0.49, 0.18);
uniform vec3 yellow : source_color = vec3(0.95, 0.76, 0.31);

const float TURNS_PER_HOUR = 450.0;  // whole, because TIME restarts every hour

void vertex() {
	float angle = TIME * TAU * TURNS_PER_HOUR / 3600.0;
	VERTEX.xz = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * VERTEX.xz;
}

void fragment() {
	float away = length(UV);
	float pixel = fwidth(away) + 0.001;
	// Twelve spokes, to the corners and the middles of the sides.
	float sector = TAU / 12.0;
	float angle = abs(mod(atan(UV.y, UV.x) + 0.5 * sector, sector) - 0.5 * sector) * away;
	float spoke = (1.0 - smoothstep(0.025, 0.025 + pixel, angle)) * step(0.5, away);
	float hub = 1.0 - smoothstep(0.5 - pixel, 0.5 + pixel, away);
	float glow = exp(-1.6 * max(0.0, away - 0.5));
	// A slow wave of light from the hub to the rim.
	float wave = pow(0.5 + 0.5 * sin(away * 3.0 - TIME * TAU * 0.4), 6.0);
	vec3 pane = mix(teal, yellow, 0.55 * glow);
	ALBEDO = mix(mix(mix(pane, yellow, spoke), yellow, hub), orange, COLOR.r);
	ALPHA = mix(clamp(0.26 + 0.16 * glow + 0.12 * wave + 0.5 * spoke + 0.55 * hub, 0.0, 0.85), 0.88, COLOR.r);
}
