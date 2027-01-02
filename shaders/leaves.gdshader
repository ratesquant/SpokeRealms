shader_type spatial;
// Leaves cover many pixels several times over, so their light is as cheap as possible:
// calculated per corner, without shine, and without shadows falling on them.
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
// Vertex colors: r = daylight reaching the leaf, g = sway in the wind, b = random tint.

uniform sampler2D twig_map : source_color, filter_linear_mipmap, repeat_disable;

uniform float brightness = 1.15;
uniform float autumn : hint_range(0.0, 1.0) = 0.0;
uniform float bare : hint_range(0.0, 1.0) = 0.0;  // share of the twigs without leaves

varying vec3 tint;

#include "res://shaders/tree_sway.gdshaderinc"
#include "res://shaders/detail.gdshaderinc"

void vertex() {
	vec3 tree_at = MODEL_MATRIX[3].xyz;
	VERTEX = sway(VERTEX, COLOR.g, tree_at);
	// Every tree is a slightly different green, and so is every twig.
	float tree = fract(sin(dot(tree_at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	tint = mix(vec3(0.80, 0.90, 0.72), vec3(1.12, 1.0, 0.80), tree) * mix(0.8, 1.15, COLOR.b);
	// Autumn: some trees are still green, others gold, orange or rust.
	float turned = autumn * smoothstep(0.15, 0.5, fract(tree * 7.31) + 0.3 * COLOR.b);
	vec3 fall = mix(vec3(1.75, 1.05, 0.35), vec3(2.0, 0.62, 0.30), fract(tree * 3.7)) * mix(0.75, 1.15, COLOR.b);
	tint = mix(tint, fall, turned);
	// Autumn trees have lost some twigs. These cards cost the most of all, so it also helps speed.
	if (fract(COLOR.b * 17.3) < bare) {
		VERTEX = vec3(0.0);
	}
	version = version_at(tree_at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (is_unseen(version)) {
		VERTEX = vec3(0.0);
	}
	tint *= COLOR.r;
}

void fragment() {
	if (is_other_version(FRAGCOORD.xy)) {
		discard;
	}
	vec4 leaf = texture(twig_map, UV);
	// Smaller copies of the picture lose their thin parts; this keeps far crowns full.
	vec2 size = vec2(textureSize(twig_map, 0));
	vec2 dx = dFdx(UV * size);
	vec2 dy = dFdy(UV * size);
	float level = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALBEDO = leaf.rgb * tint * brightness;
	ALPHA = leaf.a * (1.0 + 0.25 * level);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 1.0;
	BACKLIGHT = leaf.rgb * tint * brightness * vec3(0.75, 0.8, 0.3);  // sun shining through
}
