shader_type spatial;
render_mode cull_disabled, specular_disabled;
// Tents and flags. Vertex color: the color, and in alpha how freely the cloth moves.

varying vec3 color;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	// Whole numbers of waves per hour, because TIME restarts every hour.
	float wave = sin(TIME * TAU * 0.8 - VERTEX.x * 5.0 + VERTEX.y * 1.4 + at.x + at.z)
			+ 0.4 * sin(TIME * TAU * 1.7 - VERTEX.x * 8.0 + at.z);
	VERTEX.z += 0.10 * COLOR.a * wave;
	NORMAL = normalize(NORMAL + vec3(0.35 * COLOR.a * wave, 0.0, 0.0));
	color = COLOR.rgb;
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = 0.9;
	BACKLIGHT = color * 0.45;  // the sun shines through
}
