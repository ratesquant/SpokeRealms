shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float amount : hint_range(0.0, 1.0) = 0.0;  // share of the lights that is visible
uniform vec2 slope = vec2(0.0);   // of the road, in the directions x and z
uniform vec3 color : source_color = vec3(1.0, 0.86, 0.32);

const vec3 BOX = vec3(36.0, 3.6, 36.0);  // m
const float HOUR = 3600.0;  // TIME restarts every hour, so everything repeats within it

varying float light;

float random(int id, float salt) {
	return fract(sin(float(id) * 12.9898 + salt * 78.233) * 43758.5453);
}

void vertex() {
	float own = random(INSTANCE_ID, 4.0);
	vec3 place = vec3(random(INSTANCE_ID, 1.0), random(INSTANCE_ID, 2.0), random(INSTANCE_ID, 3.0)) * BOX;
	float slow = TIME * TAU * floor(mix(200.0, 500.0, own)) / HOUR + own * 40.0;
	place += vec3(1.1 * sin(slow), 0.45 * sin(2.0 * slow + 1.0), 1.1 * cos(slow + own));

	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 middle = CAMERA_POSITION_WORLD + vec3(ahead.x * 13.0, 0.0, ahead.z * 13.0);
	vec2 from_middle = mod(place.xz - middle.xz + 0.5 * BOX.xz, BOX.xz) - 0.5 * BOX.xz;
	// The height above the road, which the camera follows.
	place = vec3(middle.x + from_middle.x, CAMERA_POSITION_WORLD.y - 1.9 + place.y + dot(slope, middle.xz + from_middle - CAMERA_POSITION_WORLD.xz), middle.z + from_middle.y);

	vec2 edge = smoothstep(vec2(0.5), vec2(0.42), abs(from_middle) / BOX.xz);
	float blink = 0.5 + 0.5 * sin(TIME * TAU * floor(mix(1000.0, 2600.0, random(INSTANCE_ID, 6.0))) / HOUR + own * 90.0);
	light = edge.x * edge.y * smoothstep(1.0, 2.5, distance(place, CAMERA_POSITION_WORLD)) * (0.15 + 0.85 * blink * blink);
	light *= smoothstep(0.0, 0.06, amount - random(INSTANCE_ID, 5.0));
	float size = light > 0.004 ? mix(0.13, 0.22, own) : 0.0;
	VERTEX = place + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
}

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	float away = min(1.0, dot(from_middle, from_middle));
	float soft = (1.0 - away) * (1.0 - away);
	ALBEDO = (color * soft * soft * 0.9 + vec3(1.0, 0.95, 0.7) * smoothstep(0.12, 0.02, away) * 1.6) * light;
}
