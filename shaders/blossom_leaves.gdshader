shader_type spatial;
// Leaves and flowers of a tree in blossom, as cheap as leaves.gdshader. The left half of the
// picture is a twig with leaves, the right half a flower cluster (make_crape_myrtle_twigs.gd). Every tree has its own color.
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
// Vertex colors: r = daylight reaching the leaf, g = sway in the wind, b = random tint.

uniform sampler2D twig_map : source_color, filter_linear_mipmap, repeat_disable;
uniform float brightness = 1.0;
instance uniform vec3 blossom : source_color = vec3(1.0);

const float BRIGHTEST = 1.6;  // as in make_crape_myrtle_twigs.gd
const float PETAL_LIGHT = 1.45;  // makes up for the buds and stalks between the petals

varying vec3 tint;
varying float light;

#include "res://shaders/tree_sway.gdshaderinc"
#include "res://shaders/detail.gdshaderinc"

void vertex() {
	vec3 tree_at = MODEL_MATRIX[3].xyz;
	VERTEX = sway(VERTEX, COLOR.g, tree_at);
	float tree = fract(sin(dot(tree_at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	tint = mix(vec3(0.80, 0.90, 0.72), vec3(1.08, 1.0, 0.80), tree);
	light = COLOR.r * mix(0.85, 1.15, COLOR.b);
	version = version_at(tree_at, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (is_unseen(version)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (is_other_version(FRAGCOORD.xy)) {
		discard;
	}
	vec4 leaf = texture(twig_map, UV);
	// In the right half blue is how bright a petal is; buds, stalks and stamens have no blue.
	float petal = step(0.5, UV.x) * leaf.b;
	vec3 green = UV.x < 0.5 ? leaf.rgb * tint : vec3(leaf.rg, 0.25 * min(leaf.r, leaf.g));
	vec3 color = (green + blossom * petal * BRIGHTEST * PETAL_LIGHT) * light * brightness;
	// Smaller copies of the picture lose their thin parts; this keeps far crowns full.
	vec2 size = vec2(textureSize(twig_map, 0));
	vec2 dx = dFdx(UV * size);
	vec2 dy = dFdy(UV * size);
	float level = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALBEDO = color;
	ALPHA = leaf.a * (1.0 + 0.25 * level);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 1.0;
	BACKLIGHT = color * mix(vec3(0.75, 0.8, 0.3), vec3(0.6), step(0.5, UV.x));
}
