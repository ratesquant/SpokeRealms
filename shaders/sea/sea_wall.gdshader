shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// A cylinder around the camera where the water is too thick to see further.

#include "res://shaders/sea/sea.gdshaderinc"

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 ray = at - CAMERA_POSITION_WORLD;
	float depth = -0.5 * (min(at.y, 0.0) + min(CAMERA_POSITION_WORLD.y, 0.0));
	ALBEDO = water_color(depth, ray.y / length(ray));
	FOG = vec4(0.0);
}
