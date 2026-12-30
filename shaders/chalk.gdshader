shader_type spatial;
render_mode depth_draw_never, cull_disabled, specular_disabled;
// A chalk drawing on the road. Chalk stays on the stones that stick out, so the asphalt shows through.
// UV2: metres on the road.

uniform sampler2D drawing : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D road_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float tile_size = 2.5;     // m, see RoadSurface.TEXTURES
uniform float road_average = 0.2;  // of the picture, without its brightness
uniform float glow = 0.0;          // in the evening the low sun shines on the road, but hardly on chalk
uniform float visible_to = 110.0;  // m

varying float away;

void vertex() {
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	VERTEX = mix(VERTEX, eye, 0.004);  // a little towards the camera, so the road never hides it
	away = distance(VERTEX, eye);
}

void fragment() {
	vec4 chalk = texture(drawing, UV);
	float stones = dot(texture(road_map, UV2 / tile_size).rgb, vec3(0.333)) / road_average;
	ALBEDO = chalk.rgb * 0.92;
	EMISSION = chalk.rgb * glow;
	ROUGHNESS = 1.0;
	ALPHA = chalk.a * mix(0.45, 0.95, smoothstep(0.45, 1.25, stones)) * smoothstep(visible_to, 0.6 * visible_to, away);
}
