shader_type spatial;
// Bike and rider: vertex colors, with the roughness in alpha (low = shiny paint or metal).

void fragment() {
	vec3 srgb = COLOR.rgb;
	ALBEDO = mix(pow((srgb + 0.055) / 1.055, vec3(2.4)), srgb / 12.92, lessThan(srgb, vec3(0.04045)));
	ROUGHNESS = COLOR.a;
	SPECULAR = mix(0.6, 0.25, COLOR.a);
}
