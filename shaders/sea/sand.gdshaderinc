// The sand of the seabed and the beaches, for the ground, the edge of the road and shallow water.
#include "res://shaders/sea/sea.gdshaderinc"

uniform sampler2D sand_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_far_map : source_color, filter_linear_mipmap, repeat_enable;  // the same picture
uniform sampler2D sand_normal_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D sea_variation_map : filter_linear_mipmap, repeat_enable;

const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

vec3 sand_texture(vec2 at) {
	vec3 large = texture(sand_far_map, at / 24.0).rgb;
	vec3 small = texture(sand_map, TURN * at / 7.0).rgb;
	return mix(large, small, 0.5);
}

vec3 sand_color(vec3 at) {
	float narrow = texture(sea_variation_map, at.zx / 83.0 + 0.3).r;
	vec3 color = sand_texture(at.xz);
	color = mix(vec3(dot(color, vec3(0.333))), color, 0.75) * vec3(2.45, 2.32, 2.02);
	color *= mix(0.74, 1.18, narrow);
	// Wet just above the water.
	return color * mix(0.62, 1.0, smoothstep(0.15, 0.55, at.y + 0.25 * narrow));
}

// Slope of the ripples in the directions x and z.
vec2 sand_slope(vec2 at) {
	return (texture(sand_normal_map, TURN * at / 9.0).rg - 0.5) * TURN * vec2(1.5, -1.5);
}
