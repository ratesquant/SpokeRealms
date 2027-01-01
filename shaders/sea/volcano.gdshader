shader_type spatial;
render_mode specular_disabled;
// A volcano: sand at its foot, as on the island around it, then green slopes, and dark rock where it is
// steep, near the top and in the crater.

#include "res://shaders/sea/sand.gdshaderinc"

uniform sampler2D grass_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float foot = 6.0;      // m, height above the sea
uniform float top = 100.0;
uniform float crater = 28.0;   // m, radius

varying vec3 at;
varying vec3 up;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

void fragment() {
	vec3 normal = normalize(up);
	float share = (at.y - foot) / (top - foot);
	float large = texture(sea_variation_map, at.xz / 95.0).r;
	float small = texture(sea_variation_map, (at.zx + at.y * 0.7) / 27.0).r;
	// The picture of the rock from the two sides, so it is not stretched on steep parts.
	vec3 side = abs(normal) + 0.001;
	vec3 rock = (texture(rock_map, at.zy / 15.0).rgb * side.x + texture(rock_map, at.xz / 15.0).rgb * side.y
			+ texture(rock_map, at.xy / 15.0).rgb * side.z) / (side.x + side.y + side.z);
	rock = mix(vec3(dot(rock, vec3(0.333))), rock, 0.5) * mix(vec3(0.62, 0.55, 0.52), vec3(1.0, 0.8, 0.68), large);
	rock = mix(rock, rock * vec3(1.15, 0.62, 0.45), smoothstep(crater * 1.25, crater * 0.7, length(at.xz)));
	vec3 green = texture(grass_map, at.xz / 5.5).rgb * mix(vec3(0.62, 0.95, 0.5), vec3(1.25, 1.4, 0.8), small);
	float bare = smoothstep(0.48, 0.62, share * 0.75 + 0.55 * (1.0 - normal.y) + 0.45 * (large - 0.5) + 0.3 * (small - 0.5));
	vec3 color = mix(green, rock, bare);
	color = mix(sand_color(at), color, smoothstep(0.0, 1.0, 0.45 * (at.y - foot) + 3.0 * (small - 0.3)));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	ALBEDO = color;
	ROUGHNESS = 1.0;
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
