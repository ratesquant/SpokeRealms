shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;
// A photographed sky on a dome that follows the camera. The picture is the upper half of a
// panorama: all the way round from left to right, and from the zenith down to the horizon.

uniform sampler2D photo : source_color, filter_linear, repeat_enable;
uniform vec3 haze_color : source_color = vec3(0.74, 0.88, 0.92);
uniform float visibility = 1.0;  // less in fog

const float DOME_RADIUS = 7500.0;    // m, as in clouds.gdshader

varying vec3 direction;

void vertex() {
	direction = VERTEX;
	VERTEX = mat3(VIEW_MATRIX) * VERTEX * DOME_RADIUS;
}

void fragment() {
	vec3 dir = normalize(direction);
	// Also in tools/make_photo_sky.gd.
	vec2 at = vec2(atan(dir.x, -dir.z) / TAU + 0.5, 1.0 - asin(clamp(dir.y, 0.002, 1.0)) / (0.5 * PI));
	ALBEDO = mix(haze_color, texture(photo, at).rgb, smoothstep(-0.02, 0.16, dir.y));
	ALPHA = visibility * smoothstep(-0.01, 0.01, dir.y);
}
