shader_type spatial;
// Bare branches with blossoms, as cheap as leaves.gdshader. The petals keep the colors of the
// photograph, or get another one that keeps a little of it, so the blossoms still have depth.
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
// Vertex colors: r = daylight reaching the blossom, g = sway in the wind, b = random tint.

uniform sampler2D twig_map : source_color, filter_linear_mipmap, repeat_disable;
uniform float brightness = 1.0;
instance uniform vec4 blossom : source_color = vec4(1.0, 1.0, 1.0, 0.0);  // a = 0: as photographed

const float PETAL_RED = 0.55;  // average red of the petals in the picture, linear

varying float light;

#include "res://shaders/tree_sway.gdshaderinc"
#include "res://shaders/detail.gdshaderinc"

void vertex() {
	VERTEX = sway(VERTEX, COLOR.g, MODEL_MATRIX[3].xyz);
	light = COLOR.r * mix(0.88, 1.12, COLOR.b);
	version = version_at(MODEL_MATRIX[3].xyz, MAIN_CAM_INV_VIEW_MATRIX[3].xyz);
	if (is_unseen(version)) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (is_other_version(FRAGCOORD.xy)) {
		discard;
	}
	vec4 leaf = texture(twig_map, UV);
	// Petals are pink; the bark is too dark to pass, and the small leaves are green.
	float petal = smoothstep(0.03, 0.12, leaf.r - 1.1 * leaf.g);
	vec3 other = blossom.rgb * min(leaf.r / PETAL_RED, 1.3);
	vec3 color = mix(leaf.rgb, other, 0.82 * petal * blossom.a) * light * brightness;
	// Smaller copies of the picture lose their thin parts; this keeps far crowns full.
	vec2 size = vec2(textureSize(twig_map, 0));
	vec2 dx = dFdx(UV * size);
	vec2 dy = dFdy(UV * size);
	float level = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALBEDO = color;
	ALPHA = leaf.a * (1.0 + 0.25 * level);
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = 1.0;
	BACKLIGHT = color * 0.6;
}
