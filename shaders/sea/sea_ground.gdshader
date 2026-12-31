shader_type spatial;
render_mode specular_disabled;
// Seabed and islands: sand, with grass on the highest parts.

#include "res://shaders/sea/sand.gdshaderinc"

uniform sampler2D grass_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 at;
varying vec3 up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

void fragment() {
	vec3 color = sand_color(at);
	vec3 normal = normalize(up);
	if (at.y > 1.2) {
		float patches = texture(sea_variation_map, at.xz / 31.0).r;
		vec3 grass = texture(grass_map, at.xz / 2.6).rgb * vec3(1.6, 1.5, 1.1) * mix(0.75, 1.2, patches);
		color = mix(color, grass, smoothstep(0.52, 0.6, patches + 0.16 * (at.y - 3.0) + 0.3 * (dot(color, vec3(0.333)) - 0.5)));
	}
	vec2 slope = sand_slope(at.xz);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(normal + vec3(slope.x, 0.0, slope.y) * 0.9), 0.0)).xyz);
	ALBEDO = color * sea_tint(at.y, length(VERTEX)) * mix(1.0, 1.35, smoothstep(0.0, -1.5, at.y)) * (0.93 + 3.6 * caustic_light(at, normal.y));
	ROUGHNESS = 1.0;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
