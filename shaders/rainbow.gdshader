shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A rainbow: red outside, violet inside, and slightly brighter sky within.
// UV.y: across the colors, 0 inside to 1 outside; negative in the bright sky. UV2.x: height / radius.

uniform float strength : hint_range(0.0, 1.0) = 0.0;

float hill(float x, float middle, float width) {
	float d = (x - middle) / width;
	return exp(-d * d);
}

void fragment() {
	float across = UV.y;
	vec3 color = vec3(hill(across, 0.86, 0.30) + 0.42 * hill(across, 0.08, 0.13),
			0.92 * hill(across, 0.53, 0.21),
			hill(across, 0.22, 0.20));
	color /= max(max(color.r, color.g), max(color.b, 0.001));
	float band = smoothstep(0.0, 0.16, across) * (1.0 - smoothstep(0.80, 1.0, across));
	float inside = 0.13 * smoothstep(-1.6, 0.1, across) * (1.0 - band) * (1.0 - step(0.5, across));
	// Fainter near the ground, and never quite the same along the arch.
	float along = mix(0.45, 1.0, smoothstep(0.0, 0.35, UV2.x)) * (0.86 + 0.14 * sin(UV.x * 17.0));
	ALBEDO = mix(vec3(1.0), color, band / max(band + inside, 0.001));
	ALPHA = strength * along * (band + inside);
}
