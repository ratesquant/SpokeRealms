shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Upright sheets of drifting mist across the road. They fade out before the camera
// reaches them, where the fog of the environment takes over.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 color : source_color = vec3(0.8);
uniform float strength = 0.4;

varying float fade;
varying float own;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float away = distance(foot, CAMERA_POSITION_WORLD);
	fade = smoothstep(7.0, 22.0, away) * (1.0 - smoothstep(130.0, 190.0, away));
	own = fract(foot.x * 0.037 + foot.z * 0.053);
	if (fade < 0.01) {
		VERTEX = vec3(0.0);  // no pixels, no cost
	}
}

void fragment() {
	// Whole images per hour, because TIME restarts every hour.
	vec2 at = vec2(UV.x * 0.16 + own + 9.0 * TIME / 3600.0, UV.y * 0.07 + own * 3.0);
	float wisps = smoothstep(0.25, 0.75, texture(noise_map, at).r);
	float shape = smoothstep(0.0, 0.3, UV.x) * smoothstep(1.0, 0.7, UV.x) * smoothstep(0.0, 0.65, UV.y)
			* smoothstep(1.0, 0.7, UV.y);
	ALBEDO = color;
	ALPHA = strength * fade * wisps * shape;
}
