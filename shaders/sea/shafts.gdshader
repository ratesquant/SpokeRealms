shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Shafts of sunlight that come down from the surface. Cards that turn towards the camera.

const float HOUR = 3600.0;

varying float light;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 to_camera = CAMERA_POSITION_WORLD - foot;
	vec2 flat_way = normalize(to_camera.xz);
	vec3 side = vec3(flat_way.y, 0.0, -flat_way.x);
	float own = fract(foot.x * 0.137 + foot.z * 0.071);
	float height = VERTEX.y;  // 0 at the bottom, 1 at the surface
	float length_down = min(-foot.y, 24.0);
	vec3 top = vec3(foot.x, -0.05, foot.z);
	// They lean away from the sun, like the shadows.
	vec3 place = top + vec3(-0.45, -1.0, -0.54) * (1.0 - height) * length_down;
	place += side * VERTEX.x * mix(1.6, 4.2, own) * mix(1.35, 0.75, height);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
	float away = length(to_camera.xz);
	float shimmer = 0.6 + 0.4 * sin(TAU * (floor(mix(150.0, 420.0, own)) * TIME / HOUR + own * 9.0));
	light = shimmer * smoothstep(5.0, 13.0, away) * exp(-away / 38.0) * smoothstep(0.0, -1.5, CAMERA_POSITION_WORLD.y);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = (1.0 - UV.y) * (1.0 - UV.y) * smoothstep(0.0, 0.05, UV.y);
	float lines = 0.65 + 0.35 * sin(UV.x * 21.0) * sin(UV.x * 8.0 + 1.0);
	ALBEDO = vec3(0.35, 0.72, 0.68) * across * across * along * lines * light * 0.42;
}
