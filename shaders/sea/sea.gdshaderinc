// What all materials of an undersea track share: the color of the water between the camera and an
// object, light that gets blue and weaker with depth, and the moving net of light on the seabed.
// The sea is at height 0. Only the part of the view that is under water counts, so nothing jumps
// when the camera goes through the surface.

uniform sampler2D caustics_map : filter_linear_mipmap, repeat_enable;

const float HOUR = 3600.0;       // TIME restarts every hour, so everything repeats within it
const float SEA_FOG = 0.017;     // 1/m
const vec3 SHALLOW = vec3(0.075, 0.42, 0.49);
const vec3 DEEP = vec3(0.008, 0.095, 0.21);
const vec3 AIR = vec3(0.52, 0.66, 0.72);

// Color of water without an object in it. up: from -1, looking down, to 1.
vec3 water_color(float depth, float up) {
	vec3 color = mix(SHALLOW, DEEP, smoothstep(0.0, 34.0, depth));
	return color * (1.0 + 0.55 * clamp(up, -0.6, 1.0));
}

// For FOG. thickness: less than 1 for things inside the tube, where there is air.
vec4 sea_fog(vec3 at, vec3 camera, float thickness) {
	vec3 ray = at - camera;
	float away = length(ray);
	float low = min(at.y, camera.y);
	float high = max(at.y, camera.y);
	float share = high <= 0.0 ? 1.0 : (low >= 0.0 ? 0.0 : low / (low - high));
	float amount = 1.0 - exp(-SEA_FOG * thickness * away * share);
	float depth = -0.5 * (min(at.y, 0.0) + min(camera.y, 0.0));
	float haze = 1.0 - exp(-0.0005 * away * (1.0 - share));
	vec3 color = water_color(depth, ray.y / max(away, 0.01));
	return vec4(mix(AIR, color, amount / max(amount + haze, 1e-4)), max(amount, haze));
}

// Red light is lost first. Near the camera the lamps of the tube bring the colors back.
vec3 sea_tint(float height, float away) {
	float lost = 1.0 - exp(min(height, 0.0) / 17.0);
	return mix(vec3(1.0), vec3(0.34, 0.72, 0.86), lost * mix(0.4, 1.0, smoothstep(6.0, 45.0, away)));
}

float caustics(vec2 at) {
	float a = texture(caustics_map, at / 6.4 + TIME * vec2(150.0, 110.0) / HOUR).r;
	float b = texture(caustics_map, at.yx / 7.9 + TIME * vec2(-120.0, 140.0) / HOUR + 0.4).r;
	return min(a, b);
}

// Light of the net at a height. up: 1 on level ground.
float caustic_light(vec3 at, float up) {
	if (at.y > 0.0) {
		return 0.0;
	}
	float strength = smoothstep(0.0, -0.6, at.y) * exp(at.y / 14.0) * max(up, 0.0);
	return strength < 0.02 ? 0.0 : strength * caustics(at.xz + at.y * vec2(0.5, 0.3));
}
