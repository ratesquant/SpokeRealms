shader_type spatial;
// Stone texture projected from three sides, so rocks need no texture coordinates,
// with moss where the rock faces up.

uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float tile_size = 1.9;  // m
uniform float moss = 0.5;       // 0 to 1

const vec3 MOSS = vec3(0.105, 0.135, 0.03);

varying vec3 at;
varying vec3 facing;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz / tile_size;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 share = pow(abs(n), vec3(4.0));
	share /= share.x + share.y + share.z;
	vec3 color = texture(color_map, at.zy).rgb * share.x + texture(color_map, at.xz).rgb * share.y
			+ texture(color_map, at.xy).rgb * share.z;
	vec2 bump_x = texture(normal_map, at.zy).xy * 2.0 - 1.0;
	vec2 bump_y = texture(normal_map, at.xz).xy * 2.0 - 1.0;
	vec2 bump_z = texture(normal_map, at.xy).xy * 2.0 - 1.0;
	vec3 bump = vec3(0.0, bump_x.y, bump_x.x) * share.x + vec3(bump_y.x, 0.0, bump_y.y) * share.y
			+ vec3(bump_z, 0.0) * share.z;
	float light = dot(color, vec3(0.333));
	float cover = smoothstep(1.25, 1.6, n.y + moss + 0.9 * (light - 0.35) + 0.5 * bump.x);
	ALBEDO = mix(color * vec3(0.92, 0.95, 0.98), MOSS * (0.6 + 1.6 * light), cover);
	NORMAL = normalize(mat3(VIEW_MATRIX) * (n + 0.9 * bump));
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
