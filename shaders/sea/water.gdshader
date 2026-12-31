shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// The surface of the sea. It is not transparent: from above, the sand below is calculated from the
// depth, which is much cheaper. UV.x = height of the seabed below.

#include "res://shaders/sea/sand.gdshaderinc"

uniform sampler2D waves_map : filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;

vec2 waves(vec2 place) {
	vec2 a = texture(waves_map, place / 9.0 + TIME * vec2(140.0, 90.0) / HOUR).rg - 0.5;
	vec2 b = texture(waves_map, place.yx / 23.0 + TIME * vec2(-70.0, 90.0) / HOUR).gr - 0.5;
	vec2 c = texture(waves_map, place / 2.7 + TIME * vec2(-240.0, 310.0) / HOUR).rg - 0.5;
	return a + b + 0.5 * c;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 slope = waves(at.xz);
	vec3 to_camera = normalize(CAMERA_POSITION_WORLD - at);
	float away = length(VERTEX);
	SPECULAR = 0.5;
	if (CAMERA_POSITION_WORLD.y > 0.0) {
		float depth = max(-UV.x, 0.0);
		vec2 seen = at.xz - to_camera.xz * depth * 0.6 + slope * min(depth, 1.0) * 0.8;
		vec3 sand = sand_color(vec3(seen.x, -0.3, seen.y)) * 1.25;
		sand *= 1.0 + 2.2 * smoothstep(0.1, 0.8, depth) * caustics(seen);
		vec3 color = sand * exp(-depth * vec3(0.95, 0.17, 0.13));
		color += mix(vec3(0.0, 0.36, 0.40), vec3(0.0, 0.12, 0.26), smoothstep(2.0, 14.0, depth)) * (1.0 - exp(-0.4 * depth));
		// Foam rolls up the beach.
		float grain = texture(sea_variation_map, at.xz / 5.0 + slope * 0.05).r;
		float roll = 0.09 * sin(TIME * TAU * 650.0 / HOUR + 9.0 * texture(sea_variation_map, at.xz / 70.0).r);
		float foam = smoothstep(0.16, 0.02, depth + roll + 0.35 * (grain - 0.5));
		foam = max(foam, 0.7 * smoothstep(0.07, 0.0, abs(depth - 0.5 - 2.0 * roll + 0.3 * (grain - 0.5))));
		ALBEDO = mix(color, vec3(0.92, 0.95, 0.94), foam);
		ROUGHNESS = mix(0.12, 0.8, foam);
		float calm = 0.55 / (1.0 + 0.012 * away);
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(-slope.x * calm, 1.0, -slope.y * calm)), 0.0)).xyz);
	} else {
		// From below: the sky is seen only when looking up steeply enough, elsewhere the deep is mirrored.
		float up = -to_camera.y + 0.9 * (slope.x + slope.y);
		float window = smoothstep(0.42, 0.78, up);
		vec3 mirrored = water_color(6.0, 0.25) * 1.15;
		vec3 light = vec3(0.62, 0.93, 0.97);
		float glitter = caustics(at.xz * 0.7 + slope * 1.5);
		ALBEDO = vec3(0.0);
		EMISSION = mix(mirrored, light, window * 0.85) + vec3(0.7, 0.95, 0.9) * glitter * mix(0.22, 0.7, window);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		NORMAL = vec3(0.0, 0.0, 1.0);
	}
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 0.8);
}
