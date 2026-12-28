shader_type spatial;
// Rider and bike frame: painted picture, with the roughness in alpha.

uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap;

void fragment() {
	vec4 color = texture(color_map, UV);
	ALBEDO = color.rgb;
	ROUGHNESS = color.a;
	SPECULAR = mix(0.6, 0.25, color.a);
	NORMAL_MAP = texture(normal_map, UV).rgb;
}
