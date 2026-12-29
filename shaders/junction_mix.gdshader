shader_type spatial;
// The part of a junction where the asphalt of one road fades into that of the other. This costs
// twice as much as one road, so it is kept narrow.
// UV and UV2: as for the road, for both. CUSTOM0: as in junction.gdshader, and the share of the
// second road. CUSTOM1: visible dashes and wheel tracks of the second road. CUSTOM2: to the
// right on both roads, as x and z in the world.

#include "res://shaders/road.gdshaderinc"

varying vec2 world_at;
varying vec4 look;
varying vec2 look2;
varying vec4 rights;

void vertex() {
	world_at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	look = CUSTOM0;
	look2 = CUSTOM1.xy;
	rights = CUSTOM2;
}

// The slope of a normal from a texture, in the world.
vec2 tilt(vec3 from_texture, vec2 right) {
	vec2 slope = from_texture.xy * 2.0 - 1.0;
	return slope.x * right + slope.y * vec2(right.y, -right.x);
}

void fragment() {
	vec3 color;
	vec3 normal;
	float rough;
	vec2 edge;
	vec3 pixel = max(vec3(fwidth(UV), fwidth(look.x)), vec3(1e-4));
	road_surface(UV, look.x, pixel, look.yz, color, normal, rough, edge);
	vec3 color2;
	vec3 normal2;
	float rough2;
	vec2 edge2;
	pixel.xy = max(fwidth(UV2), vec2(1e-4));
	road_surface(UV2, look.x, pixel, look2, color2, normal2, rough2, edge2);
	color = mix(color, color2, look.w);
	rough = mix(rough, rough2, look.w);
	edge = mix(edge, edge2, look.w);
	vec2 slope = mix(tilt(normal, rights.xy), tilt(normal2, rights.zw), look.w) * (1.0 - edge.y);
	ALBEDO = mix(color, grass_color(world_at), edge.y);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xyz);
	ROUGHNESS = mix(rough, 1.0, max(edge.x, edge.y));
	SPECULAR = 0.35 * (1.0 - edge.y);
}
