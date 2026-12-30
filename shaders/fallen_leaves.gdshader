shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;
// Leaves lying on the road and in the grass.

uniform sampler2D leaf_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float visible_to = 45.0;  // m from the camera; leaves shrink before they disappear

uniform vec3 dark = vec3(1.0);     // the picture is multiplied by a color between these
uniform vec3 light = vec3(1.0);

varying vec3 tint;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	VERTEX *= 1.0 - smoothstep(0.7 * visible_to, visible_to, distance(foot, CAMERA_POSITION_WORLD));
	int picture = (INSTANCE_ID * 5 + int(COLOR.r * 90.0)) % 16;
	UV = (UV + vec2(float(picture % 4), float(picture / 4))) / 4.0;
	NORMAL = vec3(0.0, 1.0, 0.0);
	float own = fract(sin(dot(foot.xz, vec2(12.9898, 78.233)) + COLOR.r * 50.0) * 43758.5453);
	tint = mix(dark, light, own);
}

void fragment() {
	// Seen at a flat angle the smaller copies of the picture are used, where a leaf fades
	// away. Prefer a larger copy, and count more of a small one as leaf.
	vec4 leaf = texture(leaf_map, UV, -1.0);
	vec2 size = vec2(textureSize(leaf_map, 0));
	vec2 dx = dFdx(UV * size);
	vec2 dy = dFdy(UV * size);
	float level = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALBEDO = leaf.rgb * tint;
	ALPHA = leaf.a * (1.3 + 0.35 * level);
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 1.0;
}
