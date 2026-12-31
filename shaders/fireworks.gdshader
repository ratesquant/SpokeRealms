shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform, blend_premul_alpha;
// One firework shell. The place of every spark follows from the time since the launch alone.
// Instance 0 is the light that the burst throws on the sky, 1 the rising rocket, all others are
// sparks with a trail. Premultiplied, so a spark covers the bright evening sky and also adds light.

uniform int sparks = 420;

instance uniform float age = -1.0;         // s since the launch, negative: too small to see
instance uniform vec4 shell = vec4(1.9, 90.0, 200.0, 1.0);  // s of the rise, radius (m), height above the launch (m), number
instance uniform vec3 outer = vec3(1.0, 0.1, 0.1);
instance uniform vec3 inner = vec3(1.0, 0.8, 0.2);
instance uniform vec3 later = vec3(1.0, 0.1, 0.1);  // color of the outer ones at the end

const float DRAG = 1.9;       // 1/s
const float SINKING = 7.0;    // m/s, once the air has stopped a spark
const float INSIDE = 0.27;    // share of the sparks in the inner ball

varying vec2 place;           // across, and along the trail
varying vec3 color;
varying float light;
varying flat float is_glow;

float random(int id, float salt) {
	return fract(sin(float(id) * 12.9898 + salt * 78.233 + shell.w * 37.719) * 43758.5453);
}

vec3 spark(vec3 speed, float time) {
	float slowed = (1.0 - exp(-DRAG * time)) / DRAG;
	return speed * slowed - vec3(0.0, SINKING * (time - slowed), 0.0);
}

void vertex() {
	int id = INSTANCE_ID;
	float along = VERTEX.y;
	float time = age - shell.x;
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - middle);
	float away = distance(CAMERA_POSITION_WORLD, middle);
	vec3 at = vec3(0.0);
	place = vec2(VERTEX.x * 2.0, along);
	is_glow = 0.0;
	color = vec3(1.0);
	light = 0.0;
	if (id == 0) {
		is_glow = 1.0;
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_camera));
		place = vec2(VERTEX.x, along - 0.5) * 2.0;
		at = (right * place.x + cross(to_camera, right) * place.y) * shell.y * 2.4;
		color = mix(vec3(1.0, 0.95, 0.85), mix(outer, vec3(1.0), 0.2), smoothstep(0.0, 0.25, time));
		light = time < 0.0 ? 0.0 : 0.50 * exp(-time * 6.0) + 0.17 * exp(-time * 1.1) * (1.0 - smoothstep(2.0, 3.4, time));
	} else {
		vec3 front;
		vec3 back;
		float width = 0.0068 * away;
		if (id == 1) {
			// It slows down on the way up.
			float a = clamp(age - along * 0.42, 0.0, shell.x) / shell.x;
			float b = max(a - 0.02, 0.0);
			float sway = 5.0 * sin(shell.w * 2.4);
			front = vec3(sway * (1.0 - a), -shell.z * (1.0 - a) * (1.0 - a), 0.0);
			back = vec3(sway * (1.0 - b), -shell.z * (1.0 - b) * (1.0 - b) - 0.01, 0.0);
			color = vec3(1.0, 0.72, 0.36);
			light = 0.8 * step(0.0, age) * (1.0 - smoothstep(shell.x - 0.1, shell.x + 0.15, age));
		} else {
			int number = id - 2;
			bool is_inside = random(id, 1.0) < INSIDE;
			// Evenly over a ball, as a well made shell does it.
			float y = 1.0 - 2.0 * (float(number) + 0.5) / float(sparks);
			float turn = float(number) * 2.39996 + shell.w;
			vec3 direction = vec3(sqrt(1.0 - y * y) * cos(turn), y, sqrt(1.0 - y * y) * sin(turn));
			direction += 0.10 * (vec3(random(id, 2.0), random(id, 3.0), random(id, 4.0)) - 0.5);
			vec3 speed = direction * shell.y * DRAG * mix(0.94, 1.04, random(id, 5.0)) * (is_inside ? 0.5 : 1.0);
			float life = mix(2.5, 3.7, random(id, 6.0)) * (is_inside ? 0.85 : 1.0);
			float now = max(min(time, life), 0.0);
			float tail = 0.17 + 0.5 * smoothstep(0.2, 1.6, now);
			front = spark(speed, max(now - along * tail, 0.0));
			back = spark(speed, max(now - along * tail - 0.03, 0.0) - 0.001);
			color = is_inside ? inner : mix(outer, later, smoothstep(1.0, 1.9, time));
			color = mix(vec3(1.0, 0.96, 0.88), color, smoothstep(0.02, 0.32, time));
			light = time < 0.0 ? 0.0 : 1.0 - smoothstep(life - 0.9, life, time);
			// At the end they twinkle.
			light *= mix(1.0, 0.35 + 0.65 * step(0.45, fract(time * 7.0 + random(id, 7.0))), smoothstep(1.7, 2.3, time));
			width *= 0.8 + 0.4 * random(id, 8.0);
		}
		vec3 side = cross(front - back, to_camera);
		side = length(side) > 1e-4 ? normalize(side) : vec3(1.0, 0.0, 0.0);
		at = front + side * VERTEX.x * width * mix(1.0, 0.45, along);
		light *= light > 0.0 ? 1.0 : 0.0;
	}
	if (age >= 0.0 && light <= 0.002) {
		at = vec3(0.0);
	}
	if (age < 0.0) {
		at *= 0.0001;
	}
	VERTEX = (VIEW_MATRIX * vec4(middle + at, 1.0)).xyz;
}

void fragment() {
	if (is_glow > 0.5) {
		float out_of = clamp(1.0 - length(place), 0.0, 1.0);
		ALBEDO = color * light * out_of * out_of;
		ALPHA = 0.0;
	} else {
		float across = 1.0 - place.x * place.x;
		float core = across * across;
		float strong = light * core * pow(1.0 - place.y, 1.4);
		ALBEDO = mix(color, vec3(1.0), 0.35 * core * core * (1.0 - place.y)) * strong * 1.9;
		ALPHA = clamp(strong, 0.0, 1.0);
	}
}
