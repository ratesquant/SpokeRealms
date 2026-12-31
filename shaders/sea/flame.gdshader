shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The flame of a torch: a card that turns to the camera around its upright axis.

const float HOUR = 3600.0;  // TIME restarts every hour

varying float own;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	own = fract(foot.x * 0.37 + foot.z * 0.71) * TAU;
	vec2 away = CAMERA_POSITION_WORLD.xz - foot.xz;
	vec2 side = normalize(vec2(away.y, -away.x));
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 at = foot + size * vec3(side.x * VERTEX.x, VERTEX.y, side.y * VERTEX.x);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float up = 1.0 - UV.y;
	float time = TIME * TAU / HOUR;
	float bend = up * up * (0.13 * sin(time * 8200.0 + own) + 0.08 * sin(time * 13700.0 + 2.0 * own + 5.0 * up));
	float across = abs(UV.x - 0.5 - bend) * 2.0;
	float high = 0.86 + 0.10 * sin(time * 10300.0 + own * 3.0);
	float wide = 0.62 * sqrt(clamp(up * 5.0, 0.0, 1.0)) * pow(clamp(1.0 - up / high, 0.0, 1.0), 0.75);
	float inside = smoothstep(wide, wide * 0.35, across) * step(0.001, wide);
	float core = smoothstep(wide * 0.6, 0.0, across) * (1.0 - up);
	ALBEDO = mix(vec3(1.0, 0.28, 0.03), vec3(1.0, 0.82, 0.38), core) * 1.5;
	ALPHA = inside;
}
