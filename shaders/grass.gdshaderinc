// Grass color for the ground and for the edge of the road, so the two match exactly.
// `at` is the place in the world in metres, seen from above.
uniform sampler2D grass_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D variation_map : filter_linear_mipmap, repeat_enable;

uniform float autumn_grass = 0.0;  // 0 = fresh green, 1 = dry and yellow

// Drier and greener areas. Also used for the tufts.
vec3 grass_tint(vec2 at) {
	float large = texture(variation_map, at / 640.0).r;
	float small = texture(variation_map, at.yx / 170.0 + 0.4).r;
	vec3 tint = mix(vec3(0.85, 1.0, 0.80), vec3(1.45, 1.25, 0.95), large) * mix(0.78, 1.22, small);
	return tint * mix(vec3(1.0), vec3(1.42, 1.0, 1.05), autumn_grass * mix(0.5, 1.0, large));
}

vec3 grass_color(vec2 at) {
	// Two sizes, turned differently, hide the repetition.
	vec3 fine = texture(grass_map, at / 1.9).rgb;
	vec3 coarse = texture(grass_map, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at / 7.3).rgb;
	return mix(fine, coarse, 0.45) * grass_tint(at) * 1.35;
}
