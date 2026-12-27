shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Two flat cloud layers drawn on a dome that follows the camera: low puffy clouds
// and high thin ones. Drawn on a dome, not in the sky shader, because a moving sky
// makes Godot recalculate the ambient light every frame.

uniform sampler2D noise_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float amount : hint_range(0.0, 1.0) = 0.4; // share of the sky covered by low clouds
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform vec3 haze_color : source_color = vec3(0.75, 0.87, 0.9);
uniform vec3 lit : source_color = vec3(1.0, 0.995, 0.985);
uniform vec3 shaded : source_color = vec3(0.80, 0.84, 0.88);
uniform float visibility = 1.0;  // less in fog

// Noise images passed per TIME period. Whole numbers, so nothing jumps when TIME restarts.
uniform float time_period = 3600.0;  // s
uniform vec2 low_drift = vec2(8.0, 3.0);
uniform vec2 high_drift = vec2(3.0, 4.0);

const float DOME_RADIUS = 7500.0;    // m, beyond the ground and inside the camera's range
const float LOW_SCALE = 0.25;        // cloud height / width covered by one noise image
const float HIGH_SCALE = 0.55;

varying vec3 direction;

void vertex() {
	direction = VERTEX;
	VERTEX = mat3(VIEW_MATRIX) * VERTEX * DOME_RADIUS;
}

void fragment() {
	vec3 dir = normalize(direction);
	// Where the line of sight meets a flat layer; the extra bit bends it at the horizon.
	vec2 flat_layer = dir.xz / (max(dir.y, 0.0) + 0.05);
	float period = TIME / time_period;

	// Low clouds: brighter on the side facing the sun, grayer where thick.
	vec2 uv = flat_layer * LOW_SCALE + low_drift * period;
	float noise = texture(noise_map, uv).r;
	float toward_sun = texture(noise_map, uv + 0.018 * normalize(to_sun.xz)).r;
	float edge = 1.0 - amount;
	float low = smoothstep(edge, edge + 0.22, noise);
	float thick = smoothstep(edge + 0.1, edge + 0.6, noise);
	float light = clamp(0.8 + 2.2 * (noise - toward_sun) - 0.45 * thick, 0.0, 1.0);

	// High clouds: thin, stretched streaks, never fully covering.
	vec2 high_uv = flat_layer * HIGH_SCALE * vec2(0.35, 1.0) + high_drift * period;
	float high = 0.4 * smoothstep(1.0 - amount, 1.6 - amount, texture(noise_map, high_uv).r);

	float cover = 0.95 * low;
	float alpha = cover + high * (1.0 - cover);
	vec3 color = mix(lit, mix(shaded, lit, light), cover / max(alpha, 0.001));

	// Far clouds melt into the haze at the horizon.
	color = mix(haze_color, color, smoothstep(0.0, 0.25, dir.y));
	ALBEDO = color;
	ALPHA = visibility * alpha * smoothstep(0.01, 0.12, dir.y);
}
