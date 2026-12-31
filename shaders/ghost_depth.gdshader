shader_type spatial;
render_mode unshaded, depth_draw_always, shadows_disabled, fog_disabled;
// Draws nothing, but remembers what part of the ghost is nearest, for ghost.gdshader.

void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = 0.0;
}
