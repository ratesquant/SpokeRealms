shader_type spatial;
// Doors, windows and beams: plain colors. Vertex alpha 0 marks glass, which reflects the sky.

void fragment() {
	float glass = 1.0 - COLOR.a;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.85, 0.08, glass);
	SPECULAR = mix(0.3, 0.9, glass);
}
