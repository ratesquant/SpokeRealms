shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
// Leaves drifting down around the camera. They hang in a box that moves with the camera,
// but each keeps its place in the world until it leaves the box and comes back on the
// other side. So a few hundred leaves are enough, and they stream past while riding.

uniform sampler2D leaf_map : source_color, filter_linear_mipmap, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 1.0;  // share of the leaves that is visible

const vec3 BOX = vec3(34.0, 9.0, 34.0);  // m
const float HOUR = 3600.0;  // TIME restarts every hour, so everything repeats within it

varying vec3 tint;

float random(int id, float salt) {
	return fract(sin(float(id) * 12.9898 + salt * 78.233) * 43758.5453);
}

void vertex() {
	vec3 start = vec3(random(INSTANCE_ID, 1.0), random(INSTANCE_ID, 2.0), random(INSTANCE_ID, 3.0));
	float own = random(INSTANCE_ID, 4.0);
	// Whole boxes per hour: about 0.6 to 1.1 m/s down, 1 m/s with the wind.
	vec3 boxes = vec3(105.0, -floor(mix(240.0, 440.0, own)), 60.0);
	vec3 place = (start + fract(boxes * TIME / HOUR)) * BOX;
	float swing = TIME * TAU * floor(mix(900.0, 1900.0, own)) / HOUR + own * 40.0;
	place.xz += 0.35 * vec2(sin(swing), cos(swing));

	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 middle = CAMERA_POSITION_WORLD + vec3(ahead.x * 13.0, 1.8, ahead.z * 13.0);
	vec3 from_middle = mod(place - middle + 0.5 * BOX, BOX) - 0.5 * BOX;
	place = middle + from_middle;

	// Grow and shrink at the sides of the box and right in front of the camera.
	vec3 edge = smoothstep(vec3(0.5), vec3(0.42), abs(from_middle) / BOX);
	float size = edge.x * edge.y * edge.z * smoothstep(0.7, 1.8, distance(place, CAMERA_POSITION_WORLD));
	size *= smoothstep(0.0, 0.08, amount - random(INSTANCE_ID, 5.0)) * mix(0.10, 0.17, own);

	// Tumble
	float a = swing;
	float b = TIME * TAU * floor(mix(500.0, 1500.0, start.x)) / HOUR + start.z * 30.0;
	vec3 side = vec3(cos(b), 0.5 * sin(a), sin(b));
	vec3 up = normalize(cross(side, vec3(sin(a), 0.8, cos(a))));
	side = normalize(side);
	VERTEX = place + (side * VERTEX.x + up * VERTEX.y) * size;
	NORMAL = vec3(0.0, 1.0, 0.0);
	int picture = INSTANCE_ID % 16;
	UV = (UV + vec2(float(picture % 4), float(picture / 4))) / 4.0;
	tint = mix(vec3(1.0, 0.75, 0.45), vec3(1.5, 1.35, 0.6), random(INSTANCE_ID, 6.0));
}

void fragment() {
	vec4 leaf = texture(leaf_map, UV);
	ALBEDO = leaf.rgb * tint;
	BACKLIGHT = ALBEDO * 0.6;
	ALPHA = leaf.a * 1.3;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 1.0;
}
