shader_type spatial;
render_mode depth_draw_never, cull_disabled;
// Patches, worn spots, stains and tire marks on the asphalt, see RoadMarks.
// COLOR: half its brightness next to the road, alpha = how clearly it shows.

uniform sampler2D marks_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D marks_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable; // upper half only
uniform float shade = 1.0;        // makes the asphalt of the marks as bright as the road
uniform float visible_to = 90.0;  // m

varying float away;

void vertex() {
	// A little towards the camera, along the line of sight, so the road never hides it.
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX = mix(VERTEX, eye, 0.003);
	away = distance(VERTEX, eye);
}

void fragment() {
	vec4 mark = texture(marks_map, UV);
	ALBEDO = mark.rgb * COLOR.rgb * 2.0 * shade;
	float relief = step(UV.y, 0.5);
	NORMAL_MAP = texture(marks_normal, vec2(UV.x, min(UV.y * 2.0, 1.0))).rgb;
	NORMAL_MAP_DEPTH = relief;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	ALPHA = mark.a * COLOR.a * smoothstep(visible_to, 0.6 * visible_to, away);
}
