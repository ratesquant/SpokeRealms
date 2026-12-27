shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
// Birds with flapping wings. Vertex colors: r = share of the wing (0 body, 1 tip).
// Flocks circle all the time. Birds by the road sit still until `flown` starts to count.

uniform vec3 color : source_color = vec3(0.06);
uniform bool circling = false;
uniform float radius = 60.0;         // m
uniform float laps_per_hour = 90.0;  // whole number, because TIME restarts every hour
instance uniform float flown = 0.0;  // s since these birds took off

float random(int id, float salt) {
	return fract(sin(float(id) * 12.9898 + salt * 78.233) * 43758.5453);
}

void vertex() {
	float own = random(INSTANCE_ID, 1.0);
	float wing = COLOR.r;
	float beat = TIME * TAU * floor(mix(3.0, 4.2, own) * (circling ? 0.7 : 1.7)) + own * 20.0;
	if (circling) {
		// Glide now and then.
		float flap = smoothstep(-0.3, 0.4, sin(TIME * TAU * 0.1 + own * 30.0));
		VERTEX.y += abs(VERTEX.x) * (0.15 + 0.6 * flap * sin(beat - wing));
		float angle = TAU * laps_per_hour * TIME / 3600.0 - (0.9 * own + 0.02 * float(INSTANCE_ID));
		float out_at = radius * (1.0 + 0.22 * (random(INSTANCE_ID, 2.0) - 0.5));
		float height = 9.0 * random(INSTANCE_ID, 3.0) + 2.5 * sin(TIME * TAU * 0.05 + own * 9.0);
		float bank = 0.35;
		VERTEX.xy = mat2(vec2(cos(bank), sin(bank)), vec2(-sin(bank), cos(bank))) * VERTEX.xy;
		vec3 right = vec3(cos(angle), 0.0, -sin(angle));
		vec3 back = vec3(sin(angle), 0.0, cos(angle));
		VERTEX = right * (out_at + VERTEX.x) + back * VERTEX.z + vec3(0.0, height + VERTEX.y, 0.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
	} else {
		float t = max(0.0, flown - 0.4 * own);
		float open = smoothstep(0.0, 0.15, t);
		VERTEX.x *= mix(mix(1.0, 0.22, step(0.01, wing)), 1.0, open);
		VERTEX.y += open * abs(VERTEX.x) * 0.95 * sin(beat - wing);
		// Sitting upright, then level.
		float pitch = 0.65 * (1.0 - open);
		VERTEX.yz = vec2(VERTEX.y * cos(pitch) - VERTEX.z * sin(pitch), VERTEX.y * sin(pitch) + VERTEX.z * cos(pitch));
		// Off and away, rising faster at first.
		float turn = (own - 0.5) * 1.6;
		vec3 way = vec3(sin(turn), 0.0, -cos(turn));
		VERTEX = vec3(-way.z * VERTEX.x - way.x * VERTEX.z, VERTEX.y, way.x * VERTEX.x - way.z * VERTEX.z);
		VERTEX += way * (3.0 * t + 1.4 * t * t) + vec3(0.0, 1.7 * t + 0.35 * t * t, 0.0);
		NORMAL = vec3(0.0, 1.0, 0.0);
	}
}

void fragment() {
	ALBEDO = color * mix(1.0, 1.7, COLOR.g);
	ROUGHNESS = 1.0;
}
