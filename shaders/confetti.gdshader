shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Paper from a confetti cannon: small pieces and long streamers. The place of every piece
// follows from the time since the shot alone, so nothing is calculated while none flies.

instance uniform float age = 100.0;          // s since the shot
instance uniform vec3 aim = vec3(0.0, 1.0, 0.0);
instance uniform vec2 ground = vec2(-1.0, 0.0);  // height below the muzzle, and rise per m ahead (-Z)
instance uniform float number = 0.0;         // of the cannon, so no two look the same

const vec3 COLORS[7] = vec3[](vec3(0.95, 0.10, 0.16), vec3(1.0, 0.42, 0.04), vec3(1.0, 0.78, 0.06),
		vec3(0.13, 0.72, 0.20), vec3(0.05, 0.45, 0.95), vec3(0.62, 0.16, 0.85), vec3(1.0, 0.25, 0.62));

varying flat vec3 color;
varying flat float foil;

float random(int id, float salt) {
	return fract(sin(float(id) * 12.9898 + salt * 78.233 + number * 37.719) * 43758.5453);
}

void vertex() {
	int id = INSTANCE_ID;
	bool is_streamer = COLOR.r > 0.5;
	float own = random(id, 1.0);
	float other = random(id, 2.0);

	// Air stops the paper quickly, and then it sinks at an even speed.
	vec3 speed = normalize(aim + vec3(random(id, 3.0) - 0.5, 0.0, random(id, 4.0) - 0.5) * vec3(0.9, 0.0, 1.3))
			* mix(3.5, is_streamer ? 11.0 : 13.0, own);
	float drag = mix(1.3, 2.0, other);
	float sinking = is_streamer ? mix(0.9, 1.3, other) : mix(0.7, 1.4, random(id, 5.0));
	vec2 end = speed.xz / drag;
	float floor_y = ground.x - end.y * ground.y + 0.02;
	float landing = ((speed.y + sinking) / drag - floor_y) / sinking;

	float along = VERTEX.y;                   // of a streamer, 0 is the front
	float now = min(age, landing);
	float time = max(now - (is_streamer ? along * 0.42 : 0.0), 0.0);
	float slowed = (1.0 - exp(-drag * time)) / drag;
	vec3 at = vec3(speed.x * slowed, (speed.y + sinking) * slowed - sinking * time, speed.z * slowed);
	float in_air = 1.0 - smoothstep(landing - 0.25, landing, age);
	float gone = 1.0 - smoothstep(9.0, 13.0, age + 2.0 * other);

	float swing = now * mix(2.0, 4.0, own) + other * 40.0;
	at.xz += 0.22 * vec2(sin(swing), cos(swing * 0.8)) * smoothstep(0.3, 1.5, now);
	if (is_streamer) {
		// A curl that opens after the shot and hangs above its front end.
		float open = smoothstep(0.15, 1.3, now);
		float turn = along * TAU * 3.5 + own * 40.0 + now * 2.5;
		vec3 out_of = vec3(cos(turn), 0.0, sin(turn));
		at += out_of * 0.13 * open * (0.4 + along);
		at.y += along * 1.3 * open * in_air;
		at.x += along * (own - 0.5) * 1.8 * (1.0 - in_air);
		at.y += VERTEX.x * 0.075 * gone;
		at.xz += VERTEX.x * 0.03 * gone * vec2(-out_of.z, out_of.x);
		NORMAL = out_of;
	} else {
		float a = now * mix(5.0, 11.0, own) + other * 30.0;
		float b = now * mix(2.0, 6.0, other) + own * 30.0;
		vec3 side = normalize(vec3(cos(b), 0.7 * sin(a) * in_air, sin(b)));
		vec3 up = normalize(cross(side, mix(vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.6, cos(a)), in_air)));
		vec3 size = gone * vec3(mix(0.06, 0.09, own), mix(0.09, 0.14, other), 0.0) * smoothstep(0.0, 0.06, age);
		// Small right in front of the camera, or one piece hides the road.
		size *= smoothstep(0.4, 2.5, distance((MODEL_MATRIX * vec4(at, 1.0)).xyz, CAMERA_POSITION_WORLD));
		at += side * VERTEX.x * size.x + up * (VERTEX.y - 0.5) * size.y;
		NORMAL = normalize(cross(side, up));
	}
	at.y = max(at.y, ground.x - at.z * ground.y + 0.015 + 0.01 * own);
	VERTEX = age <= 0.0 || gone <= 0.0 ? vec3(0.0) : at;
	color = COLORS[int(random(id, 6.0) * 6.999)];
	// One piece in five is gold or silver foil, which flashes in the sun.
	foil = !is_streamer && random(id, 7.0) < 0.2 ? 1.0 : 0.0;
	color = mix(color, other < 0.6 ? vec3(1.0, 0.74, 0.22) : vec3(0.92, 0.94, 0.97), foil);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = mix(0.45, 0.22, foil);
	METALLIC = 0.25 * foil;
	BACKLIGHT = color * 0.4;
	EMISSION = color * mix(0.08, 0.3, foil);
}
