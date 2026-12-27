shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Soft round light: around a lamp (facing the camera), or as a pool on the ground.

uniform vec3 color : source_color = vec3(1.0, 0.7, 0.35);
uniform float strength = 1.0;
uniform bool faces_camera = false;

void vertex() {
	if (faces_camera) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1],
				INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 from_middle = UV * 2.0 - 1.0;
	float away = min(1.0, dot(from_middle, from_middle));
	float soft = (1.0 - away) * (1.0 - away);
	float light = faces_camera ? soft * soft * 0.7 + smoothstep(0.03, 0.0, away) : soft;
	ALBEDO = color * strength * light;
}
