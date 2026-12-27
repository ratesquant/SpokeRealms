shader_type spatial;
// Doors, windows and beams: plain colors. Vertex alpha 0 marks glass, which reflects the sky.

uniform float window_light = 0.0;  // 1 in the evening: some rooms are lit

varying float lit;

void vertex() {
	// One value for each window, different for every house.
	vec3 room = floor(VERTEX / 2.3 + 0.5) + floor(MODEL_MATRIX[3].xyz);
	lit = window_light * step(0.45, fract(sin(dot(room, vec3(12.9898, 78.233, 37.719))) * 43758.5453));
}

void fragment() {
	float glass = 1.0 - COLOR.a;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.85, 0.08, glass);
	SPECULAR = mix(0.3, 0.9, glass);
	EMISSION = glass * lit * vec3(1.0, 0.60, 0.22);
}
