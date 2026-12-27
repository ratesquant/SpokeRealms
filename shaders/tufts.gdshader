shader_type spatial;
render_mode cull_disabled, vertex_lighting, specular_disabled, shadows_disabled;

uniform sampler2D tuft_map : source_color, filter_linear_mipmap, repeat_disable;
uniform float visible_to = 60.0;  // m from the camera; tufts shrink before they disappear

#include "res://shaders/grass.gdshaderinc"

varying vec3 tint;

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float size = 1.0 - smoothstep(0.6 * visible_to, visible_to, distance(foot, CAMERA_POSITION_WORLD));
	VERTEX *= size;
	// Wind; whole numbers of waves per hour, because TIME restarts every hour.
	VERTEX.x += 0.05 * VERTEX.y * sin(TIME * TAU * 0.45 + foot.x * 0.6 + foot.z * 0.4);
	NORMAL = vec3(0.0, 1.0, 0.0);  // lit like the ground below
	tint = grass_tint(foot.xz);
}

void fragment() {
	vec4 tuft = texture(tuft_map, UV);
	ALBEDO = tuft.rgb * tint;
	ALPHA = tuft.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 1.0;
}
