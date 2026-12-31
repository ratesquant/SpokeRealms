shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
// Shrubs, lit like the leaves of the trees (leaves.gdshader). Blossoms keep their own color,
// also far away. Vertex colors: r = daylight reaching the twig, g = sway, b = random tint.

uniform sampler2D twig_map : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 blossom : source_color = vec3(1.0);
uniform float has_blossom = 0.0;
uniform float is_photo = 0.0;  // photographs of real flowers keep all their colors
uniform vec3 autumn_color : source_color = vec3(1.0);
uniform float autumn = 0.0;

varying vec3 tint;
varying float light;
varying float turned;  // how far this shrub has changed color in autumn

#include "res://shaders/tree_sway.gdshaderinc"

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	VERTEX = sway(VERTEX, COLOR.g, at);
	float own = fract(sin(dot(at.xz, vec2(12.9898, 78.233))) * 43758.5453);
	light = COLOR.r * mix(0.85, 1.12, COLOR.b);
	turned = autumn * smoothstep(-0.35, 0.75, own + 0.5 * COLOR.b);
	tint = mix(vec3(0.80, 0.92, 0.72), vec3(1.12, 1.02, 0.80), own);
}

void fragment() {
	vec4 leaf = texture(twig_map, UV);
	// The picture is green; in autumn only its light and dark stays.
	leaf.rgb = mix(leaf.rgb, autumn_color * (0.10 + 2.6 * leaf.g), turned);
	// Leaves are green; everything else is blossom.
	float petal = has_blossom * smoothstep(-0.10, 0.03, max(leaf.r, leaf.b) - leaf.g + 0.35 * leaf.b);
	vec3 color = mix(leaf.rgb * tint, mix(leaf.rgb, blossom, 0.45) * 1.25, petal) * light * 1.05;
	color = mix(color, leaf.rgb * light * 1.2, is_photo);
	vec2 size = vec2(textureSize(twig_map, 0));
	vec2 dx = dFdx(UV * size);
	vec2 dy = dFdy(UV * size);
	float level = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALBEDO = color;
	ALPHA = leaf.a * (1.0 + 0.25 * level);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 1.0;
	BACKLIGHT = color * mix(mix(vec3(0.75, 0.8, 0.3), vec3(0.5), turned), vec3(0.6), petal);
}
