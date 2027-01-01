shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// White water behind a sailing boat. It bends with the course. VERTEX.z: m behind the bow,
// UV.x: -1 to 1 across, UV.y: 0 at the bow to 1 at the end. INSTANCE_CUSTOM.a: place on the course.

#include "res://shaders/sea/sea.gdshaderinc"
#include "res://shaders/sea/boat_way.gdshaderinc"

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
instance uniform float size = 1.0;

const float BOW = 5.4;           // m in front of the middle of the boat

varying vec3 at;

void vertex() {
	vec4 here = way((INSTANCE_CUSTOM.a + laps * TIME / HOUR) * lap_length() + (BOW - VERTEX.z) * size);
	VERTEX = vec3(here.x - here.w * VERTEX.x * size, VERTEX.y, here.y + here.z * VERTEX.x * size);
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float grain = texture(noise_map, at.xz / 6.0).r;
	float arm = smoothstep(0.55, 0.9, abs(UV.x)) * smoothstep(1.0, 0.94, abs(UV.x));
	float middle = smoothstep(0.38, 0.1, abs(UV.x)) * smoothstep(0.25, 0.38, UV.y) * 0.8;
	float foam = max(arm, middle) * smoothstep(1.0, 0.3, UV.y) * smoothstep(0.0, 0.03, UV.y);
	ALBEDO = vec3(0.90, 0.95, 0.95);
	ALPHA = foam * smoothstep(0.30, 0.62, grain + 0.25 * foam);
	FOG = sea_fog(at, CAMERA_POSITION_WORLD, 1.0);
}
