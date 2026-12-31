shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// Makes the sky and its clouds darker during a firework show: a dome that follows the camera, in
// front of the clouds and behind everything else. The glow above the horizon stays longest.

uniform float dusk = 0.0;
uniform vec3 night : source_color = vec3(0.13, 0.15, 0.30);

const float DOME_RADIUS = 7000.0;    // m, nearer than the clouds

varying vec3 direction;

void vertex() {
	direction = VERTEX;
	VERTEX = mat3(VIEW_MATRIX) * VERTEX * DOME_RADIUS;
}

void fragment() {
	ALBEDO = night;
	ALPHA = dusk * mix(0.50, 0.80, smoothstep(0.0, 0.35, normalize(direction).y));
}
